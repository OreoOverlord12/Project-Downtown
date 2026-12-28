extends Node
# Breaks everything, puts it back, and compares the pictures: --out=/tmp/bb  Run it like break_shots.gd, also with --rendering-method gl_compatibility and with --swap.
func arg(k: String, d: String) -> String:
	for q in OS.get_cmdline_user_args(): if q.begins_with("--" + k + "="): return q.get_slice("=", 1)
	return d
var map: GameMap; var world := SimWorld.new(); var effects: Effects; var props: PropViews; var cam := Camera3D.new(); var out := "/tmp/bb"
func ticks(n: int) -> void: for i in n: await get_tree().process_frame; props.update(1e9, 1.0 / 30)
func snap(name_: String) -> Image: RenderingServer.render_loop_enabled = true; await get_tree().process_frame; await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); im.save_jpg("%s_%s.jpg" % [out, name_], 0.85); RenderingServer.render_loop_enabled = false; return im
func all(stage: int) -> void:
	var b := StreamPeerBuffer.new(); b.put_u16(world.props.size() if stage > 0 else 0)
	if stage > 0: for p in world.props: b.put_u16(p.id); b.put_u8(stage)
	b.seek(0); var t := Time.get_ticks_usec(); props.on_all(b); print("all to stage ", stage, ": ", Time.get_ticks_usec() - t, " us")
func _ready() -> void:
	RenderingServer.render_loop_enabled = false; for q in OS.get_cmdline_user_args(): if q.begins_with("--out="): out = q.trim_prefix("--out=")
	map = (load("res://maps/%s.tscn" % arg("map", "city")) as PackedScene).instantiate(); add_child(map); map.load_look(); map.match_brightness(); await get_tree().physics_frame
	world.setup(get_viewport().find_world_3d()); map.add_doors(world); map.add_windows(world); map.add_props(world); effects = Effects.new(); add_child(effects); effects.world = world; add_child(cam); cam.make_current(); cam.fov = 75
	if "--swap" in OS.get_cmdline_user_args(): for n in map.get_children(): if n is MapLook: n.swap_houses(true)
	props = PropViews.new(); add_child(props); props.setup(map, world, effects); props._wait_for_plans(); print(RenderingServer.get_current_rendering_method())
	var cams := [[Vector3(-15.5, 4.2, 3.4), Vector3(2, 0.6, -6.0)], [Vector3(-52, 3.5, 14), Vector3(-44, 0.5, -4)], [Vector3(6, 3, -15), Vector3(16, 0, -25)], [Vector3(0, 1.8, -13), Vector3(-6, 0.8, -8)]]; var before := []
	if arg("cams", "") != "": var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(arg("cams", ""))); cams.clear(); for k: String in c: cams.append([Vector3(c[k][0], c[k][1], c[k][2]), Vector3(c[k][3], c[k][4], c[k][5])])
	for i in cams.size(): cam.look_at_from_position(cams[i][0], cams[i][1]); await ticks(2); before.append(await snap("%d_a" % i))
	all(2)
	for i in cams.size(): cam.look_at_from_position(cams[i][0], cams[i][1]); await ticks(2); await snap("%d_b" % i)
	all(3)
	for i in cams.size(): cam.look_at_from_position(cams[i][0], cams[i][1]); await ticks(2); await snap("%d_c" % i)
	all(0)
	for i in cams.size():
		cam.look_at_from_position(cams[i][0], cams[i][1]); await ticks(2); var im: Image = await snap("%d_d" % i); var m: Dictionary = (before[i] as Image).compute_image_metrics(im, false); print("camera ", i, " back to the same picture: mean difference ", snappedf(m.mean, 0.01), " psnr ", snappedf(m.peak_snr, 0.1))
	print("draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)); get_tree().quit()
