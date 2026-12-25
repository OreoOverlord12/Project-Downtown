extends SceneTree
# rest pose people and floating things: --what=people|guns|doors|car --out=/tmp/g
var args := {}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	go.call_deferred()
func thing(n: String, team: Color, at: Transform3D, p: Node) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = load("res://models/%s.res" % n); var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/things.gdshader"); mat.set_shader_parameter("surfaces", load("res://textures/surfaces.res")); mat.set_shader_parameter("team_color", team); m.material_override = mat; m.transform = at; p.add_child(m); return m
func go() -> void:
	var sz: PackedStringArray = String(args.get("size", "1280x720")).split("x"); get_root().size = Vector2i(int(sz[0]), int(sz[1])); get_root().msaa_3d = Viewport.MSAA_2X
	var map: GameMap = load("res://maps/city.tscn").instantiate(); get_root().add_child(map); map.load_look()
	for q in map.find_children("*", "MeshInstance3D", true, false): if q.get_parent() is MapLook and not String(q.name) in ["road0", "street0", "diner", "diner_in", "road1"]: q.visible = false
	var spot := Vector3(3.0, 0.02, -1.2); var cam := Camera3D.new(); get_root().add_child(cam); cam.make_current(); cam.near = 0.02
	var red := Color(0.74, 0.20, 0.16); var blue := Color(0.16, 0.38, 0.72); var shots := []
	if args.what == "people":
		var i := 0
		for n: String in ["jim", "bob", "tucker", "james"]:
			for back in 2:
				var d: PersonData = load("res://models/%s.res" % n); var k := d.skeleton(); get_root().add_child(k); var m := MeshInstance3D.new(); m.mesh = d.body; m.skin = d.skin(); k.add_child(m); m.skeleton = NodePath("..")
				var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/person.gdshader"); mat.set_shader_parameter("sheet", d.sheet); mat.set_shader_parameter("team_color", red if i % 2 == 0 else blue); mat.set_shader_parameter("skin", [Color(0.80, 0.62, 0.50), Color(0.72, 0.52, 0.40), Color(0.55, 0.38, 0.28), Color(0.86, 0.68, 0.56)][i]); m.material_override = mat
				k.position = spot + Vector3(i * 1.25 - 1.9, 0, back * -2.2); k.rotation.y = (PI if back == 0 else 0.0) + (0.35 if back == 0 else 0.25)
			i += 1
		shots = [[spot + Vector3(0, 1.25, 4.6), Vector3(0, 0, 0), 42.0], [spot + Vector3(-1.9, 1.62, 1.35), Vector3.ZERO, 30.0], [spot + Vector3(-0.65, 1.68, 1.35), Vector3.ZERO, 30.0], [spot + Vector3(0.6, 1.55, 1.35), Vector3.ZERO, 30.0], [spot + Vector3(1.85, 1.62, 1.35), Vector3.ZERO, 30.0], [spot + Vector3(0, 1.3, -6.6), Vector3(0, PI, 0), 42.0]]
	if args.what == "guns":
		var y := 1.9
		for q: Array in [["rifle", "rifle_mag"], ["shotgun", "shotgun_pump"], ["smg", "smg_mag"], ["sniper", "sniper_mag", "sniper_bolt"], ["pistol", "pistol_slide", "pistol_mag"], ["controller"]]:
			for n: String in q: thing(n, red, Transform3D(Basis(Vector3.UP, -PI / 2), spot + Vector3(-0.12 if q[0] != "sniper" else 0.05, y, 0)), get_root()); thing(n, blue, Transform3D(Basis(Vector3.UP, 0.9) * Basis(Vector3.RIGHT, 0.12), spot + Vector3(1.0, y, 0)), get_root())
			y -= 0.27
		shots = [[spot + Vector3(0.45, 1.22, 1.95), Vector3.ZERO, 46.0], [spot + Vector3(-0.1, 1.75, 0.85), Vector3.ZERO, 46.0], [spot + Vector3(-0.1, 1.15, 0.85), Vector3.ZERO, 46.0], [spot + Vector3(1.0, 1.75, 0.75), Vector3.ZERO, 46.0]]
	if args.what == "other":
		thing("rc_car", red, Transform3D(Basis(Vector3.UP, 2.4), spot + Vector3(-1.2, 0, 0)), get_root()); for w: Vector3 in [Vector3(-0.145, 0.09, -0.125), Vector3(0.145, 0.09, -0.125), Vector3(-0.145, 0.09, 0.125), Vector3(0.145, 0.09, 0.125)]: thing("rc_wheel", red, Transform3D(Basis(Vector3.UP, 2.4), spot + Vector3(-1.2, 0, 0)) * Transform3D(Basis(Vector3.UP, PI if w.x > 0 else 0.0), w), get_root())
		thing("first_aid", red, Transform3D(Basis(Vector3.UP, 0.4), spot + Vector3(-0.3, 0, 0)), get_root()); var i := 0
		for n: String in ["door_wood", "door_front", "door_glass", "door_swing", "door_metal"]: thing(n, [Color(0.95, 0.92, 0.86), Color(0.55, 0.16, 0.13), Color(0.35, 0.36, 0.38), Color(0.75, 0.77, 0.79), Color(0.33, 0.42, 0.44)][i], Transform3D(Basis(), spot + Vector3(-3.0 + i * 1.2, 0, -1.6)), get_root()); i += 1
		shots = [[spot + Vector3(0, 1.3, 3.2), Vector3(-0.12, 0, 0), 55.0], [spot + Vector3(-0.8, 0.7, 1.1), Vector3(-0.42, 0, 0), 50.0]]
	var n := 0
	for s: Array in shots:
		cam.position = s[0]; cam.rotation = s[1]; cam.fov = s[2]; for k in 2: await process_frame
		await RenderingServer.frame_post_draw; get_root().get_texture().get_image().save_png("%s_%d.png" % [args.get("out", "/tmp/g"), n]); n += 1
	quit()
