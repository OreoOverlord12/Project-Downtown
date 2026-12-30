extends Node
# Pictures of things breaking, without a match: xvfb-run godot --path . --script res://extras/tests/boot.gd -- --node=res://extras/tests/break_shots.gd --out=/tmp/bs [--map=creekside] [--only=footbridge,sofa]
var map: GameMap; var world := SimWorld.new(); var effects: Effects; var props: PropViews; var cam := Camera3D.new(); var out := "/tmp/bs"
func arg(k: String, d: String) -> String:
	for q in OS.get_cmdline_user_args(): if q.begins_with("--" + k + "="): return q.get_slice("=", 1)
	return d
var water: WaterViews
# Run it with --fixed-fps 30. Pictures that nobody saves aren't drawn.
func ticks(n: int) -> void:
	for i in n: await get_tree().process_frame; props.update(1e9, 1.0 / 30); water.update(1.0 / 30)
func hit(id: int, stage: int, dir: Vector3, force: float) -> void:
	var b := StreamPeerBuffer.new(); b.put_u32(1); b.put_u8(1); b.put_u8(1); b.put_u16(id); b.put_u8(stage); b.put_u8(roundi(fposmod(atan2(dir.x, dir.z), TAU) / TAU * 255.0)); b.put_u8(roundi(force * 255)); b.seek(0); props.on_hit(b)
func snap(name_: String) -> void:
	RenderingServer.render_loop_enabled = true; await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s_%s.jpg" % [out, name_], 0.85); RenderingServer.render_loop_enabled = false
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	for q in OS.get_cmdline_user_args(): if q.begins_with("--out="): out = q.trim_prefix("--out=")
	map = (load("res://maps/%s.tscn" % arg("map", "city")) as PackedScene).instantiate(); add_child(map); map.load_look(); map.match_brightness(); await get_tree().physics_frame
	world.setup(get_viewport().find_world_3d()); map.add_doors(world); map.add_windows(world); map.add_props(world); effects = Effects.new(); add_child(effects); effects.world = world; add_child(cam); cam.make_current(); cam.fov = 70
	var t := Time.get_ticks_msec(); water = WaterViews.new(); add_child(water); water.setup(effects, map.water); props = PropViews.new(); add_child(props); props.water = water; props.setup(map, world, effects); props._wait_for_plans(); print("plans ready after ", Time.get_ticks_msec() - t, " ms")
	for want: String in arg("only", "fence,street_lamp,crate,dumpster,picket,stop_sign,traffic_light,bench,bookcase,arcade_cab,umbrella_table,mailbox").split(","):
		var near: Array = world.props.filter(func(p): return p.def.name == want and p.place.origin.y < 3.0)
		if near.is_empty(): continue
		var p: SimWorld.Prop = near[int(arg("nr", "0")) % near.size()]; var way := p.place.basis.z; var d := maxf(p.size * 1.7, 2.2)
		for turn in [0.0, PI * 0.5, PI, -PI * 0.5, 0.5, 2.5]:
			way = p.place.basis.z.rotated(Vector3.UP, turn + 0.35)
			if not world.ray_world(p.middle + way * (p.size * 0.5 + 0.3) + Vector3(0, 0.6, 0), p.middle + way * d + Vector3(0, 0.7, 0)): break
		cam.look_at_from_position(p.middle + way * d + Vector3(0, 0.7 if not p.def.bridge else 3.0, 0), p.middle - Vector3(0, 0.0 if not p.def.bridge else 1.5, 0)); await ticks(3); await snap(want + "_0")
		hit(p.id, 1, -way, 0.3); await ticks(12); await snap(want + "_1"); hit(p.id, 2, -way, 0.3); await ticks(25); await snap(want + "_2")
		t = Time.get_ticks_usec(); hit(p.id, 3, -way, 0.6); await ticks(1); print(want, " broke in ", Time.get_ticks_usec() - t, " us with drawing"); await ticks(6); await snap(want + "_3")
		if p.def.bridge: await ticks(12); await snap(want + "_3b")
		await ticks(50); await snap(want + "_4")
		if p.def.bridge: await ticks(110); await snap(want + "_5")
	get_tree().quit()
