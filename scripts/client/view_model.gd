class_name ViewModel
extends Posable
## Your own arms and gun at the bottom of the screen. Purely for looks.

## An empty casing leaves the gun, all in the world. "size" makes up for the lens the gun is seen through.
signal case_out(at: Vector3, vel: Vector3, model: String, size: float)

static var FOLD_AT := Vector3(-0.040, 0.020, -0.180) ## where the gun goes while it's open, and how it's turned
static var FOLD_TURN := Vector3(-0.100, 0.450, 0.800)
static var DRUM_AT := Vector3(0.050, 0.030, -0.130)
static var DRUM_TURN := Vector3(0.100, 0.300, 0.000)
static var DRUM_TIP := Vector3(1.00, 0.0, 0.0) ## and this much more while the empty casings drop out
static var LOAD_SHOULDER := Vector3(-0.360, -0.400, -0.120) ## while loading, the left arm comes in from the side, so it isn't in the way
static var LOAD_SHOULDER_R := Vector3(0.300, -0.450, 0.000)
const LENS := 58.0 ## must match "lens" in shaders/held.gdshaderinc
const SHOULDER_R := Vector3(0.215, -0.265, 0.10)
const SHOULDER_L := Vector3(-0.175, -0.285, 0.06)
## When the throwing hand is where, and how far it's tipped back. It leaves the hand at 0.375.
const THROW: Array[Array] = [[0.0, Vector3(-0.10, -0.36, -0.28), 0.2], [0.13, Vector3(-0.15, -0.31, -0.29), 0.4], [0.27, Vector3(-0.215, -0.045, -0.285), 0.95],
	[0.375, Vector3(-0.085, 0.020, -0.490), -0.25], [0.50, Vector3(-0.015, -0.110, -0.540), -0.95], [0.72, Vector3(-0.070, -0.330, -0.420), -1.0], [1.0, Vector3(-0.10, -0.36, -0.30), -0.6]]
## Swinging the bat: when (in seconds) the hands are where, and which way the bat points.
const SWING: Array[Array] = [[0.0, Vector3(0.245, -0.330, -0.450), Vector3(0.10, 0.82, -0.52)], [0.05, Vector3(0.215, -0.170, -0.400), Vector3(0.45, 0.62, -0.62)],
	[0.11, Vector3(0.090, -0.185, -0.480), Vector3(-0.10, 0.22, -1.0)], [0.17, Vector3(-0.055, -0.230, -0.440), Vector3(-0.85, 0.02, -0.55)], [0.27, Vector3(-0.120, -0.290, -0.350), Vector3(-0.95, -0.12, 0.10)],
	[0.40, Vector3(-0.020, -0.340, -0.360), Vector3(-0.80, 0.45, -0.10)], [0.62, Vector3(0.245, -0.330, -0.450), Vector3(0.10, 0.82, -0.52)]]
## The same for the sledgehammer: up over the shoulder, and down in front of us after 0.4 seconds.
static var CHOP: Array[Array] = [[0.0, Vector3(0.230, -0.330, -0.430), Vector3(0.12, 0.88, -0.45)], [0.14, Vector3(0.200, -0.220, -0.360), Vector3(0.20, 0.97, -0.05)],
	[0.27, Vector3(0.150, -0.110, -0.330), Vector3(0.16, 0.90, 0.38)], [0.34, Vector3(0.140, -0.150, -0.390), Vector3(0.00, 0.80, -0.60)], [0.40, Vector3(0.125, -0.265, -0.430), Vector3(-0.15, 0.17, -1.0)],
	[0.46, Vector3(0.115, -0.310, -0.430), Vector3(-0.17, 0.02, -1.0)], [0.62, Vector3(0.120, -0.312, -0.420), Vector3(-0.16, 0.05, -1.0)], [0.95, Vector3(0.170, -0.335, -0.430), Vector3(0.02, 0.60, -0.80)],
	[1.20, Vector3(0.230, -0.330, -0.430), Vector3(0.12, 0.88, -0.45)]]
## Fists, as seen from the middle between them: where each one is (left, right), and how it's turned: up, to
## the left, and over. First at rest, then all the way out.
static var GUARD: Array[Array] = [[Vector3(-0.140, 0.010, -0.030), Vector3(0.42, -0.30, 0.35)], [Vector3(0.150, -0.005, 0.015), Vector3(0.42, 0.30, -0.35)]]
static var PUNCH: Array[Array] = [[Vector3(-0.015, 0.085, -0.170), Vector3(0.24, -0.62, -1.05)], [Vector3(0.018, 0.080, -0.160), Vector3(0.24, 0.62, 1.05)]]
static var PUNCH_FROM := Vector3(0.20, -0.03, -0.14) ## the shoulder comes along, so that the arm isn't in the way
const FISTS_AT := Vector3(0.0, -0.180, -0.400)
## Swimming: when the left fist is where, and how it's turned, like GUARD. The right one does the same.
static var STROKE: Array[Array] = [[0.0, Vector3(-0.060, 0.000, -0.150), Vector3(0.10, -0.12, -1.20)], [0.16, Vector3(-0.085, 0.012, -0.175), Vector3(0.10, 0.05, -1.20)], [0.42, Vector3(-0.330, -0.030, -0.030), Vector3(0.00, 0.62, -1.00)],
	[0.60, Vector3(-0.330, -0.150, 0.090), Vector3(-0.20, 0.60, -0.80)], [0.78, Vector3(-0.110, -0.190, 0.040), Vector3(0.30, -0.25, -0.90)], [1.0, Vector3(-0.060, 0.000, -0.150), Vector3(0.10, -0.12, -1.20)]]
## A grenade in the hand: in front of us, and pulled back all the way. There "x" is a part of the way to the
## edge of the picture.
static var NADE_AT := Vector3(0.120, -0.150, -0.420)
static var NADE_BACK := Vector3(0.84, -0.030, -0.300)
## Throwing it, from wherever it was: when the hand is where, for a click and for all the way back. It leaves
## the hand at the second place, see Loadout.HAND_LEAVES.
static var TOSS: Array[Array] = [[0.0, Vector3.ZERO, Vector3.ZERO], [0.100, Vector3(0.090, -0.075, -0.500), Vector3(0.030, 0.030, -0.540)], [0.190, Vector3(0.080, -0.160, -0.500), Vector3(-0.060, -0.190, -0.510)],
	[0.333, Vector3(0.110, -0.390, -0.380), Vector3(-0.020, -0.400, -0.380)]]

var weapon: WeaponModel
var swims := false ## set by the game: empty hands that push the water aside
var stroke := 0.0 ## how far along a stroke is, 0..1
var _swim := 0.0
var _class := -1
var _team := -1
var _skin := 2
var _camo := 0
var _model := ""
var _guns := {}
var _mesh: MeshInstance3D
var _raise_speed := 4.0
var _raise := 0.0
var _kick := 0.0
var _kick_side := 0.0
var _reload := 0.0
var _reload_total := 0.0
var _loading := 0.0 ## 1 while shells are going in
var _load_from := 0 ## with this many rounds in it
var _bob := 0.0
var _bob_size := 0.0
var _run := 0.0
var _busy := 0.0
var _sway := Vector2.ZERO
var _air := 0.0
var _land := 0.0
const BRACE := Vector3(-0.93, -0.42, 0.12) ## the way from the left hand to the elbow while charging
var _charge := 0.0
var _slide := 0.0
var _throw := 1.0 ## how far along a throw is, 1 = not throwing
var _throw_time := 0.5
var _swing := 9.0 ## seconds since the last swing or punch
var _other := false ## the next punch is with the left one
var _out := [0.0, 0.0] ## how far each fist is out
var _pull := 0.0 ## how far the grenade in the hand is pulled back
var _toss := 9.0 ## seconds since it was thrown
var _grenade: Node3D
var _grenades := {} ## one of each that we have thrown
var _flash := MeshInstance3D.new()
var _flash_time := 0.0
var _breath := 0.0
var _gun := Transform3D.IDENTITY


func _init() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.34, 0.34)
	_flash.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/flash.gdshader")
	m.set_shader_parameter("held", true)
	_flash.material_override = m
	_flash.extra_cull_margin = 4.0
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.visible = false
	add_child(_flash)


## Puts a gun in our hands. Does nothing if it's already there. "worn" is the camo and weapon skins, see Cosmetics.
func set_weapon(class_index: int, d: ClassDef, g: WeaponDef, team: int, skin := 2, sight := 0, worn := PackedByteArray()) -> void:
	var camo := Cosmetics.camo(worn, class_index)
	var gun_skin := Cosmetics.skin(worn, g.model)
	if class_index != _class or team != _team or skin != _skin or camo != _camo:
		_camo = camo
		_class = class_index
		_team = team
		_skin = skin
		_model = ""
		for w: WeaponModel in _guns.values():
			w.queue_free()
		_guns.clear()
		if _bones != null:
			_bones.queue_free()
		_make_bones(PersonData.of(d))
		_mesh = MeshInstance3D.new()
		_mesh.mesh = _data.arms
		_mesh.skin = _data.skin()
		_bones.add_child(_mesh)
		_mesh.skeleton = NodePath("..")
		_mesh.custom_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
		_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/held_arms.gdshader")
		m.set_shader_parameter("sheet", _data.sheet)
		m.set_shader_parameter("team_color", GameConst.cloth_color(team))
		m.set_shader_parameter("skin", CharacterModel.SKINS[posmod(skin, CharacterModel.SKINS.size())])
		m.set_shader_parameter("camo", camo)
		_mesh.material_override = m
	_take(g.model, sight, gun_skin)


## A grenade or the claymore in the hands. The gun comes back with set_weapon().
func set_thing(model: String) -> void:
	if _bones != null:
		_take(model, 0, 0)


func _take(model: String, sight: int, gun_skin: int) -> void:
	var key := "%s/%d/%d" % [model, sight, gun_skin]
	if model == _model and weapon == _guns.get(key):
		return
	_model = model
	if weapon != null and is_instance_valid(weapon):
		weapon.reload_over()
		weapon.visible = false
	if not _guns.has(key):
		var w := WeaponModel.create(model, _team, true, sight, _data.who, gun_skin)
		w.shell_turn = 1.10
		add_child(w)
		_guns[key] = w
		w.case_out.connect(_on_case_out.bind(w))
	weapon = _guns[key]
	weapon.visible = true
	weapon.gone = false
	_reload_total = 0.0
	_pull = 0.0
	_toss = 9.0
	_swing = 9.0


## Makes everything again next time, in the right color.
func forget() -> void:
	_class = -1


## Brings the gun up from below. Only for spawning and switching guns.
func raise(seconds: float) -> void:
	_raise = 1.0
	_raise_speed = 1.0 / maxf(seconds, 0.05)
	_reload_total = 0.0
	if weapon != null:
		weapon.reload_over()


## Where the barrel ends, moved so that it lines up with what the main camera shows.
func muzzle_position() -> Vector3:
	var cam := get_parent() as Camera3D
	if weapon == null or cam == null:
		return global_position
	var at := _gun * weapon.muzzle
	var k := tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(LENS) * 0.5)
	return cam.global_transform * Vector3(at.x * k, at.y * k, at.z)


## Same for the place where empty shells fly out.
func shell_position() -> Vector3:
	var cam := get_parent() as Camera3D
	if weapon == null or cam == null:
		return global_position
	var at := _gun * Vector3(0.03, 0.055, -0.05)
	var k := tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(LENS) * 0.5)
	return cam.global_transform * Vector3(at.x * k, at.y * k, at.z)


## Where the opening of a red dot sight is on the screen: its middle, and the way from there to
## its right and its lower edge, all as parts of the screen. Nothing if the gun has no such sight.
func glass_on_screen() -> PackedVector2Array:
	var cam := get_parent() as Camera3D
	if weapon == null or cam == null or weapon.glass == Vector3.ZERO:
		return PackedVector2Array()
	var screen := cam.get_viewport().get_visible_rect().size
	var tall := tan(deg_to_rad(LENS) * 0.5)
	var spots := PackedVector2Array()
	for v: Vector3 in [Vector3.ZERO, Vector3(weapon.glass.x, 0, 0), Vector3(0, -weapon.glass.y, 0)]:
		var p := _gun * (weapon.sight + v + Vector3(0, 0, -weapon.deep * 0.35))
		spots.append(Vector2(p.x / -p.z / tall * screen.y / screen.x, -p.y / -p.z / tall) * 0.5 + Vector2(0.5, 0.5))
	spots[1] -= spots[0]
	spots[2] -= spots[0]
	return spots


func _on_case_out(at: Vector3, out: Vector3, w: WeaponModel) -> void:
	var cam := get_parent() as Camera3D
	if cam == null or not is_visible_in_tree():
		return
	var p := _gun * at
	var k := tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(LENS) * 0.5)
	var vel := _gun.basis * out * 0.9 + Vector3(0.45, 1.5, 0.0) if w.model != "revolver" else _gun.basis * out * 0.5 + Vector3(-0.05, -0.2, 0.0)
	case_out.emit(cam.global_transform * Vector3(p.x * k, p.y * k, p.z), cam.global_basis * vel, w.model, k)


func fire(strength: float, interval: float) -> void:
	_busy = 0.4
	if weapon != null and weapon.kind() in ["bat", "fists"]:
		_swing = 0.0
		_other = not _other
		_busy = interval + 0.1
		return
	_kick = minf(_kick + 0.35 + strength * 0.22, 1.25)
	_kick_side = randf_range(-1.0, 1.0)
	_flash_time = 0.045
	_flash.rotation.z = randf() * TAU
	_flash.scale = Vector3.ONE * randf_range(0.8, 1.25) * (1.35 if weapon != null and weapon.kind() in ["shotgun", "sniper"] else 1.0)
	if weapon != null:
		weapon.fire(interval)


func reload(seconds: float) -> void:
	_reload = 0.0
	_reload_total = seconds


## The pump at the end of loading an empty shotgun. The hand needs a moment to get there.
func pump(seconds: float) -> void:
	if weapon != null:
		weapon.work_it(seconds * 0.95)


## "model" is what gets thrown.
func throw(seconds: float, model := "grenade") -> void:
	_throw = 0.0
	_throw_time = seconds
	_busy = seconds + 0.1
	_reload_total = 0.0
	if weapon != null:
		weapon.reload_over()
	if _grenade != null:
		_grenade.visible = false
	if not _grenades.has(model):
		var n := Node3D.new()
		add_child(n)
		_grenades[model] = n
		var m := Things.add(n, model, null)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 4.0
		if model == "molotov":
			n.add_child(burning_rag(true))
	_grenade = _grenades[model]
	(_grenade.get_child(0) as MeshInstance3D).material_override = Things.material(GameConst.cloth_color(_team), true)


## Throws what is in the hand, from as far back as it is.
func toss() -> void:
	_toss = 0.0
	_busy = 0.6


## The little flame on Carl's bottle.
static func burning_rag(in_hand: bool) -> MeshInstance3D:
	var f := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	f.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/flame.gdshader")
	m.set_shader_parameter("many", false)
	m.set_shader_parameter("held", in_hand)
	f.material_override = m
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.extra_cull_margin = 4.0
	f.position = Vector3(0.018, 0.128, 0.012)
	f.scale = Vector3(0.10, 0.17, 0.10)
	return f


func land(speed: float) -> void:
	_land = clampf(speed / 14.0, 0.0, 1.0)


func update(dt: float, s: PlayerState, g: WeaponDef, look: Vector2) -> void:
	if weapon == null:
		return
	weapon.animate(dt)
	var speed := Vector2(s.vel.x, s.vel.z).length()
	_kick = move_toward(_kick, 0.0, dt * 6.5)
	_raise = move_toward(_raise, 0.0, dt * _raise_speed)
	_land = move_toward(_land, 0.0, dt * 4.0)
	_busy = maxf(_busy - dt, 0.0)
	_air = lerpf(_air, 0.0 if s.on_ground else clampf(s.vel.y * 0.12, -1.0, 1.0), 1.0 - exp(-8.0 * dt))
	_bob_size = move_toward(_bob_size, clampf(speed / 6.0, 0.0, 1.15) if s.on_ground else 0.0, dt * 5.0)
	_bob += dt * (4.0 + speed * 1.25)
	_breath += dt
	_swim = move_toward(_swim, 1.0 if swims else 0.0, dt * 4.0)
	stroke = fposmod(stroke + dt * CharacterModel.stroke_rate(speed), 1.0) if swims else 0.85
	_sway = _sway.lerp((look * 6.0).limit_length(0.8), 1.0 - exp(-9.0 * dt))
	_swing += dt
	_toss += dt
	_pull = lerpf(_pull, s.pulled() if s.holding else 0.0, 1.0 - exp(-24.0 * dt))
	_run = move_toward(_run, 1.0 if s.sprinting and speed > 1.0 and _busy <= 0.0 and s.reload_t == 0 else 0.0, dt * 5.0)
	_charge = move_toward(_charge, 1.0 if s.charging else 0.0, dt * 6.0)
	_slide = move_toward(_slide, 1.0 if s.slide_t > 0 else 0.0, dt * 6.0)
	var k := 0.0
	var kind := weapon.kind()
	var bat := kind == "bat"
	var fists := kind == "fists"
	if _reload_total > 0.0:
		_reload += dt / _reload_total
		if _reload >= 1.0 or s.reload_t == 0 and _reload > 0.08:
			_reload_total = 0.0
			weapon.reload_over()
		else:
			k = _reload
	var tuck := smoothstep(0.0, 0.14, k) * (1.0 - smoothstep(0.84, 1.0, k)) if k > 0.0 else 0.0
	if weapon.tilt != null:
		_loading = 0.0
		if s.reload_t == 0:
			weapon.reload_over()
		elif not g.one_at_a_time:
			var total := g.whole_ticks(s.loaded())
			if total - s.reload_t < 10:
				weapon.sync(s.loaded())
			weapon.load_fold((total - s.reload_t) * GameConst.DT, total * GameConst.DT)
		elif s.closing:
			weapon.load_drum(g.open_time, 1.0, false, 1.0 - float(s.reload_t) / g.close_ticks(false))
		else:
			if s.reload_t > g.reload_ticks():
				_load_from = s.loaded()
			weapon.load_drum(g.open_time - maxi(s.reload_t - g.reload_ticks(), 0) * GameConst.DT, clampf(1.0 - float(s.reload_t) / g.reload_ticks(), 0.0, 1.0), s.loaded() == _load_from, 0.0)
		if s.reload_t == 0 or g.one_at_a_time:
			weapon.sync(s.loaded())
		k = 1.0 if s.reload_t > 0 else 0.0
		tuck = weapon.tuck
	elif g.one_at_a_time:
		# Tipped over for as long as shells go in, and how far this shell has come.
		_loading = move_toward(_loading, 1.0 if s.reload_t > 0 and not s.closing else 0.0, dt * 5.5)
		k = clampf(1.0 - float(s.reload_t) / g.reload_ticks(), 0.0, 1.0) if s.reload_t > 0 and not s.closing else 0.0
		tuck = smoothstep(0.0, 1.0, _loading)
	else:
		_loading = 0.0
	var up := smoothstep(0.0, 1.0, s.aim_amount(g)) if not s.holding and not bat and not fists else 0.0
	var loose := 1.0 - up * 0.85
	# Resting place, and right in front of the eye while aiming.
	var rest := Vector3(0.150, -0.200, -0.330)
	var way := Vector3.FORWARD ## of the bat
	match kind:
		"shotgun": rest = Vector3(0.150, -0.190, -0.320)
		"smg": rest = Vector3(0.140, -0.185, -0.350)
		"sniper": rest = Vector3(0.155, -0.205, -0.315)
		"pistol": rest = Vector3(0.085, -0.150, -0.420)
		"claymore": rest = Vector3(0.0, -0.285, -0.430)
		"fists": rest = FISTS_AT
		"grenade": rest = _grenade_place()
		"bat":
			var plan := CHOP if _model == "sledge" else SWING
			var i := 0
			while i < plan.size() - 2 and _swing > float(plan[i + 1][0]):
				i += 1
			var t := clampf((_swing - float(plan[i][0])) / (float(plan[i + 1][0]) - float(plan[i][0])), 0.0, 1.0)
			t = smoothstep(0.0, 1.0, t) if i == 0 or i > 3 else t
			rest = (plan[i][1] as Vector3).lerp(plan[i + 1][1], t)
			way = (plan[i][2] as Vector3).normalized().slerp((plan[i + 1][2] as Vector3).normalized(), t)
	var sights := Vector3(0, 0, -weapon.far) - weapon.sight
	var at := rest.lerp(sights, up)
	var turn := Vector3(0.012, 0.035, 0.0) * (1.0 - up) if not bat else Vector3.ZERO
	if kind == "grenade": # tipped back along with the hand
		turn = Vector3(0.05 + _pull * 0.55, 0.10, -0.12 - _pull * 0.18) if _toss > 0.4 else Vector3(lerpf(0.05 + _pull * 0.55, -0.75, smoothstep(0.03, 0.16, _toss)), 0.10, -0.12)
	# Walking, breathing, looking around, jumping and landing.
	at += Vector3(cos(_bob * 0.5) * 0.010, -absf(sin(_bob * 0.5)) * 0.010, 0.0) * _bob_size * loose
	at += Vector3(sin(_breath * 0.9) * 0.0012, sin(_breath * 1.7) * 0.0020, 0.0) * loose
	at += Vector3(-_sway.x * 0.022, _sway.y * 0.022, 0.0) * loose
	turn += Vector3(_sway.y * 0.05, -_sway.x * 0.07, -_sway.x * 0.05) * loose
	at.y += (-_land * 0.040 - _air * 0.014) * loose
	turn.x += (_air * 0.05 - _land * 0.05) * loose
	# Running: the gun drops across the body and swings along.
	var run := smoothstep(0.0, 1.0, _run * (1.0 - up))
	if run > 0.0 and (bat or fists or kind in ["claymore", "grenade"]):
		var swing := sin(_bob * 0.5)
		at += Vector3(swing * 0.022, (-0.045 if not fists else -0.012) - absf(cos(_bob * 0.5)) * 0.020, 0.0) * run
		turn += Vector3(-0.10, swing * 0.07, swing * 0.05) * run
	elif run > 0.0:
		var swing := sin(_bob * 0.5)
		var low := Vector3(0.125, -0.165, -0.360) if kind != "pistol" else Vector3(0.120, -0.190, -0.390)
		at = at.lerp(low + Vector3(swing * 0.022, -absf(cos(_bob * 0.5)) * 0.018, 0.0), run)
		turn = turn.lerp(Vector3(-0.30, 0.62, 0.20) + Vector3(0.0, swing * 0.06, swing * 0.05) if kind != "pistol" else Vector3(-0.62, 0.20, 0.10), run)
	# Sliding: the gun leans over with the body.
	if _slide > 0.0:
		var over := smoothstep(0.0, 1.0, _slide) * loose
		at += Vector3(-0.025, -0.012, 0.015) * over
		turn += Vector3(0.03, 0.05, 0.30) * over
	# Charging: the gun is tucked in on the right, and every heavy step shakes it.
	var charge := smoothstep(0.0, 1.0, _charge)
	if charge > 0.0:
		var stomp := absf(cos(_bob * 0.5))
		at = at.lerp(Vector3(0.225, -0.205 - stomp * 0.022, -0.270 + stomp * 0.010) if not fists else FISTS_AT - Vector3(0.0, stomp * 0.022, 0.0), charge)
		turn = turn.lerp(Vector3(0.62 + stomp * 0.05, -0.02, -0.16 + sin(_bob * 0.5) * 0.05) if not bat and not fists else Vector3.ZERO, charge)
	# Reloading: tip the gun so the other hand can get at it.
	match _model:
		"shotgun":
			at += Vector3(-0.05, 0.085, -0.03) * tuck
			turn += Vector3(0.12, 0.35, -1.15) * tuck
		"double", "sawedoff", "launcher": # across the body, so you look at the open end of the barrels
			at += FOLD_AT * tuck
			turn += FOLD_TURN * tuck
		"revolver": # up, so the empty casings drop out, then down for the new ones
			at += DRUM_AT * tuck + Vector3(0.0, 0.0, 0.0) * weapon.tip
			turn += (DRUM_TURN + DRUM_TIP * weapon.tip) * tuck
		_:
			at += Vector3(-0.040, 0.080, -0.010) * tuck
			turn += Vector3(0.20, 0.22, -0.55) * tuck
	if weapon.tilt != null: # it snaps open, the rounds go in, and it snaps shut
		at.y -= weapon.jolt * 0.010
		turn.x -= weapon.jolt * 0.05
	elif g.one_at_a_time: # a nudge as the shell goes in
		at.y += tuck * exp(-pow((k - 0.95) / 0.06, 2.0)) * 0.010
	elif k > 0.0: # a little shove as the magazine comes out and goes in
		var shove := exp(-pow((k - 0.20) / 0.035, 2.0)) - exp(-pow((k - 0.68) / 0.03, 2.0)) * 1.3
		at.y -= shove * 0.012
		turn.x -= shove * 0.05
	# Working the pump or bolt.
	var work := weapon.work()
	if work > 0.0:
		var w := sin(work * PI)
		turn += Vector3(0.05, -0.02, 0.10 if kind == "sniper" else 0.05) * w * (1.0 - up * 0.6)
		at.y -= 0.010 * w * loose
	# One hand off for a throw: the gun sags and leans.
	_throw = minf(_throw + dt / _throw_time, 1.0)
	var sag := smoothstep(0.0, 0.16, _throw) * (1.0 - smoothstep(0.72, 1.0, _throw))
	at += Vector3(0.030, -0.060, 0.030) * sag
	turn += Vector3(-0.10, -0.16, -0.30) * sag
	# Recoil and switching.
	at += Vector3(0.0, _kick * 0.004, _kick * lerpf(0.050, 0.030, up))
	turn += Vector3(_kick * lerpf(0.075, 0.022, up), 0.0, _kick_side * _kick * 0.035)
	at.y -= _raise * 0.32
	turn.x -= _raise * 0.75
	_gun = Transform3D(Basis(Vector3.UP, turn.y) * Basis(Vector3.RIGHT, turn.x) * Basis(Vector3.BACK, turn.z), at)
	if bat:
		_gun.basis = _gun.basis * bat_basis(way, Vector3(0.05, -0.20, 1.0) if _model != "sledge" else CHOP_BACK)
	elif fists:
		_put_up_fists(charge, run)
	elif kind == "grenade":
		weapon.gone = _toss < 0.6 and _toss >= (Loadout.HAND_TICKS - Loadout.HAND_LEAVES) * GameConst.DT
		_put_up_other_hand(run)
	weapon.transform = _gun
	_hands(k, tuck if g.one_at_a_time and weapon.tilt == null else (1.0 if k > 0.0 else 0.0), up)
	_flash_time -= dt
	_flash.visible = _flash_time > 0.0
	if _flash.visible:
		_flash.position = _gun * (weapon.muzzle + Vector3(0, 0, -0.03))
		# Much weaker through the sights, or you couldn't see what you're shooting at.
		(_flash.material_override as ShaderMaterial).set_shader_parameter("power", lerpf(1.0, 0.25, up))


const CHOP_BACK := Vector3(0.05, 0.90, 0.90)


## Both fists are up, and one of them may be on its way out or back. Running, they go along with the steps.
func _put_up_fists(charge: float, run: float) -> void:
	var slow := 1.0 if _model == "fists" else 1.25
	var t := _swing / slow
	var side := 0 if _other else 1
	_out = [0.0, 0.0]
	_out[side] = smoothstep(0.0, 0.055, t) * (1.0 - smoothstep(0.085, 0.25, t))
	for i in 2:
		var far: float = _out[i]
		var back: float = _out[1 - i]
		var step := sin(_bob * 0.5) * (1.0 if i == 0 else -1.0)
		var at := (GUARD[i][0] as Vector3).lerp(PUNCH[i][0], far) + Vector3(0.0, -0.012, 0.030) * back
		at += Vector3(0.0, -0.030 + step * 0.012, step * 0.055) * run + Vector3(0.0, sin(_breath * 1.7 + i * 1.3) * 0.003, 0.0)
		var turned := (GUARD[i][1] as Vector3).lerp(PUNCH[i][1], far)
		var f := Transform3D(Basis(Vector3.UP, turned.y) * Basis(Vector3.RIGHT, turned.x) * Basis(Vector3.BACK, turned.z), at)
		if charge > 0.0: # the left arm across the body, see BRACE
			var braced := Transform3D(Basis.looking_at(Vector3(0.90, 0.30, -0.30), Vector3(0.0, 1.0, 0.25)), Vector3(0.060, 0.030, -0.020)) if i == 0 else Transform3D(Basis(Vector3.UP, 0.1) * Basis(Vector3.RIGHT, 0.35), Vector3(0.050, -0.045, 0.030))
			f = f.interpolate_with(braced, charge)
		if _swim > 0.0:
			f = f.interpolate_with(CharacterModel.stroke_at(STROKE, stroke, -1.0 if i == 0 else 1.0), smoothstep(0.0, 1.0, _swim))
		weapon.fists[i] = f


## Where the hand with the grenade is: in front of us, on the way back, or throwing it.
func _grenade_place() -> Vector3:
	var screen := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(16, 9)
	var wide := tan(deg_to_rad(LENS) * 0.5) * clampf(screen.x / maxf(screen.y, 1.0), 1.2, 2.1)
	var back := Vector3(NADE_BACK.x * wide * -NADE_BACK.z, NADE_BACK.y, NADE_BACK.z)
	var held := NADE_AT.lerp(back, _pull) + Vector3(0.0, sin(_pull * PI) * 0.018, 0.0)
	if _toss > 0.6:
		return held
	var i := 0
	while i < TOSS.size() - 2 and _toss > float(TOSS[i + 1][0]):
		i += 1
	var t := clampf((_toss - float(TOSS[i][0])) / (float(TOSS[i + 1][0]) - float(TOSS[i][0])), 0.0, 1.0)
	var a := (TOSS[i][1] as Vector3).lerp(TOSS[i][2], _pull) if i > 0 else held
	return a.lerp((TOSS[i + 1][1] as Vector3).lerp(TOSS[i + 1][2], _pull), t)


## With a grenade in the right hand, the left one stays low and comes up in front of us while the other goes back.
func _put_up_other_hand(run: float) -> void:
	var up := smoothstep(0.0, 1.0, _pull) * (1.0 - smoothstep(0.02, 0.16, _toss) if _toss < 0.6 else 1.0)
	var at := Vector3(-0.170, -0.330, -0.360).lerp(Vector3(-0.130, -0.170, -0.520), up)
	at += Vector3(0.0, sin(_breath * 1.7) * 0.003 - 0.03 * run, sin(_bob * 0.5) * 0.02 * _bob_size)
	at.y -= _raise * 0.32
	weapon.fists[0] = _gun.affine_inverse() * Transform3D(Basis(Vector3.UP, -0.22) * Basis(Vector3.RIGHT, 0.30) * Basis(Vector3.BACK, -0.70), at)


## How a bat is turned that points "way", with the wrists towards "back".
static func bat_basis(way: Vector3, back: Vector3) -> Basis:
	var y := (back - way * back.dot(way)).normalized()
	return Basis(y.cross(-way), y, -way)


func _hands(k: float, busy: float, up: float) -> void:
	var body := Basis.IDENTITY
	weapon.pocket = _gun.basis.inverse() * Vector3(-0.10, -0.28, 0.10)
	var left := weapon.left_hand(_data, k, busy)
	var right := weapon.right_hand(_data)
	if _throw < 1.0:
		_grenade.transform = weapon.throwing_hand(_data, _throw, _gun, THROW, left)
	if _grenade != null:
		_grenade.visible = _throw > 0.05 and _throw < 0.375
	for i in PersonData.BODY:
		_g[i] = body
	var low := Vector3(0.0, -up * 0.02 - _raise * 0.25, up * 0.02)
	for s in 2:
		var arm := B.ARM_L if s == 0 else B.ARM_R
		var at := _gun * (left.at if s == 0 else right.at)
		# The hands always reach the gun, however far away it is: the forearm comes from where
		# the shoulder would be, and the upper arm hangs below the picture.
		var from := SHOULDER_L.lerp(LOAD_SHOULDER, weapon.loading()) if s == 0 else SHOULDER_R.lerp(LOAD_SHOULDER_R, weapon.loading() if _model == "revolver" else 0.0)
		var fore := (from + low - at.origin).normalized()
		var upper := Vector3(-0.2 if s == 0 else 0.2, -0.75, 0.6)
		if weapon.kind() == "fists" and float(_out[s]) > 0.0: # the whole arm goes along with it
			fore = (from + low + PUNCH_FROM * Vector3(-1.0 if s == 0 else 1.0, 1.0, 1.0) * float(_out[s]) - at.origin).normalized()
			upper = upper.normalized().lerp(fore, float(_out[s]) * 0.75) # never all the way straight: then nobody knows where the elbow points
		if s == 0 and _charge > 0.0:
			# Elbow out to the front, so the arm and the shoulder go first.
			var brace := smoothstep(0.0, 1.0, _charge)
			fore = fore.lerp(BRACE, brace).normalized()
			upper = upper.lerp(Vector3(-0.35, -0.45, 1.0), brace)
		var elbow := at.origin + fore * _j[arm + 1].distance_to(_j[arm + 2])
		var shoulder := elbow + upper.normalized() * _j[arm].distance_to(_j[arm + 1])
		_p[arm - 1] = shoulder - (_j[arm] - _j[arm - 1])
		_reach(s, at, elbow - shoulder, body, 0.0)
	_put_on_rings(weapon)
	_bend_fingers(0, left)
	_bend_fingers(1, right)
	# The arms don't hang on a body here, so place both shoulders directly.
	_bones.set_bone_pose_rotation(B.HIPS, Quaternion.IDENTITY)
	for q: int in [B.CLAV_L, B.CLAV_R]:
		_bones.set_bone_pose_position(q, _p[q] - (_j[B.CHEST] - _j[B.HIPS]) - _j[B.HIPS])
		_bones.set_bone_pose_rotation(q, Quaternion.IDENTITY)
		for i in range(q + 1, q + 4):
			_bones.set_bone_pose_rotation(i, (_g[i - 1].transposed() * _g[i]).get_rotation_quaternion())
