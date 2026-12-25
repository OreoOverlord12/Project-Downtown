extends SceneTree
# four knocked out people, pictures over time: --out=/tmp/f
var args := {}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	go.call_deferred()
func go() -> void:
	var sz: PackedStringArray = String(args.get("size", "960x540")).split("x"); get_root().size = Vector2i(int(sz[0]), int(sz[1])); get_root().msaa_3d = Viewport.MSAA_2X
	var map: GameMap = load("res://maps/city.tscn").instantiate(); get_root().add_child(map); map.load_look()
	for q in map.find_children("*", "MeshInstance3D", true, false): if q.get_parent() is MapLook and not String(q.name) in ["road0", "street0", "road1"]: q.visible = false
	var defs := ClassDef.load_all(); var spot := Vector3(3.0, 0.02, -1.2); var G := Protocol.F_GROUND | Protocol.F_ALIVE
	var cam := Camera3D.new(); get_root().add_child(cam); cam.fov = 48; cam.make_current(); cam.position = spot + Vector3(0, 1.7, 5.3); cam.rotation = Vector3(-0.2, 0, 0)
	var bodies := []
	for i in 4:
		var m := CharacterModel.create(i, defs[i], i % 2, i); get_root().add_child(m); m.position = spot + Vector3(-2.7 + i * 1.8, 0, 0); m.rotation.y = deg_to_rad(150)
		var p := CharacterModel.Pose.new(); p.vel = [Vector3.ZERO, Vector3(0, 0, -4), Vector3(4, 0, 0), Vector3.ZERO][i]; p.flags = G; p.crouch = 1.0 if i == 3 else 0.0
		for k in 50: m.animate(1.0 / 60.0, p, 0.0)
		var b := m.leave_body(); get_root().add_child(b); b.global_transform = m.global_transform; b.fall(m.basis * p.vel, [Vector3(1.5, 0.5, -4), Vector3(0, 0.3, -2), Vector3(5, 2.5, 0), Vector3(0, 0, 3)][i]); m.queue_free(); bodies.append(b)
	var n := 0
	for f in 260:
		await process_frame
		if f in [1, 10, 22, 40, 80, 250]:
			await RenderingServer.frame_post_draw; get_root().get_texture().get_image().save_png("%s_%d.png" % [args.get("out", "/tmp/f"), n]); n += 1
	quit()
