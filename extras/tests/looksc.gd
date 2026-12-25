extends SceneTree
func _initialize() -> void: go.call_deferred()
func go() -> void:
	get_root().size = Vector2i(1600, 900); get_root().msaa_3d = Viewport.MSAA_4X
	var map: GameMap = load("res://maps/city.tscn").instantiate(); get_root().add_child(map); map.load_look()
	var cv: GDScript = load("res://scripts/client/character_model.gd"); var defs := ClassDef.load_all(); var ms := []; var spot := Vector3(3, 0, -1.2)
	for i in 4:
		for o in 2:
			var m: Node3D = cv.create(i, defs[i], i % 2, [2, 5, 0, 3][i] + o * 6); get_root().add_child(m); m.position = spot + Vector3(-3.4 + (i * 2 + o) * 0.97, 0, 0); m.rotation.y = PI + (0.25 if i != 1 else [0.6, 2.6][o]); ms.append(m)
	var pose: RefCounted = cv.get_script_constant_map()["Pose"].new(); pose.flags = Protocol.F_ALIVE | Protocol.F_GROUND
	var cam := Camera3D.new(); get_root().add_child(cam); cam.fov = 34; cam.make_current(); cam.look_at_from_position(spot + Vector3(0, 1.3, 7.2), spot + Vector3(0, 1.0, 0))
	for k in 12: for m in ms: m.animate(0.05, pose, 0.0)
	for k in 3: await process_frame
	await RenderingServer.frame_post_draw; get_root().get_texture().get_image().save_png("/tmp/looksc0.png")
	cam.fov = 13
	for h in 2:
		cam.look_at_from_position(spot + Vector3(-1.7 + h * 3.9, 1.65, 7.2), spot + Vector3(-1.9 + h * 3.9, 1.6, 0)); await process_frame; await RenderingServer.frame_post_draw; get_root().get_texture().get_image().save_png("/tmp/looksc%d.png" % (h + 1))
	quit()
