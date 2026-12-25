extends SceneTree
# effects over time: --out=/tmp/x
var args := {}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	go.call_deferred()
func snap(n: int) -> void:
	await RenderingServer.frame_post_draw; get_root().get_texture().get_image().save_png("%s_%d.png" % [args.get("out", "/tmp/x"), n])
func go() -> void:
	get_root().size = Vector2i(800, 450); get_root().msaa_3d = Viewport.MSAA_2X
	var map: GameMap = load("res://maps/city.tscn").instantiate(); get_root().add_child(map); map.load_look()
	for q in map.find_children("*", "MeshInstance3D", true, false): if q.get_parent() is MapLook and not String(q.name) in ["road0", "street0", "diner", "road1"]: q.visible = false
	var world := SimWorld.new(); world.setup(get_root().world_3d); map.add_doors(world)
	var fx := Effects.new(); get_root().add_child(fx); fx.world = world
	var cam := Camera3D.new(); get_root().add_child(cam); cam.near = 0.04; cam.make_current(); cam.fov = 50.0
	var spot := Vector3(3.0, 0.0, -1.2)
	for d in map.get_doors():
		if d.global_position.distance_to(spot) < 14.0: var f := Node3D.new(); get_root().add_child(f); f.global_transform = d.global_transform; DoorModel.build(f, d)
	var cv: GDScript = load("res://scripts/client/car_view.gd"); var car: Node3D = cv.create(0); get_root().add_child(car); car.place(spot + Vector3(-1.2, 0, 1.6), 2.5); var car2: Node3D = cv.create(1); get_root().add_child(car2); car2.place(spot + Vector3(-0.3, 0, 1.2), 0.5)
	var kit := Things.add(get_root(), "first_aid", Things.material(Color.WHITE)); kit.position = spot + Vector3(0.9, 0.12, 1.4); kit.rotation.y = 0.5
	var ring := MeshInstance3D.new(); var disc := PlaneMesh.new(); disc.size = Vector2(1.5, 1.5); ring.mesh = disc; var glow := ShaderMaterial.new(); glow.shader = load("res://shaders/ring.gdshader"); ring.material_override = glow; get_root().add_child(ring); ring.position = spot + Vector3(0.9, 0.03, 1.4)
	cam.position = spot + Vector3(0, 1.1, 4.0); cam.rotation = Vector3(-0.32, 0, 0)
	for k in 3: await process_frame
	await snap(0)
	# bullets into the wall and door
	cam.position = Vector3(3.4, 1.6, -4.0); cam.rotation = Vector3(-0.05, 0.1, 0)
	for i in 14:
		var from := Vector3(3.5, 1.5, -4.2); var to := from + Vector3(randf_range(-0.35, 0.35), randf_range(-0.25, 0.3), -1) * 12.0
		if world.ray_world(from, to): var p := world.ray_pos; var n := world.ray_normal; fx.impact(p, n, map.surface_at(world.ray_body, world.ray_part), true); fx.tracer(from + Vector3(0.3, -0.2, -0.5), p)
	fx.muzzle_flash(Vector3(2.4, 1.4, -6.2), Vector3(0, 0, -1)); fx.shell(Vector3(3.6, 1.6, -5.0), Vector3(1, 0, 0), false); fx.shell(Vector3(3.3, 1.7, -5.0), Vector3(1, 0, 0), true)
	for k in 3: await process_frame
	await snap(1)
	for k in 12: await process_frame
	await snap(2)
	cam.position = spot + Vector3(0, 1.8, 7.0); cam.rotation = Vector3(-0.12, 0, 0)
	fx.explosion(spot + Vector3(0, 0.2, 0), 4.2)
	for k in 30:
		await process_frame
		if k in [1, 6, 15, 29]: await snap(3 + [1, 6, 15, 29].find(k))
	fx.clear(); fx.door_burst(spot, 0.3, 1.1, 2.2, Vector3(0.6, 0, 0.8), Color(0.55, 0.16, 0.13)); fx.fizzle(spot + Vector3(-1.8, 0.2, 0.5)); fx.shimmer(spot + Vector3(2, 0, 0.5), 1.7); fx.body_hit(spot + Vector3(1.2, 1.2, 0.5), Vector3(0, 0, -1), 0)
	for k in 7: await process_frame
	await snap(7)
	print("done"); quit()
