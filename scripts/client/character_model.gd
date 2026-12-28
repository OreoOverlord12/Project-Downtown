class_name CharacterModel
extends Posable
## A player as others see them: a dressed body, moved entirely by code. Feet follow the
## speed, hands stay on the gun, and the head is always exactly where bullets can hit it.
## To use different characters later, replace the files in "models"; as long as they have
## the same bones, everything here keeps working.

## What a character is doing right now.
class Pose:
	var vel := Vector3.ZERO ## relative to the way they face
	var on_ground := true
	var pitch := 0.0
	var crouch := 0.0
	var flags := 0 ## the F_ flags in Protocol
	var swims := false

const SKINS: Array[Color] = [Color(0.86, 0.66, 0.53), Color(0.60, 0.40, 0.28), Color(0.76, 0.55, 0.41), Color(0.42, 0.27, 0.19), Color(0.82, 0.60, 0.45), Color(0.68, 0.47, 0.33)]
const EYE := Vector3(0.0, 0.047, -0.128) ## from the head joint
const HEAD_MIDDLE := Vector3(0.0, 0.033, -0.012)
## Throwing a grenade with the left hand: when it is where, measured from the shoulder, and how
## far the wrist is tipped back. The grenade leaves at 0.375.
const THROW_TIME := 0.533
const THROW: Array[Array] = [[0.0, Vector3(-0.08, -0.38, -0.10), 0.2], [0.10, Vector3(-0.16, -0.20, 0.06), 0.6], [0.24, Vector3(-0.15, 0.16, 0.24), 1.5],
	[0.375, Vector3(0.02, 0.34, -0.38), 0.0], [0.52, Vector3(0.12, -0.02, -0.52), -1.0], [0.75, Vector3(0.06, -0.34, -0.34), -1.1], [1.0, Vector3(0.0, -0.36, -0.30), -0.6]]
## Swinging the bat: when (in seconds) the hands are where, measured from the chest, which way the
## bat points, and how far the chest turns with it.
const SWING: Array[Array] = [[0.0, Vector3(0.17, 0.02, -0.24), Vector3(0.16, 0.92, 0.36), -0.35], [0.07, Vector3(0.19, 0.06, -0.26), Vector3(0.62, 0.62, 0.30), -0.60], [0.13, Vector3(0.10, -0.02, -0.40), Vector3(0.50, 0.12, -0.86), -0.05],
	[0.19, Vector3(-0.06, -0.06, -0.40), Vector3(-0.72, -0.05, -0.69), 0.45], [0.29, Vector3(-0.19, -0.04, -0.27), Vector3(-0.92, 0.05, 0.38), 0.75], [0.42, Vector3(-0.10, -0.02, -0.28), Vector3(-0.55, 0.70, 0.45), 0.40], [0.66, Vector3(0.17, 0.02, -0.24), Vector3(0.16, 0.92, 0.36), -0.35]]

## The same for the sledgehammer, which comes down over the head after 0.4 seconds. The last number is how far
## they bend forward.
const CHOP: Array[Array] = [[0.0, Vector3(0.17, 0.00, -0.25), Vector3(0.16, 0.92, 0.36), -0.35, 0.0], [0.14, Vector3(0.17, 0.16, -0.24), Vector3(0.12, 0.88, 0.46), -0.35, -0.06], [0.27, Vector3(0.09, 0.38, -0.18), Vector3(0.08, 0.55, 0.83), -0.20, -0.14],
	[0.34, Vector3(0.04, 0.34, -0.36), Vector3(0.02, 0.86, -0.50), 0.00, 0.02], [0.40, Vector3(0.00, 0.02, -0.50), Vector3(0.0, -0.10, -1.0), 0.08, 0.26], [0.47, Vector3(0.00, -0.10, -0.46), Vector3(0.0, -0.42, -0.90), 0.10, 0.34],
	[0.66, Vector3(0.00, -0.10, -0.44), Vector3(0.0, -0.38, -0.92), 0.08, 0.28], [0.95, Vector3(0.10, -0.06, -0.32), Vector3(0.08, 0.45, -0.88), -0.15, 0.08], [1.25, Vector3(0.17, 0.00, -0.25), Vector3(0.16, 0.92, 0.36), -0.35, 0.0]]
## Fists, measured from the chest: where they are (left, right) and how they're turned (up, to the left, and
## over), at rest and all the way out.
const GUARD: Array[Array] = [[Vector3(-0.095, 0.150, -0.330), Vector3(0.75, -0.25, 0.25)], [Vector3(0.115, 0.130, -0.255), Vector3(0.80, 0.25, -0.25)]]
const PUNCH: Array[Array] = [[Vector3(-0.020, 0.160, -0.780), Vector3(0.10, -0.10, -1.25)], [Vector3(0.020, 0.160, -0.735), Vector3(0.10, 0.14, 1.25)]]
## A grenade in the right hand, measured from that shoulder: in front of them, and pulled back all the way.
const NADE_AT := Vector3(-0.03, -0.09, -0.39)
const NADE_BACK := Vector3(0.20, 0.15, 0.16)
## Throwing it: when the hand is where, and how far it's tipped. It leaves the hand at the second place.
const TOSS: Array[Array] = [[0.0, Vector3.ZERO, 0.0], [0.100, Vector3(-0.03, 0.28, -0.42), -0.2], [0.190, Vector3(-0.12, -0.02, -0.52), -1.0], [0.333, Vector3(-0.08, -0.30, -0.34), -1.1]]
const TOSS_LEAVES := 0.100
## Swimming: when the left fist is where, measured from the chest, and how it's turned. The right one does the
## same on its side.
const STROKE: Array[Array] = [[0.0, Vector3(-0.07, 0.02, -0.58), Vector3(0.05, -0.10, -1.25)], [0.16, Vector3(-0.10, 0.03, -0.62), Vector3(0.05, 0.05, -1.25)], [0.42, Vector3(-0.44, -0.03, -0.36), Vector3(-0.10, 0.75, -1.0)],
	[0.60, Vector3(-0.36, -0.15, -0.16), Vector3(-0.35, 0.70, -0.8)], [0.78, Vector3(-0.12, -0.15, -0.24), Vector3(0.10, -0.35, -1.0)], [1.0, Vector3(-0.07, 0.02, -0.58), Vector3(0.05, -0.10, -1.25)]]

signal case_out(at: Vector3, vel: Vector3, model: String)

var class_index := 0
var weapon: WeaponModel
var last_step := false
var shadow_only := false ## for your own body: only its shadow shows

var _def: ClassDef
var _team := 0
var _mesh: MeshInstance3D
var _mat: ShaderMaterial
var _guns := {}
var _sights := PackedByteArray() ## what is on the guns, see Sights
var _worn := PackedByteArray() ## camos and skins, see Cosmetics
var _heat := false
var _lens := Vector4.ZERO ## where on the screen the heat shows, zero for everywhere
var _glow := 0.0

var _phase := 0.0
var _moving := 0.0
var _speed := 0.0
var _dir := Vector3(0, 0, -1)
var _hip_yaw := 0.0
var _feet_yaw := 0.0
var _feet_ready := false
var _turning := 0.0
var _air := 0.0
var _land := 0.0
var _was_air := false
var _kick := 0.0
var _since_shot := 9.0
var _aim := 0.0
var _sprint := 0.0
var _charge := 0.0
var _slide := 0.0
var _car := 0.0
var _reload := 0.0
var _reload_k := 0.0
var _reload_t := 0.0 ## seconds
var _left := {} ## rounds in every gun, by model
var _pistol := 0.0
var _wait := 0.0
var _throw := 1.0 ## how far along a throw is, 1 = not throwing
var _thrown: Node3D ## what is in the throwing hand until it leaves
var _swing := 9.0 ## seconds since the last swing or punch
var _other := false ## the next punch is with the left one
var _pull := 0.0 ## how far a grenade in the hand is pulled back
var _toss := 9.0 ## seconds since it was thrown; below 0 it's about to be
var _slot := 0
var _breath := randf() * TAU
var _swim := 0.0
var _stroke := randf() ## how far along a stroke is, 0..1


## A look is a number: which of the six skin colors, plus six for the older face.
static func is_older(look: int) -> bool:
	return look >= SKINS.size()


static func create(p_class: int, d: ClassDef, team: int, look := 2, number := Protocol.NO_NUMBER, sights := PackedByteArray(), worn := PackedByteArray()) -> CharacterModel:
	var m := CharacterModel.new()
	m._sights = sights
	m._worn = worn
	m.class_index = p_class
	m._build(d, team, look, number)
	return m


func _build(d: ClassDef, team: int, look: int, number: int) -> void:
	_def = d
	_team = team
	_make_bones(PersonData.of(d, is_older(look)))
	_mesh = MeshInstance3D.new()
	_mesh.mesh = _data.body
	_mesh.skin = _data.skin()
	_bones.add_child(_mesh)
	_mesh.skeleton = NodePath("..")
	_mesh.custom_aabb = AABB(Vector3(-0.9, -0.1, -1.1), Vector3(1.8, 2.3, 2.2))
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/person.gdshader")
	_mat.set_shader_parameter("sheet", _data.sheet)
	_mat.set_shader_parameter("team_color", GameConst.cloth_color(team))
	_mat.set_shader_parameter("skin", SKINS[posmod(look, SKINS.size())])
	_mat.set_shader_parameter("camo", Cosmetics.camo(_worn, class_index))
	_mat.set_shader_parameter("number", number if number >= 0 and number < 100 else -1)
	_mat.set_shader_parameter("number_front", _data.number_front)
	_mat.set_shader_parameter("number_back", _data.number_back)
	_mat.set_shader_parameter("digits", load("res://textures/digits.png"))
	_mesh.material_override = _mat
	_hold(d.primary.model)


func _hold(model: String) -> void:
	if weapon != null and weapon.model == model:
		return
	if weapon != null:
		weapon.visible = false
		weapon.reload_over()
	if not _guns.has(model):
		var w := WeaponModel.create(model, _team, false, Sights.of(_sights, model), _data.who, Cosmetics.skin(_worn, model))
		add_child(w)
		_guns[model] = w
		w.case_out.connect(func(at: Vector3, out: Vector3) -> void:
			var drops := w.model == "revolver"
			case_out.emit(w.global_transform * at, w.global_basis * out * (0.5 if drops else 1.3) + w.global_basis.x * (0.0 if drops else 0.6) + Vector3(0.0, -0.1 if drops else 1.4, 0.0), w.model))
		w.set_heat(_heat and _lens == Vector4.ZERO)
		if shadow_only:
			_shade_only(w, true)
	weapon = _guns[model]
	weapon.visible = true
	weapon.gone = false
	_toss = 9.0


## Called every frame. Far away and out of sight characters move in bigger steps.
func animate(dt: float, pose: Pose, distance: float) -> void:
	_advance(dt, pose)
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = 0.0 if distance < 22.0 else (0.03 if distance < 45.0 else 0.05)
	_set_pose(pose)


func _advance(dt: float, pose: Pose) -> void:
	var flat := Vector3(pose.vel.x, 0.0, pose.vel.z)
	var speed := flat.length()
	_speed = lerpf(_speed, speed, 1.0 - exp(-12.0 * dt))
	_moving = move_toward(_moving, 1.0 if speed > 0.6 and pose.on_ground else 0.0, dt * 6.0)
	if speed > 0.4:
		_dir = _dir.slerp(flat / speed, 1.0 - exp(-12.0 * dt)) if _dir.dot(flat / speed) > -0.95 else flat / speed
		_dir = _dir.normalized()
	var flags := pose.flags
	var before := _phase
	_phase = fposmod(_phase + dt * _cadence() * (1.0 if _moving > 0.0 else 0.0), 1.0)
	last_step = pose.on_ground and speed > 1.0 and (flags & Protocol.F_SLIDE) == 0 and (floorf(before * 2.0) != floorf(_phase * 2.0))
	_swim = move_toward(_swim, 1.0 if pose.swims else 0.0, dt * 5.0)
	if _swim > 0.0:
		var from := _stroke
		_stroke = fposmod(_stroke + dt * stroke_rate(speed), 1.0)
		last_step = last_step or (pose.swims and _stroke < from) # a stroke makes a sound like a step does
	# Hips turn towards the way they run; walking backwards they turn the other way.
	var want := 0.0
	if speed > 0.6:
		want = atan2(-_dir.x, -_dir.z)
		if absf(want) > 1.85:
			want = wrapf(want + PI, -PI, PI)
		want = clampf(want, -0.95, 0.95)
	_hip_yaw = lerpf(_hip_yaw, want, 1.0 - exp(-10.0 * dt))
	# Standing still, the feet stay put until the body has turned far enough.
	var yaw := rotation.y
	if not _feet_ready or speed > 0.6 or not pose.on_ground:
		_feet_yaw = yaw if not _feet_ready else lerp_angle(_feet_yaw, yaw, 1.0 - exp(-14.0 * dt))
		_feet_ready = true
		_turning = 0.0
	else:
		var off := angle_difference(_feet_yaw, yaw)
		if _turning <= 0.0 and absf(off) > 0.85:
			_turning = 1.0
		if _turning > 0.0:
			_feet_yaw = lerp_angle(_feet_yaw, yaw, 1.0 - exp(-13.0 * dt))
			_turning -= dt * 3.4
		elif absf(off) > 1.25:
			_feet_yaw = yaw - signf(off) * 1.25
	var was := _air
	_air = move_toward(_air, 0.0 if pose.on_ground else 1.0, dt * (9.0 if pose.on_ground else 6.0))
	if pose.on_ground and _was_air and was > 0.5:
		_land = 1.0
	_was_air = not pose.on_ground
	_land = move_toward(_land, 0.0, dt * 4.5)
	_kick = move_toward(_kick, 0.0, dt * 7.0)
	_throw = minf(_throw + dt / THROW_TIME, 1.0)
	_since_shot += dt
	var busy := _since_shot < 0.45 or (flags & Protocol.F_RELOAD) != 0 or _throw < 1.0 or _toss < 0.5 or _pull > 0.1
	_aim = move_toward(_aim, 1.0 if flags & Protocol.F_AIM else 0.0, dt * 6.0)
	_sprint = move_toward(_sprint, 1.0 if (flags & Protocol.F_SPRINT) != 0 and not busy else 0.0, dt * 5.5)
	_charge = move_toward(_charge, 1.0 if flags & Protocol.F_CHARGE else 0.0, dt * 9.0)
	_slide = move_toward(_slide, 1.0 if flags & Protocol.F_SLIDE else 0.0, dt * 6.5)
	_car = move_toward(_car, 1.0 if flags & Protocol.F_CAR else 0.0, dt * 5.0)
	_slot = GameConst.Slot.MELEE if flags & Protocol.F_MELEE else (GameConst.Slot.SECOND if flags & Protocol.F_PISTOL else GameConst.Slot.MAIN)
	var gun := _def.weapon(_slot)
	var holds: String = gun.model if not (flags & Protocol.F_HOLDING) else _def.grenade.model
	_pistol = move_toward(_pistol, {"pistol": 1.0, "bat": 1.0, "grenade": 1.0, "fists": 0.6}.get(WeaponModel.KINDS.get(holds, ""), 0.0), dt * 6.0)
	_swing += dt
	_toss += dt
	_pull = lerpf(_pull, float((flags >> Protocol.F_PULL_SHIFT) & Protocol.F_PULL_BITS) / Protocol.F_PULL_BITS if flags & Protocol.F_HOLDING else 0.0, 1.0 - exp(-14.0 * dt))
	if flags & Protocol.F_RELOAD:
		_reload_k = fposmod(_reload_k + dt / gun.reload_time, 1.0) if gun.one_at_a_time else minf(_reload_k + dt / maxf(gun.reload_time, 0.2), 1.0)
		_reload_t += dt
		_reload = move_toward(_reload, 1.0, dt * 7.0)
	else:
		if _reload_t > 0.0:
			_loaded_up(gun)
			weapon.reload_over()
		_reload_t = 0.0
		_reload_k = 0.0
		_reload = move_toward(_reload, 0.0, dt * 7.0)
	_hold("controller" if _car > 0.5 else ("fists" if pose.swims else holds))
	weapon.gone = weapon.kind() == "grenade" and _toss >= TOSS_LEAVES and _toss < 1.0
	if weapon.model == gun.model and weapon.tilt != null:
		_show_loading(gun)
	weapon.animate(dt)
	_breath = fposmod(_breath + dt * 1.6, TAU)


## Strokes per second while swimming.
static func stroke_rate(speed: float) -> float:
	return 0.45 + 0.20 * speed


## Where a fist is, at that point of a stroke. "side" is -1 for the left one.
static func stroke_at(plan: Array[Array], t: float, side: float) -> Transform3D:
	var i := 0
	while i < plan.size() - 2 and t > float(plan[i + 1][0]):
		i += 1
	var k := smoothstep(0.0, 1.0, clampf((t - float(plan[i][0])) / (float(plan[i + 1][0]) - float(plan[i][0])), 0.0, 1.0))
	var at := (plan[i][1] as Vector3).lerp(plan[i + 1][1], k)
	var turned := (plan[i][2] as Vector3).lerp(plan[i + 1][2], k)
	return Transform3D(Basis(Vector3.UP, turned.y * -side) * Basis(Vector3.RIGHT, turned.x) * Basis(Vector3.BACK, turned.z * -side), Vector3(at.x * -side, at.y, at.z))


## Double steps per second.
func _cadence() -> float:
	return lerpf(clampf(0.75 + _speed * 0.195, 0.9, 2.35), 1.55, _charge) # big heavy steps while charging


func _set_pose(pose: Pose) -> void:
	var crouch := smoothstep(0.0, 1.0, pose.crouch)
	var pitch := pose.pitch
	var slide := smoothstep(0.0, 1.0, _slide)
	var charge := smoothstep(0.0, 1.0, _charge)
	var run := clampf(_speed / 6.0, 0.0, 1.0) * _moving * (1.0 - slide)
	var ahead := -_dir.z ## 1 while running forward, -1 backward
	var step := sin(_phase * TAU)
	var two_hands := 1.0 - _pistol * 0.75
	# --- body
	var feet := angle_difference(rotation.y, _feet_yaw)
	var hips_yaw := feet * 0.55 + _hip_yaw * _moving * 0.8 + step * 0.10 * run
	var lean := (0.05 + 0.13 * run * maxf(ahead, -0.3) + 0.12 * _sprint) * (1.0 - crouch) + crouch * 0.42 + _land * 0.18 - _air * 0.04
	lean = lerpf(lerpf(lean, -0.30, slide), 0.74, charge) + 0.22 * _swim
	var side := -_dir.x * run * 0.07
	var chest_yaw := lerpf(lerpf(-0.42 * two_hands, -0.10, _car), -0.10, _sprint) - step * 0.16 * run * (0.35 + 0.65 * _sprint)
	# Charging: the left shoulder goes first, and the whole body rocks with every step.
	chest_yaw = lerpf(chest_yaw, -0.92 - step * 0.10, charge)
	hips_yaw = lerpf(hips_yaw, -0.28 + step * 0.12, charge)
	side += step * 0.10 * charge
	if _throw < 1.0: # wind up, and put the shoulder into it
		chest_yaw += 0.55 * smoothstep(0.0, 0.22, _throw) * (1.0 - smoothstep(0.24, 0.40, _throw)) - 0.45 * smoothstep(0.26, 0.42, _throw) * (1.0 - smoothstep(0.55, 1.0, _throw))
	var held := weapon.kind()
	if held == "bat":
		var now := _swung()
		chest_yaw += float(now[2]) * (1.0 - _sprint * 0.5) * (1.0 - charge)
		lean += float(now[3])
	elif held == "fists": # the shoulder goes along
		chest_yaw += (_out(0) * -0.45 + _out(1) * 0.55) * (1.0 - charge)
	elif held == "grenade":
		chest_yaw += -0.60 * _pull * (1.0 - _tossed()) + 0.45 * _tossed()
	var up_down := pitch * (0.42 if pitch > 0.0 else 0.50) * (1.0 - _car)
	_g[B.HIPS] = Basis(Vector3.UP, hips_yaw) * Basis(Vector3.RIGHT, -lean * 0.45) * Basis(Vector3.BACK, side - step * 0.04 * run)
	_g[B.SPINE] = Basis(Vector3.UP, lerpf(hips_yaw, chest_yaw, 0.5)) * Basis(Vector3.RIGHT, -lean * 0.8 + up_down * 0.45) * Basis(Vector3.BACK, side)
	_g[B.CHEST] = Basis(Vector3.UP, chest_yaw) * Basis(Vector3.RIGHT, -lean * 1.05 + up_down + sin(_breath) * 0.010) * Basis(Vector3.BACK, side)
	var look := pitch * 0.85 - _car * 0.55
	var tilt := -0.13 * _aim * two_hands
	_g[B.HEAD] = Basis(Vector3.UP, -0.10 * charge) * Basis(Vector3.RIGHT, look - charge * 0.12) * Basis(Vector3.BACK, tilt - charge * 0.12)
	_g[B.NECK] = _g[B.CHEST].slerp(_g[B.HEAD], 0.5)
	# --- the hips go wherever they must for the head to be in the right place
	var o := _g[B.HIPS] * (_j[B.SPINE] - _j[B.HIPS]) + _g[B.SPINE] * (_j[B.CHEST] - _j[B.SPINE]) + _g[B.CHEST] * (_j[B.NECK] - _j[B.CHEST]) + _g[B.NECK] * (_j[B.HEAD] - _j[B.NECK]) + _g[B.HEAD] * HEAD_MIDDLE
	var head_y := _def.height(pose.crouch) - _def.head_radius * 1.05
	var bounce := (absf(cos(_phase * TAU)) - 0.6) * lerpf(0.045, 0.085, charge) * run * (1.0 - crouch * 0.6) - _land * 0.07
	var hip := Vector3(-o.x, maxf(head_y + bounce - o.y, 0.30), -o.z - 0.02)
	_p[B.HIPS] = hip
	for i: int in [B.SPINE, B.CHEST, B.NECK, B.HEAD, B.CLAV_L, B.CLAV_R]:
		var up := PersonData.PARENTS[i]
		_p[i] = _p[up] + _g[up] * (_j[i] - _j[up])
	_legs(pose, crouch, run, hips_yaw, feet)
	_hands(pitch, step, run, crouch)
	_show_pose()


func _legs(pose: Pose, crouch: float, run: float, hips_yaw: float, feet: float) -> void:
	var duty := lerpf(0.60, 0.34, clampf((_speed - 1.5) / 4.0, 0.0, 1.0))
	var half := minf(_speed * duty / _cadence() * 0.5, lerpf(0.52, 0.60, _charge) - crouch * 0.14)
	var lift := lerpf(0.09, 0.30, clampf((_speed - 1.5) / 5.0, 0.0, 1.0)) * (1.0 - crouch * 0.5) * (1.0 - 0.45 * _charge)
	var slide := smoothstep(0.0, 1.0, _slide)
	var slide_turn := Basis(Vector3.UP, clampf(atan2(-_dir.x, -_dir.z), -1.2, 1.2))
	var ground_yaw := lerpf(feet, _hip_yaw, _moving)
	var turn := Basis(Vector3.UP, ground_yaw)
	var ankle := _j[B.FOOT_L].y
	for s in 2:
		var sg := -1.0 if s == 0 else 1.0
		var thigh := B.THIGH_L if s == 0 else B.THIGH_R
		var shin := thigh + 1
		var foot := thigh + 2
		var toe := thigh + 3
		_p[thigh] = _p[B.HIPS] + _g[B.HIPS] * (_j[thigh] - _j[B.HIPS])
		# Standing: left foot in front, right foot back and turned out.
		var stand := turn * Vector3(sg * (0.15 - crouch * 0.02), 0.0, sg * (0.13 + crouch * 0.17))
		var stand_yaw := ground_yaw + (0.12 if s == 0 else -0.55)
		var heel := crouch * 0.95 if s == 1 else 0.0
		var height := 0.0
		if _turning > 0.0:
			height = maxf(0.0, sin(_turning * TAU + (0.0 if s == 0 else PI))) * 0.05
		# Moving: push back on the ground, then swing forward through the air.
		var u := fposmod(_phase + (0.0 if s == 0 else 0.5), 1.0)
		var along: float
		var go_heel: float
		var go_height := 0.0
		if u < duty:
			var k := u / duty
			along = lerpf(half, -half, k)
			go_heel = smoothstep(0.55, 1.0, k) * (0.35 + 0.65 * run)
		else:
			var k := (u - duty) / (1.0 - duty)
			along = lerpf(-half, half, smoothstep(0.0, 1.0, k))
			go_heel = lerpf(0.35 + 0.95 * run, -0.30, smoothstep(0.0, 0.9, k))
			go_height = lift * sin(PI * pow(k, 0.8))
		var backward := clampf(-_dir.dot(turn * Vector3(0, 0, -1)), 0.0, 1.0)
		go_heel = lerpf(go_heel, 0.15, backward * 0.7)
		var move := turn * Vector3(sg * (0.10 - 0.02 * run), 0.0, 0.0) + _dir * along
		var at := stand.lerp(move, _moving)
		var yaw := lerpf(stand_yaw, ground_yaw - sg * 0.10, _moving)
		heel = lerpf(heel, go_heel + crouch * 0.25, _moving)
		height = lerpf(height, go_height, _moving)
		# In the air: one knee up, the other leg trailing.
		if _air > 0.0:
			var hang := _p[thigh] + turn * (Vector3(sg * 0.03, -0.60, -0.20) if s == 0 else Vector3(sg * 0.03, -0.72, 0.22))
			if _swim > 0.0: # kicking, one leg and then the other
				var kick := sin(_stroke * TAU * 2.0 + s * PI)
				hang = hang.lerp(_p[thigh] + turn * Vector3(sg * 0.06, -0.70 + 0.05 * absf(kick), 0.10 + 0.24 * kick), _swim)
			at = at.lerp(Vector3(hang.x, 0.0, hang.z), _air)
			height = lerpf(height, maxf(hang.y - ankle, 0.0), _air)
			heel = lerpf(heel, 0.35 if s == 0 else 0.8, _air)
		# Charging, the weight is behind the shoulder, so the feet push from further back.
		at += Vector3(0.0, 0.0, 0.16 * _charge)
		# Sliding: the right leg out in front with the toes up, the left one folded under the body.
		if slide > 0.0:
			var there := _p[B.HIPS] + slide_turn * (Vector3(-0.16, 0.0, -0.24) if s == 0 else Vector3(0.10, 0.0, -0.80))
			at = at.lerp(Vector3(there.x, 0.0, there.z), slide)
			height = lerpf(height, 0.02 if s == 0 else 0.03, slide)
			heel = lerpf(heel, 0.10 if s == 0 else -0.75, slide)
			yaw = lerpf(yaw, slide_turn.get_euler().y + (0.5 if s == 0 else -0.15), slide)
		var tip := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -heel)
		_g[foot] = tip
		_g[toe] = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -heel * (0.15 if height < 0.02 else 0.8))
		# The ball of the foot carries the weight: raising the heel lifts the ankle.
		var ball := _j[toe] - _j[foot]
		var flat := Basis(Vector3.UP, yaw) * ball
		var target := Vector3(at.x, ankle + height, at.z) + flat - tip * ball
		var knee := Basis(Vector3.UP, lerpf(hips_yaw, yaw, 0.6)) * Vector3(sg * (0.10 + crouch * (0.10 if s == 0 else -0.02)), 0.15 - crouch * (0.0 if s == 0 else 0.5), -1.0)
		if slide > 0.0:
			knee = knee.lerp(slide_turn * (Vector3(-0.75, 0.8, -0.6) if s == 0 else Vector3(0.15, 1.0, -0.2)), slide)
		_two_bones(thigh, shin, foot, target, knee, _leg_rest, s * 2)
		_p[toe] = _p[foot] + _g[foot] * (_j[toe] - _j[foot])


func _hands(pitch: float, step: float, run: float, crouch: float) -> void:
	var aim := Basis(Vector3.RIGHT, pitch)
	var eye := _p[B.HEAD] + _g[B.HEAD] * EYE
	var chest := _p[B.CHEST] + _g[B.CHEST] * (_j[B.NECK] - _j[B.CHEST]) * 0.55
	var shoulder := _p[B.CLAV_R] + _g[B.CHEST] * (_j[B.ARM_R] - _j[B.CLAV_R])
	var pistol := weapon.kind() == "pistol"
	var car := weapon.model == "controller" or weapon.model == "claymore" # both hands around it
	var shotgun := weapon.model == "shotgun"
	var gun: Transform3D
	if weapon.model == "claymore":
		gun = Transform3D(Basis(Vector3.RIGHT, 0.12), chest + Vector3(0.0, -0.20, -0.36))
	elif car:
		gun = Transform3D(Basis(Vector3.RIGHT, 0.10), chest + Vector3(0.0, -0.13, -0.34))
	elif weapon.kind() == "fists":
		gun = Transform3D(aim, chest)
		_put_up_fists(gun, shoulder, step, run)
	elif weapon.kind() == "grenade":
		gun = _hold_grenade(aim, shoulder, chest, step, run)
	elif weapon.kind() == "bat":
		# Up at the right shoulder. Running, it goes along with the arms; charging, it's in one hand.
		var now := _swung()
		var way := Basis(Vector3.RIGHT, pitch * 0.6) * (now[1] as Vector3)
		var at := chest + Basis(Vector3.UP, _g[B.CHEST].get_euler().y * 0.4) * (now[0] as Vector3) + Vector3(0.0, step * 0.02, step * 0.03) * run
		if _charge > 0.0:
			var tuck := smoothstep(0.0, 1.0, _charge)
			at = at.lerp(shoulder + Vector3(0.18, -0.42 + step * 0.02, -0.08), tuck)
			way = way.slerp(Vector3(0.05, 0.55, -0.83).normalized(), tuck)
		gun = Transform3D(ViewModel.bat_basis(way, Vector3(0.05, -0.25, 1.0) if weapon.model != "sledge" else ViewModel.CHOP_BACK), at)
	else:
		# From the hip, up to the eye while aiming.
		var hip: Vector3
		var sights: Vector3
		if pistol:
			hip = chest + aim * Vector3(0.07, 0.06, -0.47)
			sights = eye + aim * (Vector3(0.012, -0.012, -0.44) - Vector3(0, weapon.sight.y, weapon.shoulder))
		else:
			hip = shoulder + aim * Vector3(-0.055, -0.115, -0.295)
			sights = eye + aim * (Vector3(0.030, -0.005, -0.11) - Vector3(0, weapon.sight.y, weapon.shoulder))
		var at := hip.lerp(sights, smoothstep(0.0, 1.0, _aim))
		var turn := aim
		if _reload > 0.0:
			# Out in front, tipped towards the other hand.
			turn = turn * Basis(Vector3.RIGHT, 0.22 * _reload) * Basis(Vector3.BACK, (-0.45 if shotgun else 0.30) * _reload)
			at += (Vector3(-0.03, 0.0, -0.13) if shotgun else Vector3(-0.02, -0.03, -0.05)) * _reload
		if _sprint > 0.0:
			var carry := _sprint
			var across := _g[B.CHEST] * (Basis(Vector3.UP, 0.95) * Basis(Vector3.RIGHT, -0.42 if not pistol else -0.9))
			var hold := chest + _g[B.CHEST] * Vector3(0.115 + step * 0.03 * run, -0.17, -0.27 + step * 0.02 * run)
			if pistol:
				across = _g[B.CHEST] * Basis(Vector3.RIGHT, -0.75) * Basis(Vector3.UP, 0.35)
				hold = chest + _g[B.CHEST] * Vector3(0.10, -0.10 + step * 0.03, -0.30)
			turn = Basis(turn.get_rotation_quaternion().slerp(across.get_rotation_quaternion(), smoothstep(0.0, 1.0, carry)))
			at = at.lerp(hold, smoothstep(0.0, 1.0, carry))
		if _charge > 0.0:
			# Low at the right side, in one hand.
			var tuck := smoothstep(0.0, 1.0, _charge)
			var held := Basis(Vector3.UP, 0.12) * Basis(Vector3.RIGHT, 0.16 + step * 0.07) * Basis(Vector3.BACK, -0.20)
			turn = Basis(turn.get_rotation_quaternion().slerp(held.get_rotation_quaternion(), tuck))
			at = at.lerp(shoulder + Vector3(0.20, -0.47 + step * 0.02, -0.06), tuck)
		at += turn * Vector3(0.0, 0.010 * _kick, 0.055 * _kick)
		turn = turn * Basis(Vector3.RIGHT, 0.075 * _kick)
		at += Vector3(step * 0.006, absf(step) * 0.010, 0.0) * run * (1.0 - _aim * 0.6)
		gun = Transform3D(turn, at)
	weapon.transform = gun
	var left := weapon.left_hand(_data, _reload_k, smoothstep(0.0, 1.0, _reload))
	var right := weapon.right_hand(_data)
	if _throw < 1.0 and not car:
		var from := _p[B.CLAV_L] + _g[B.CHEST] * (_j[B.ARM_L] - _j[B.CLAV_L])
		var way: Array[Array] = []
		for q in THROW:
			way.append([q[0], from + Basis(Vector3.RIGHT, pitch * 0.6) * (q[1] as Vector3), q[2]])
		var held := weapon.throwing_hand(_data, _throw, gun, way, left)
		if _thrown != null:
			_thrown.transform = held.scaled_local(Vector3.ONE * 1.1)
	if _thrown != null:
		_thrown.visible = _throw > 0.04 and _throw < 0.375 and not car
	var hold := gun * left.at
	var elbow := Vector3(-0.55 - crouch * 0.2, -1.0, 0.15)
	if _charge > 0.0 and not car:
		# The left arm in front of the chest, fist closed, elbow first.
		var brace := smoothstep(0.0, 1.0, _charge)
		var fist := chest + _g[B.CHEST] * Vector3(0.12, 0.03, -0.27)
		var from := _p[B.CLAV_L] + _g[B.CHEST] * (_j[B.ARM_L] - _j[B.CLAV_L])
		hold = WeaponModel.between(hold, fist_at(fist, fist - from - Vector3(0.0, 0.0, -0.35)), brace, Vector3(-0.05, 0.0, -0.05))
		elbow = elbow.lerp(Vector3(-0.45, -0.25, -1.0), brace)
		left.from = weapon.model + "/l" if weapon.kind() not in ["fists", "grenade"] else "fists/l"
		left.to = FIST
		left.part = brace
	_reach(0, hold, elbow, _g[B.CHEST])
	_reach(1, gun * right.at, Vector3(0.75, -1.0, 0.30) if not car else Vector3(0.6, -1.0, 0.2), _g[B.CHEST])
	_put_on_rings(weapon)
	_bend_fingers(0, left)
	_bend_fingers(1, right)


## Where the hands with the bat or the hammer are right now, the way it points, how far the chest is turned, and
## how far they bend forward.
func _swung() -> Array:
	var plan := CHOP if weapon.model == "sledge" else SWING
	var i := 0
	while i < plan.size() - 2 and _swing > float(plan[i + 1][0]):
		i += 1
	var t := clampf((_swing - float(plan[i][0])) / (float(plan[i + 1][0]) - float(plan[i][0])), 0.0, 1.0)
	return [(plan[i][1] as Vector3).lerp(plan[i + 1][1], t), (plan[i][2] as Vector3).normalized().slerp((plan[i + 1][2] as Vector3).normalized(), t), lerpf(plan[i][3], plan[i + 1][3], t),
		lerpf(plan[i][4], plan[i + 1][4], t) if (plan[i] as Array).size() > 4 else 0.0]


## How far out a fist is right now, 0..1. 0 is the left one.
func _out(side: int) -> float:
	if side != (0 if _other else 1):
		return 0.0
	return smoothstep(0.0, 0.07, _swing) * (1.0 - smoothstep(0.11, 0.28, _swing))


## Both fists in front of the face, and one of them may be on its way out or back.
func _put_up_fists(gun: Transform3D, shoulder: Vector3, step: float, run: float) -> void:
	var low := maxf(run * 0.5, _sprint)
	for i in 2:
		var far := _out(i)
		var swing := step * (1.0 if i == 0 else -1.0)
		var at := (GUARD[i][0] as Vector3) + Vector3(0.0, -0.17 + swing * 0.03, 0.05 + swing * 0.11) * low
		var turned := (GUARD[i][1] as Vector3).lerp(PUNCH[i][1], far)
		at = at.lerp(PUNCH[i][0], far)
		var f := Transform3D(Basis(Vector3.UP, turned.y) * Basis(Vector3.RIGHT, turned.x) * Basis(Vector3.BACK, turned.z), at)
		if _charge > 0.0 and i == 1: # low at the side
			f = f.interpolate_with(gun.affine_inverse() * Transform3D(Basis(Vector3.RIGHT, -0.5), shoulder + Vector3(0.14, -0.40 + step * 0.04, -0.10)), smoothstep(0.0, 1.0, _charge))
		if _swim > 0.0:
			f = f.interpolate_with(gun.affine_inverse() * Transform3D(Basis.IDENTITY, gun.origin) * stroke_at(STROKE, _stroke, -1.0 if i == 0 else 1.0), smoothstep(0.0, 1.0, _swim))
		weapon.fists[i] = f


## How far along a throw out of the hand is: 0 before it, 1 when the grenade is gone.
func _tossed() -> float:
	return smoothstep(0.0, TOSS_LEAVES + 0.05, _toss) * (1.0 - smoothstep(0.28, 0.5, _toss))


## The right hand with a grenade: in front of them, next to the head, or throwing. The other hand points the way.
func _hold_grenade(aim: Basis, shoulder: Vector3, chest: Vector3, step: float, run: float) -> Transform3D:
	var held := NADE_AT.lerp(NADE_BACK, _pull) + Vector3(0.05 * sin(_pull * PI), 0.0, 0.0)
	held += Vector3(0.0, step * 0.02 - 0.05 * _sprint, step * 0.05) * run * (1.0 - _pull)
	var tip := _pull * 0.9
	if _toss >= 0.0 and _toss < 0.6:
		var i := 0
		while i < TOSS.size() - 2 and _toss > float(TOSS[i + 1][0]):
			i += 1
		var t := clampf((_toss - float(TOSS[i][0])) / (float(TOSS[i + 1][0]) - float(TOSS[i][0])), 0.0, 1.0)
		held = (held if i == 0 else TOSS[i][1] as Vector3).lerp(TOSS[i + 1][1], t)
		tip = lerpf(tip if i == 0 else float(TOSS[i][2]), TOSS[i + 1][2], t)
	var gun := Transform3D(aim * Basis(Vector3.RIGHT, tip) * Basis(Vector3.BACK, -0.15), shoulder + aim * held)
	var up := _pull * (1.0 - _tossed())
	var other := chest + aim * Vector3(-0.15, -0.19 - step * 0.02 * run, -0.24 - step * 0.05 * run).lerp(Vector3(-0.17, 0.10, -0.50), up)
	weapon.fists[0] = gun.affine_inverse() * Transform3D(aim * Basis(Vector3.RIGHT, 0.25) * Basis(Vector3.BACK, -0.6), other)
	return gun


func fire() -> void:
	_since_shot = 0.0
	if weapon.kind() in ["bat", "fists"]:
		_swing = 0.0
		_other = not _other
		return
	_kick = 1.0
	_left[_def.weapon(_slot).model] = maxi(_rounds(_def.weapon(_slot)) - 1, 0)
	if weapon.kind() != "grenade": # then the shot is from before they took it out
		weapon.fire(_def.weapon(_slot).fire_interval)


## Nobody tells us how many rounds others have in their guns, so we count their shots.
func _rounds(gun: WeaponDef) -> int:
	return clampi(_left.get(gun.model, gun.magazine), 0, gun.magazine)


func _show_loading(gun: WeaponDef) -> void:
	if _reload_t <= 0.0:
		weapon.sync(_rounds(gun))
		return
	var had := mini(_rounds(gun), gun.magazine - 1) # it isn't full, or they wouldn't be loading
	if not gun.one_at_a_time:
		weapon.sync(had)
		var total := gun.whole_ticks(had) * GameConst.DT
		weapon.load_fold(minf(_reload_t, total), total)
		return
	var along := maxf(_reload_t - gun.open_time, 0.0) / gun.reload_time
	var done := mini(floori(along), gun.magazine - had)
	var closing := clampf((_reload_t - gun.open_time - (gun.magazine - had) * gun.reload_time) / gun.close_time, 0.0, 1.0)
	weapon.load_drum(minf(_reload_t, gun.open_time), 1.0 if closing > 0.0 else along - floorf(along), done == 0, closing)
	weapon.sync(had + done)


func _loaded_up(gun: WeaponDef) -> void:
	var had := mini(_rounds(gun), gun.magazine - 1)
	if gun.one_at_a_time:
		_left[gun.model] = mini(had + maxi(floori((_reload_t - gun.open_time) / gun.reload_time + 0.3), 0), gun.magazine)
	elif _reload_t > gun.whole_ticks(had) * GameConst.DT * 0.8:
		_left[gun.model] = gun.magazine


## "leaves" is how many seconds until "model" leaves the hand: the right one if it's in there, otherwise it's the
## quick throw with the left one.
func throw(leaves: float, model := "grenade") -> void:
	if weapon.model == model:
		_toss = TOSS_LEAVES - leaves
		return
	_throw = clampf(0.375 - leaves / THROW_TIME, 0.0, 0.375)
	if _thrown != null:
		_thrown.queue_free()
	_thrown = Node3D.new()
	add_child(_thrown)
	var m := Things.add(_thrown, model, Things.material(GameConst.cloth_color(_team)))
	if m != null and shadow_only:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	elif model == "molotov":
		_thrown.add_child(ViewModel.burning_rag(false))
	_thrown.visible = false


## A glow around someone who can't be hurt (or, while Bob charges, hardly).
func set_glow(amount: float) -> void:
	if amount != _glow:
		_glow = amount
		_mat.set_shader_parameter("shield", amount)


## Hides the body but keeps its shadow.
func set_shadow_only(on: bool) -> void:
	if on == shadow_only:
		return
	shadow_only = on
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for w: WeaponModel in _guns.values():
		_shade_only(w, on)


static func _shade_only(w: WeaponModel, on: bool) -> void:
	for n in w.find_children("*", "MeshInstance3D", true, false):
		if n is MeshInstance3D:
			(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Where a sole is right now, measured from where they stand. 0 is left, 1 is right.
func sole(side: int) -> Vector3:
	var b := B.FOOT_L if side == 0 else B.FOOT_R
	return basis * (_p[b] + _g[b] * Vector3(0, -_j[b].y, -0.05))


## Glowing hot, for the infrared scope. With "glass" only inside of that part of the screen, see
## ViewModel.glass_on_screen().
func set_heat(on: bool, glass := PackedVector2Array()) -> void:
	var lens := glass_turn(glass)
	if on and lens != Vector4.ZERO:
		_mat.set_shader_parameter("lens_at", glass[0])
	if on == _heat and (lens == _lens or not on):
		return
	_heat = on
	_lens = lens
	_mat.set_shader_parameter("heat", 1.0 if on else 0.0)
	_mat.set_shader_parameter("lens_turn", lens)
	for w: WeaponModel in _guns.values():
		w.set_heat(on and lens == Vector4.ZERO)


## Turns a place on the screen into a place on the glass, from -1 to 1 both ways.
static func glass_turn(glass: PackedVector2Array) -> Vector4:
	if glass.size() < 3:
		return Vector4.ZERO
	var size := glass[1].cross(glass[2])
	if absf(size) < 1e-7:
		return Vector4.ZERO
	return Vector4(glass[2].y, -glass[2].x, -glass[1].y, glass[1].x) / size


func muzzle_position() -> Vector3:
	return weapon.global_transform * weapon.muzzle


## A copy of this body in its current pose, to fall over after a knockout.
func leave_body() -> FallenBody:
	return FallenBody.create(self, _data, _bones, _mat)
