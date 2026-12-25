extends SceneTree
# Side view of every gun against white, to see gaps: --out=
func _initialize() -> void: go.call_deferred()
func go() -> void:
	var out := "/tmp/guns.png"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--out="): out = a.trim_prefix("--out=")
	get_root().size = Vector2i(1400, 1500)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(1, 0.5, 1); get_root().add_child(env)
	MapLook.plain_air(); var y := 0.0
	for g: String in ["rifle", "smg", "shotgun", "sniper", "pistol"]:
		var w := WeaponModel.create(g, 0, false); get_root().add_child(w); w.position = Vector3(0, y, 0); y -= 0.36
		var w2 := WeaponModel.create(g, 0, false); get_root().add_child(w2); w2.position = Vector3(0, y + 0.36, 1.1); w2.rotation = Vector3(0.0, 0.6, 0)
	var c := Camera3D.new(); c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.size = 1.85; get_root().add_child(c); c.position = Vector3(3, -0.72, 0.35); c.rotation.y = PI / 2; c.make_current()
	for k in 5: await process_frame
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png(out); quit()
