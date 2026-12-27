extends Node
# Pictures of every camo and weapon skin, without a match:
#   ui.sh <project> res://extras/tests/cosmetic_shots.gd 1600x900 --what=camos,guns --out=/tmp/cos
# --what=camos: every character in every camo, as the own team sees it and as the other team does.
# --what=backs: the same from behind. --what=guns: every weapon that takes skins, with each of them.

var args := {}
var out := "/tmp/cos"
var _world: Node3D
var _cam: Camera3D


func frames(k: int) -> void:
	for i in k:
		await get_tree().process_frame


func shot(what: String) -> void:
	await frames(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, what])
	print("saved ", what)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	out = args.get("out", out)
	DirAccess.make_dir_recursive_absolute(out)
	Settings.values.quality = 2
	_world = Node3D.new()
	add_child(_world)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_world.add_child(_cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 150, 0)
	sun.light_energy = 1.3
	_world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, -120, 0)
	fill.light_energy = 0.35
	_world.add_child(fill)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.60, 0.66)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.80, 0.90)
	env.environment.ambient_light_energy = 0.55
	_world.add_child(env)
	var what := String(args.get("what", "camos,guns")).split(",")
	if "camos" in what:
		await _camos(false, "camos")
	if "backs" in what:
		await _camos(true, "backs")
	if "guns" in what:
		await _guns()
	print("done")
	get_tree().quit()


## Five rows of characters: the usual clothes and the four camos, on the left as the own team, on the right
## as the other one.
func _camos(behind: bool, name: String) -> void:
	var defs := ClassDef.load_all()
	var row := Node3D.new()
	_world.add_child(row)
	var which := String(args.get("who", "0,1,2,3,4")).split(",")
	for r in which.size():
		var c := int(which[r])
		for side in 2:
			var team := GameConst.my_side if side == 0 else GameConst.other_team(GameConst.my_side)
			for k in 5:
				var worn := Cosmetics.plain()
				worn[c] = k
				var m := CharacterModel.create(c, defs[c], team, c, 7 + c * 11, PackedByteArray(), worn)
				row.add_child(m)
				m.position = Vector3(-(k + side * 5.35 - 4.85) * 0.95, -r * 2.15, 0.0)
				m.rotation.y = PI if behind else 0.0
				var pose := CharacterModel.Pose.new()
				pose.flags = Protocol.F_ALIVE | Protocol.F_GROUND
				for i in 12:
					m.animate(0.05, pose, 0.0)
				m.rotation.y += -0.25
	var tall := which.size() * 2.15 + 0.1
	var wide := 10.6 * 0.95
	var view := get_viewport().get_visible_rect().size
	_cam.size = maxf(tall, wide * view.y / view.x)
	_cam.position = Vector3(0.0, -(which.size() - 1) * 1.075 + 0.98, -12.0)
	_cam.rotation = Vector3(0.0, PI, 0.0)
	await shot(name)
	row.queue_free()
	await frames(2)


## Each weapon in a column: standard at the top, then the four skins. The camera looks along -x, so the
## barrels lie across the screen.
func _guns() -> void:
	var guns := String(args.get("guns", ",".join(PackedStringArray(Cosmetics.GUNS)))).split(",")
	var per := int(args.get("per", "5"))
	var page := 0
	for start in range(0, guns.size(), per):
		var row := Node3D.new()
		_world.add_child(row)
		for i in mini(per, guns.size() - start):
			var model: String = guns[start + i]
			for k in 5:
				var thing: Node3D
				if model == "knuckles":
					thing = Node3D.new()
					Things.add(thing, "knuckles_jim_r", Things.material(GameConst.cloth_color(GameConst.my_side), false, k))
				else:
					thing = WeaponModel.create(model, GameConst.my_side, false, 0, "jim", k)
				row.add_child(thing)
				var whole := AABB()
				for n: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
					if n.visible:
						whole = whole.merge(n.mesh.get_aabb()) if whole.size != Vector3.ZERO else n.mesh.get_aabb()
				var turn := Basis(Vector3.UP, -0.30) * Basis(Vector3.BACK, 0.05)
				var fit := minf(1.1 / maxf(whole.size.z, 0.01), 0.46 / maxf(whole.size.y, 0.01))
				if model == "knuckles":
					turn = Basis(Vector3.UP, -0.30) * Basis(Vector3.BACK, PI * 0.5)
					fit = 0.42 / maxf(maxf(whole.size.x, whole.size.y), 0.01)
				thing.transform = Transform3D(turn.scaled(Vector3.ONE * fit), Vector3(0.0, -k * 0.52, -i * 1.22) - turn * (whole.get_center() * fit))
			var l := Label3D.new()
			l.text = model
			l.font_size = 40
			l.pixel_size = 0.0025
			l.position = Vector3(0.0, 0.36, -i * 1.22)
			l.rotation.y = PI * 0.5
			row.add_child(l)
		var view := get_viewport().get_visible_rect().size
		_cam.size = maxf(5 * 0.52 + 0.35, per * 1.22 * view.y / view.x)
		_cam.position = Vector3(10.0, -0.92, -(per - 1) * 0.61)
		_cam.rotation = Vector3(0.0, PI * 0.5, 0.0)
		await shot("guns%d" % page)
		page += 1
		row.queue_free()
		await frames(2)
