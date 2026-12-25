extends SceneTree
func _initialize() -> void: go.call_deferred()
func go() -> void:
	get_root().size = Vector2i(640, 360)
	var map: GameMap = load("res://maps/city.tscn").instantiate(); get_root().add_child(map); map.load_look()
	for q in map.find_children("*", "MeshInstance3D", true, false): if q.get_parent() is MapLook and not String(q.name) in ["road0", "street0", "diner", "road1"]: q.visible = false
	var world := SimWorld.new(); world.setup(get_root().world_3d); map.add_doors(world)
	var fx: Node3D = load("res://scripts/client/effects.gd").new(); get_root().add_child(fx); fx.world = world
	var cam := Camera3D.new(); get_root().add_child(cam); cam.near = 0.04; cam.make_current(); cam.fov = 60.0
	var spot := Vector3(3.0, 0.0, -1.2)
	cam.position = spot + Vector3(0, 1.8, 6.0); cam.rotation = Vector3(-0.25, 0, 0)
	for k in 3: await physics_frame
	var i := 0
	for h in [0.012, 0.03, 0.1]:
		for kind in [5, 5]:
			fx._mark(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), spot + Vector3(-2.5 + i * 1.1, h, 1.0)), 1.0 if kind == 0 else 2.0, kind, 1.0); i += 1
	for k in 4: await process_frame
	await RenderingServer.frame_post_draw; get_root().get_texture().get_image().save_png("/tmp/scorch.png"); print("done ", fx._marks.visible_instance_count, " ", fx._marks.custom_aabb); quit()
