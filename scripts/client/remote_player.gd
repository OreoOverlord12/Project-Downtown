class_name RemotePlayer
extends Node3D
## Another player, as shown on this screen. Slides smoothly between the positions the
## server sends.

class Sample:
	var tick := 0
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var yaw := 0.0
	var pitch := 0.0
	var flags := 0
	var crouch := 0.0
	var car := Vector3.INF
	var car_yaw := 0.0

const KEEP := 24
const NAME_SIZE := 0.00044 ## of the letters above teammates, at 100%
const MAX_GUESS_TICKS := 7.0 ## how long to keep someone moving when updates stop arriving

signal case_out(at: Vector3, vel: Vector3, gun: String)

var id := 0
var team := 0
var class_index := -1
var kit: ClassDef ## their class with the guns they have in this life
var spawn_count := -1
var player_name := ""
var health_percent := 100
var shown := false
var shown_pos := Vector3.ZERO
var shown_vel := Vector3.ZERO
var shown_yaw := 0.0
var shown_pitch := 0.0
var shown_flags := 0
var shown_crouch := 0.0
var decoy_of_someone := false
var look := 0 ## skin color and age; a decoy copies its owner
var number := Protocol.NO_NUMBER ## on the shirt
var sights := PackedByteArray() ## on their guns, see Sights
var worn := PackedByteArray() ## camos and skins, see Cosmetics
var world: SimWorld ## to find out where there is water
var went_up := false ## started to go up a moment ago: a jump, or a trampoline

var model: CharacterModel
var _samples: Array[Sample] = []
var _label := Label3D.new()
var _car: CarView
var slid := false ## just started sliding; the same
var stepped := false ## a foot just came down; the game plays the sound and clears this
var _pose := CharacterModel.Pose.new()
var _defs: Array[ClassDef]
var _look := Vector2.ZERO
var _spawn_effect := false
var _code := -1 ## class and guns, see Gear.pack()
var _flames: Array[MeshInstance3D] = [] ## while they're on fire
var _friendly := false


func setup(p_id: int, defs: Array[ClassDef]) -> void:
	id = p_id
	_defs = defs
	visible = false
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.fixed_size = true
	_label.pixel_size = NAME_SIZE
	_label.font = load("res://fonts/BarlowCondensed-SemiBold.ttf")
	_label.font_size = 32
	_label.outline_size = 8
	_label.modulate = Color(1, 1, 1, 0.9)
	_label.visible = false
	add_child(_label)
	Settings.changed.connect(func() -> void: fit_tag(_tag_size()))


## Throws something. "leaves" is how many seconds until it leaves the hand.
func throw(leaves: float, what: String) -> void:
	if model != null:
		model.throw(leaves, what)


func set_info(p_name: String, p_team: int, friendly: bool, is_decoy := false) -> void:
	player_name = p_name
	decoy_of_someone = is_decoy
	_label.modulate = Color(1, 1, 1, 0.9) if not is_decoy else Color(0.75, 0.92, 1.0, 0.75)
	_label.text = p_name
	_friendly = friendly
	fit_tag(_tag_size())
	if p_team != team:
		team = p_team
		_rebuild()
		if _car != null:
			_car.queue_free()
			_car = null


## Friends from our own squad have a green name.
func set_mate(on: bool) -> void:
	if on:
		_label.modulate = Color(Kit.GOOD.lightened(0.25), 0.95)


static func _tag_size() -> float:
	return Settings.num("name_size") if Settings.flag("tags") else 0.0


func set_look(p_look: int, p_number: int, p_sights: PackedByteArray, p_worn := PackedByteArray()) -> void:
	if p_look != look or p_number != number or p_sights != sights or p_worn != worn:
		look = p_look
		number = p_number
		sights = p_sights
		worn = p_worn
		_rebuild()


## We changed sides, so everybody's color changes too.
func recolor() -> void:
	_rebuild()
	if _car != null:
		_car.queue_free()
		_car = null


## Name tags can be hidden or resized in the settings.
func fit_tag(size: float) -> void:
	_label.pixel_size = NAME_SIZE * maxf(size, 0.1)
	_label.visible = _friendly and size > 0.0


func _rebuild() -> void:
	if model != null:
		model.queue_free()
		model = null
	if class_index < 0:
		return
	model = CharacterModel.create(class_index, kit, team, look, number, sights, worn)
	model.case_out.connect(func(at: Vector3, vel: Vector3, gun: String) -> void:
		if shown:
			case_out.emit(at, vel, gun))
	add_child(model)
	_label.position = Vector3(0, kit.body_height + 0.35, 0)


## A new position from the server. "p_code" is what they are and have in their hands, see Gear.
func push(s: Sample, p_spawn: int, p_code: int, p_health: int) -> void:
	health_percent = p_health
	if p_spawn != spawn_count:
		spawn_count = p_spawn
		_samples.clear()
		_spawn_effect = true
		if p_code != _code:
			_code = p_code
			class_index = Gear.class_of(p_code)
			kit = Gear.unpack(p_code, _defs)
			_rebuild()
	if not _samples.is_empty() and s.tick <= _samples[-1].tick:
		return
	_samples.append(s)
	if _samples.size() > KEEP:
		_samples.pop_front()


## The server says this player isn't alive.
func push_dead() -> void:
	_samples.clear()
	shown = false
	visible = false
	_hide_car()


func has_position(view_tick: float) -> bool:
	return not _samples.is_empty() and view_tick >= _samples[0].tick - 0.5


## Where this player is at a given moment. Must stay in step with GameServer.rewind().
func pos_at(view_tick: float) -> Vector3:
	var n := _samples.size()
	if n == 0:
		return shown_pos
	if view_tick <= _samples[0].tick:
		return _samples[0].pos
	for i in range(n - 1, -1, -1):
		var a := _samples[i]
		if view_tick >= a.tick:
			if i == n - 1:
				return a.pos + a.vel * minf(view_tick - a.tick, MAX_GUESS_TICKS) * GameConst.DT
			var b := _samples[i + 1]
			return a.pos.lerp(b.pos, (view_tick - a.tick) / float(b.tick - a.tick))
	return _samples[-1].pos


## How far down they were at a given moment, 0..1.
func crouch_at(view_tick: float) -> float:
	var n := _samples.size()
	for i in range(n - 1, -1, -1):
		if view_tick >= _samples[i].tick or i == 0:
			var a := _samples[i]
			var b := _samples[mini(i + 1, n - 1)]
			return lerpf(a.crouch, b.crouch, clampf((view_tick - a.tick) / maxf(b.tick - a.tick, 1.0), 0.0, 1.0))
	return 0.0


func car_shown() -> bool:
	return _car != null and _car.visible


func car_pos() -> Vector3:
	return _car.position + position if _car != null else Vector3.INF


func _hide_car() -> void:
	if _car != null and _car.visible:
		_car.visible = false
		_car.silence()


func show_at(view_tick: float, dt: float, eye_pos: Vector3) -> void:
	if not has_position(view_tick):
		if _samples.is_empty():
			shown = false
			visible = false
		return
	var n := _samples.size()
	var a := _samples[n - 1]
	var b := a
	var t := 0.0
	for i in range(n - 1, -1, -1):
		if view_tick >= _samples[i].tick or i == 0:
			a = _samples[i]
			b = _samples[mini(i + 1, n - 1)]
			t = clampf((view_tick - a.tick) / maxf(b.tick - a.tick, 1.0), 0.0, 1.0)
			break
	shown_pos = pos_at(view_tick)
	var rose := shown_vel.y
	shown_vel = a.vel.lerp(b.vel, t)
	went_up = went_up or (shown_vel.y > 2.2 and rose < 1.0)
	shown_yaw = lerp_angle(a.yaw, b.yaw, t)
	shown_pitch = lerpf(a.pitch, b.pitch, t)
	shown_crouch = lerpf(a.crouch, b.crouch, t)
	slid = slid or ((a.flags & Protocol.F_SLIDE) != 0 and (shown_flags & Protocol.F_SLIDE) == 0)
	shown_flags = a.flags
	if not shown:
		shown = true
		visible = true
	position = shown_pos
	if model != null:
		model.rotation.y = shown_yaw
		_pose.vel = shown_vel.rotated(Vector3.UP, -shown_yaw)
		_pose.on_ground = (shown_flags & Protocol.F_GROUND) != 0
		_pose.swims = swims()
		_pose.pitch = shown_pitch
		_pose.crouch = shown_crouch
		_pose.flags = shown_flags
		model.animate(dt, _pose, eye_pos.distance_to(shown_pos))
		model.set_glow(0.5 if shown_flags & Protocol.F_PROTECTED else (0.28 if shown_flags & Protocol.F_CHARGE else 0.0))
		if model.last_step:
			stepped = true
	_show_fire((shown_flags & Protocol.F_BURNING) != 0)
	if a.car != Vector3.INF:
		if _car == null:
			_car = CarView.create(team)
			add_child(_car)
		_car.visible = true
		var spot := a.car.lerp(b.car, t) if b.car != Vector3.INF else a.car
		var moved := (b.car - a.car) / maxf((b.tick - a.tick) * GameConst.DT, 0.001) if b.car != Vector3.INF else Vector3.ZERO
		_car.place(spot - shown_pos, lerp_angle(a.car_yaw, b.car_yaw, t) if b.car != Vector3.INF else a.car_yaw)
		_car.run(dt, moved, absf(moved.y) < 1.0, false, _friendly)
	else:
		_hide_car()


## A few flames around the body.
func _show_fire(on: bool) -> void:
	if on and _flames.is_empty():
		for i in 4:
			var f := ViewModel.burning_rag(false)
			(f.material_override as ShaderMaterial).set_shader_parameter("start", 0.13 + i * 0.27)
			f.position = Vector3([-0.16, 0.17, 0.02, -0.04][i], [0.35, 0.55, 0.95, 0.15][i], [0.08, -0.06, 0.12, -0.12][i])
			f.scale = Vector3([0.42, 0.40, 0.46, 0.38][i], [0.85, 0.80, 0.75, 0.70][i], 0.4)
			add_child(f)
			_flames.append(f)
	for f in _flames:
		f.visible = on


func swims() -> bool:
	return Movement.swims_at(shown_pos, (shown_flags & Protocol.F_GROUND) != 0, world.water_at(shown_pos) if world != null else -1000.0)


func take_spawn_effect() -> bool:
	if _spawn_effect and shown:
		_spawn_effect = false
		return true
	return false


func eye() -> Vector3:
	return shown_pos + Vector3(0, lerpf(GameConst.EYE_HEIGHT, GameConst.EYE_CROUCHED, shown_crouch), 0)


func muzzle() -> Vector3:
	return model.muzzle_position() if model != null and shown else eye()
