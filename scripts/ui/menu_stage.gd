class_name MenuStage
extends Node3D
## The scene behind the main menu: the classes on the crossing in front of the diner.

const SPOT := Vector3(3.0, 0.0, -1.2)

var map: GameMap
var _camera := Camera3D.new()
var _models: Array[CharacterModel] = []
var _poses: Array[CharacterModel.Pose] = []
var _time := 0.0


func _ready() -> void:
	map = (load(GameConst.CITY) as PackedScene).instantiate() as GameMap
	add_child(map)
	map.load_look()
	map.match_brightness()
	for info in map.get_doors():
		var frame := Node3D.new()
		add_child(frame)
		frame.global_transform = info.global_transform
		DoorModel.build(frame, info)
	add_child(_camera)
	_camera.fov = 39.0
	_camera.near = 0.1
	_camera.far = 250.0
	var defs := ClassDef.load_all()
	var skins := range(GameConst.LOOKS)
	skins.shuffle() # different people every time
	for i in defs.size():
		var m := CharacterModel.create(i, defs[i], GameConst.TEAM_RED if i % 2 == 0 else GameConst.TEAM_BLUE, skins[i % skins.size()], [7, 52, 23, 11, 40][i % 5])
		add_child(m)
		m.position = SPOT + Vector3(-0.30 + i * 0.83, 0.0, [0.1, -0.35, 0.05, -0.30, 0.05][i % 5])
		m.rotation.y = PI + [0.35, 0.16, -0.02, -0.18, -0.36][i % 5]
		_models.append(m)
		var p := CharacterModel.Pose.new()
		p.flags = Protocol.F_ALIVE | Protocol.F_GROUND
		_poses.append(p)
	take_camera()
	for k in 20:
		_process(0.05)


func take_camera() -> void:
	_camera.make_current()


func _process(dt: float) -> void:
	_time += dt
	for i in _models.size():
		_poses[i].pitch = -0.10 + sin(_time * 0.7 + i * 1.9) * 0.05
		_models[i].animate(dt, _poses[i], 0.0)
	# Everybody fits on narrow screens too.
	var view := get_viewport().get_visible_rect().size
	var wide := view.x / maxf(view.y, 1.0)
	_camera.fov = 39.0 if wide > 1.75 else rad_to_deg(atan(tan(deg_to_rad(19.5)) * 1.7778 / wide)) * 2.0
	var sway := sin(_time * 0.16) * 0.30
	_camera.look_at_from_position(SPOT + Vector3(-0.15 + sway, 1.35, 6.0), SPOT + Vector3(-0.15, 1.12, 0.0))
