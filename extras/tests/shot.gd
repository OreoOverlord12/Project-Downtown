extends SceneTree
# Renders pictures of a map: --map=res://maps/x.tscn --out=/tmp/x --cams="x,y,z,yaw,pitch;..." --size=1280x720 --fov=60
var args := {}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	go.call_deferred()
func go() -> void:
	var sz: PackedStringArray = String(args.get("size", "1280x720")).split("x")
	get_root().size = Vector2i(int(sz[0]), int(sz[1])); get_root().msaa_3d = Viewport.MSAA_2X
	var map: GameMap = load(args.map).instantiate(); get_root().add_child(map); map.load_look(); map.match_brightness()
	var defs := ClassDef.load_all()
	if args.has("doors"):
		for d in map.get_doors():
			var f := Node3D.new(); get_root().add_child(f); f.global_transform = d.global_transform; DoorModel.build(f, d)
	if args.has("people"):
		var i := 0
		for q in String(args.people).split(";"):
			var v := q.split(","); var m := CharacterModel.create(i % 4, defs[i % 4], (i / 4) % 2); get_root().add_child(m); m.position = Vector3(float(v[0]), float(v[1]), float(v[2])); m.rotation.y = deg_to_rad(float(v[3])); m.animate(0.016, CharacterModel.Pose.new(), 0.0); i += 1
	var cam := Camera3D.new(); get_root().add_child(cam); cam.fov = float(args.get("fov", "60")); cam.make_current(); cam.far = 300
	var n := 0
	for q in String(args.cams).split(";"):
		var v := q.split(","); cam.position = Vector3(float(v[0]), float(v[1]), float(v[2])); cam.rotation = Vector3(deg_to_rad(float(v[4])), deg_to_rad(float(v[3])), 0)
		for k in 3: await process_frame
		await RenderingServer.frame_post_draw
		get_root().get_texture().get_image().save_png("%s_%d.png" % [args.get("out", "/tmp/shot"), n]); n += 1
	quit()
