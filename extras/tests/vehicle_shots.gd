extends Node
# Pictures of the parked cars, the truck and the bus getting hurt, burning, blowing up and being put back, without a
# match: xvfb-run godot --path . --fixed-fps 30 --script res://extras/tests/boot.gd -- --node=res://extras/tests/vehicle_shots.gd --out=/tmp/vs [--only=sedan]
func arg(k: String, d: String) -> String:
	for q in OS.get_cmdline_user_args(): if q.begins_with("--" + k + "="): return q.get_slice("=", 1)
	return d
var map: GameMap; var world := SimWorld.new(); var effects: Effects; var cars: VehicleViews; var cam := Camera3D.new(); var out := "/tmp/vs"; var view := 100000.0; var only := ""
func ticks(n: int) -> void:
	for i in n:
		view += 2.0; await get_tree().process_frame; cars.update(1.0 / 30, view)
		while cars._cars.any(func(c: VehicleViews.Car) -> bool: return c.job >= 0): OS.delay_msec(10); cars.update(0.0, view)
func say(i: int, state: int, since: float) -> void:
	var b := StreamPeerBuffer.new(); b.put_u8(0); b.put_u8(1); b.put_u8(i); b.put_u8(state); b.put_u32(int(since)); b.seek(0); cars.on_message(b)
func snap(name_: String) -> void:
	while cars._cars.any(func(c: VehicleViews.Car) -> bool: return c.job >= 0): OS.delay_msec(10); cars.update(0.0, view) # the shapes are worked out on a thread; game time stands still
	RenderingServer.render_loop_enabled = true; await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s_%s.jpg" % [out, name_], 0.85); RenderingServer.render_loop_enabled = false
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--out="): out = q.trim_prefix("--out=")
		if q.begins_with("--only="): only = q.trim_prefix("--only=")
	map = (load("res://maps/%s.tscn" % arg("map", "city")) as PackedScene).instantiate(); add_child(map); map.load_look(); map.match_brightness(); await get_tree().physics_frame
	world.setup(get_viewport().find_world_3d()); map.add_doors(world); map.add_windows(world); map.add_props(world)
	effects = Effects.new(); add_child(effects); effects.world = world; add_child(cam); cam.make_current(); cam.fov = 70
	cars = VehicleViews.new(); add_child(cars); cars.setup(map, effects)
	var d := map.vehicles
	var names := ["sedan", "hatch", "suv", "pickup", "truck", "bus", "mover", "school", "camper"]
	for kind in 9:
		var i := d.kinds.find(kind)
		if i < 0 or (only != "" and not names[kind] in only): continue
		var mid := d.middle(i); var far := 5.2 if kind < 4 else (8.5 if kind == 4 else 10.0)
		var eye := Vector3.ZERO
		for turn: float in [0.7, 2.4, -0.7, -2.4, 1.6, -1.6, 0.0, PI]:
			var way := d.place(i).basis.z.rotated(Vector3.UP, turn)
			eye = mid + way * far; eye.y = d.place(i).origin.y + 2.3
			if not world.ray_fixed(eye, mid + Vector3(0, 0.5, 0)) or map.vehicle_at(world.ray_body, world.ray_part) == i: break
		cam.look_at_from_position(eye, mid + Vector3(0, 0.45, 0))
		var n: String = names[kind]
		await ticks(3); await snap(n + "_0whole")
		say(i, Protocol.CarState.SMOKING, view); await ticks(75); await snap(n + "_1smoking")
		print(n, " puffs ", effects._puffs.size(), " from ", cars._cars[i].spots[0] - d.middle(i), " first at ", (effects._puffs[0].pos - d.middle(i)) if not effects._puffs.is_empty() else Vector3.ZERO)
		say(i, Protocol.CarState.BURNING, view - 4.0 * 60); await ticks(75); await snap(n + "_2burning")
		say(i, Protocol.CarState.BURNING, view - 36.0 * 60); await ticks(60); await snap(n + "_3late")
		say(i, Protocol.CarState.FLARING, view - 3.0 * 60); await ticks(45); await snap(n + "_4flaring")
		say(i, Protocol.CarState.WRECK, view); effects.vehicle_explosion(mid, CarFires.RADIUS[kind]); await ticks(3); await snap(n + "_5bang"); await ticks(10); await snap(n + "_6bang2")
		await ticks(150); await snap(n + "_7wreck")
		var there := cam.global_transform
		cam.look_at_from_position(mid + (eye - mid) * Vector3(0.6, 1.0, 0.6), mid + Vector3(0, -0.5, 0)); await snap(n + "_7close"); cam.global_transform = there
		say(i, Protocol.CarState.WRECK, view - 20.0 * 60); await ticks(90); await snap(n + "_8out")
		say(i, Protocol.CarState.WHOLE, view); effects.clear_all_marks(); await ticks(160); await snap(n + "_9back")
	get_tree().quit()
