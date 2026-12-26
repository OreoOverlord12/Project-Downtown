class_name CarView
extends Node3D
## The little RC car with the bomb, as seen by everyone.

var _wheels: Array[Node3D] = []
var _body := Node3D.new()
var _lamp: MeshInstance3D
var _motor: AudioStreamPlayer3D
var _spin := 0.0
var _blink := 0.0
var _hurry := 9.0
var _last_yaw := 0.0
var _lean := 0.0


static func create(team: int) -> CarView:
	var v := CarView.new()
	v._build(team)
	return v


func _build(team: int) -> void:
	add_child(_body)
	var mat := Things.material(GameConst.cloth_color(team))
	Things.add(_body, "rc_car", mat)
	_lamp = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.016
	ball.height = 0.032
	ball.radial_segments = 10
	ball.rings = 5
	_lamp.mesh = ball
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(3.0, 0.35, 0.25)
	_lamp.material_override = glow
	_lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp.position = Vector3(0, 0.305, 0.075)
	_body.add_child(_lamp)
	for x: float in [-0.145, 0.145]:
		for z: float in [-0.125, 0.125]:
			var w := Node3D.new()
			w.position = Vector3(x, 0.09, z)
			add_child(w)
			var tire := Things.add(w, "rc_wheel", mat)
			tire.rotation.y = 0.0 if x < 0.0 else PI
			_wheels.append(w)
	_add_motor()


func _add_motor() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_motor = AudioStreamPlayer3D.new()
	_motor.stream = Sfx.looping("car_motor")
	_motor.unit_size = 5.0
	_motor.max_distance = 45.0
	_motor.bus = Sfx.world_bus()
	add_child(_motor)


func place(at: Vector3, yaw: float) -> void:
	position = at
	rotation.y = yaw


func set_hurry(seconds_left: float) -> void:
	_hurry = seconds_left


## "quiet" cars belong to teammates: whatever you hear coming is an enemy's, or your own.
func run(dt: float, vel: Vector3, on_ground: bool, mine: bool, quiet := false) -> void:
	var speed := -(basis.inverse() * vel).z
	_spin += speed * dt / 0.09
	for w in _wheels:
		w.rotation.x = -_spin
	var turn := wrapf(rotation.y - _last_yaw, -PI, PI) / maxf(dt, 0.001)
	_last_yaw = rotation.y
	_lean = lerpf(_lean, clampf(turn * speed * 0.004, -0.2, 0.2), 1.0 - exp(-10.0 * dt))
	_body.rotation = Vector3(0.0 if on_ground else clampf(vel.y * 0.05, -0.4, 0.4), 0, _lean)
	_blink += dt * (2.0 if _hurry > 3.0 else 7.0)
	_lamp.visible = fmod(_blink, 1.0) < 0.5
	if _motor != null and quiet:
		_motor.stop()
	elif _motor != null:
		if not _motor.playing:
			_motor.play()
		_motor.volume_db = (-10.0 if mine else -4.0) + linear_to_db(maxf(Settings.num("effects_volume"), 0.0001))
		_motor.pitch_scale = 0.7 + absf(speed) * 0.09


func silence() -> void:
	if _motor != null:
		_motor.stop()
