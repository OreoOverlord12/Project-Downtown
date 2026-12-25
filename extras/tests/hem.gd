extends SceneTree
func _initialize() -> void: go.call_deferred()
func go() -> void:
	get_root().size = Vector2i(1400, 800); get_root().msaa_3d = Viewport.MSAA_4X
	var map: GameMap = load("res://maps/city.tscn").instantiate(); get_root().add_child(map); map.load_look()
	for q in map.find_children("*", "MeshInstance3D", true, false): if q.get_parent() is MapLook and not String(q.name) in ["road0", "street0", "road1"]: q.visible = false
	var defs := ClassDef.load_all(); var spot := Vector3(3.0, 0.0, -1.2)
	for i in 4:
		for b in 2:
			var m := CharacterModel.create(i, defs[i], i % 2, i); get_root().add_child(m); m.position = spot + Vector3(-1.5 + i * 1.0, 0, -b * 1.5); m.rotation.y = PI + (0.2 if b == 0 else PI + 0.3); var p := CharacterModel.Pose.new(); p.flags = Protocol.F_GROUND | Protocol.F_ALIVE; p.vel = Vector3(0, 0, -5) if b == 1 else Vector3.ZERO
			for k in 40: m.animate(0.02, p, 0.0)
	var cam := Camera3D.new(); get_root().add_child(cam); cam.fov = 40; cam.make_current(); cam.near = 0.02; cam.position = spot + Vector3(0, 1.0, 3.0)
	for k in 2: await process_frame
	await RenderingServer.frame_post_draw; get_root().get_texture().get_image().save_png("/tmp/hem0.png")
	cam.position = spot + Vector3(-0.5, 0.95, 1.7)
	for k in 2: await process_frame
	await RenderingServer.frame_post_draw; get_root().get_texture().get_image().save_png("/tmp/hem1.png")
	cam.position = spot + Vector3(1.0, 0.95, 1.7)
	for k in 2: await process_frame
	await RenderingServer.frame_post_draw; get_root().get_texture().get_image().save_png("/tmp/hem2.png")
	quit()
