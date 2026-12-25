extends SceneTree
# close look at one character: --class= --flags=hip|aim|sprint|reload:0.6|pistol|pistolaim|car|crouch  --yaw= --look=x,y,z --from=x,y,z --out
var args := {}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	go.call_deferred()
func vec(t: String) -> Vector3: var v := t.split(","); return Vector3(float(v[0]), float(v[1]), float(v[2]))
func go() -> void:
	var sz: PackedStringArray = String(args.get("size", "800x800")).split("x"); get_root().size = Vector2i(int(sz[0]), int(sz[1])); get_root().msaa_3d = Viewport.MSAA_4X
	var map: Node3D = load("res://maps/city.tscn").instantiate(); get_root().add_child(map); map.load_look(); map.match_brightness()
	for q in map.find_children("*", "MeshInstance3D", true, false): if q.get_parent() is MapLook and not String(q.name) in ["road0", "street0", "road1"]: q.visible = false
	var defs := ClassDef.load_all(); var P := Protocol; var G := P.F_GROUND | P.F_ALIVE; var spot := Vector3(3.0, 0.0, -1.2); var cam := Camera3D.new(); get_root().add_child(cam); cam.make_current(); cam.near = 0.02; cam.fov = float(args.get("fov", "40")); var n := 0
	for job in String(args.jobs).split(";"):
		var v := job.split(":"); var c := int(v[0]); var m: CharacterModel = CharacterModel.create(c, defs[c], int(v[1]) % 2, int(args.get("skin", str(n % 6))), int(args.get("number", "52"))); get_root().add_child(m); m.position = spot; var p := CharacterModel.Pose.new(); p.flags = G; var t := float(args.get("time", "0.9"))
		match v[2]:
			"aim": p.flags |= P.F_AIM
			"sprint": p.flags |= P.F_SPRINT; p.vel = Vector3(0, 0, -8)
			"walk": p.vel = Vector3(0, 0, -5)
			"pistol": p.flags |= P.F_PISTOL
			"pistolaim": p.flags |= P.F_PISTOL | P.F_AIM
			"car": p.flags |= P.F_CAR
			"charge": p.flags |= P.F_CHARGE; p.vel = Vector3(0, 0, -11)
			"crouch": p.crouch = 1.0
			"crouchaim": p.crouch = 1.0; p.flags |= P.F_AIM
			"up": p.pitch = 0.9
			"down": p.pitch = -0.9
			"reload": p.flags |= P.F_RELOAD
		var k := 0.0
		while k < t: m.animate(1.0 / 60.0, p, 0.0); k += 1.0 / 60.0
		if v[2] == "reload": m._reload_k = float(v[3]); m._set_pose(p)
		var yaw := deg_to_rad(float(v[4]) if v.size() > 4 else float(args.get("yaw", "150"))); var look := spot + vec(args.get("look", "0,1.3,-0.2")); var d := float(args.get("dist", "1.6")); cam.position = look + Vector3(sin(yaw) * d, float(args.get("up", "0.25")), cos(yaw) * d); cam.look_at(look)
		for i in 2: await process_frame
		await RenderingServer.frame_post_draw; get_root().get_texture().get_image().save_png("%s_%d.png" % [args.get("out", "/tmp/c"), n]); n += 1; m.queue_free(); await process_frame
	quit()
