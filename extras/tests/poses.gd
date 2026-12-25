extends SceneTree
# characters doing things: --set=a|b|c --out=/tmp/p --class=0..3
var args := {}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	go.call_deferred()
func go() -> void:
	var sz: PackedStringArray = String(args.get("size", "1280x720")).split("x"); get_root().size = Vector2i(int(sz[0]), int(sz[1])); get_root().msaa_3d = Viewport.MSAA_2X
	var map: GameMap = load("res://maps/city.tscn").instantiate(); get_root().add_child(map); map.load_look(); map.match_brightness()
	for q in map.find_children("*", "MeshInstance3D", true, false): if q.get_parent() is MapLook and not String(q.name) in ["road0", "street0", "road1"]: q.visible = false
	var defs := ClassDef.load_all(); var spot := Vector3(3.0, 0.0, -1.2); var P := Protocol; var G := P.F_GROUND | P.F_ALIVE
	# name, vel, pitch, crouch, flags, seconds before, extra
	var sets := {
		"a": [["hip", Vector3.ZERO, 0.0, 0.0, G], ["aim", Vector3.ZERO, 0.0, 0.0, G | P.F_AIM], ["walk", Vector3(0, 0, -5), 0.0, 0.0, G], ["sprint", Vector3(0, 0, -7), 0.0, 0.0, G | P.F_SPRINT], ["crouch", Vector3.ZERO, 0.0, 1.0, G], ["crouchaim", Vector3.ZERO, 0.0, 1.0, G | P.F_AIM]],
		"b": [["back", Vector3(0, 0, 5), 0.0, 0.0, G], ["left", Vector3(-5, 0, 0), 0.0, 0.0, G], ["right", Vector3(5, 0, 0), 0.0, 0.0, G], ["up", Vector3.ZERO, 0.9, 0.0, G | P.F_AIM], ["down", Vector3.ZERO, -0.9, 0.0, G], ["crouchwalk", Vector3(0, 0, -2.4), 0.0, 1.0, G]],
		"c": [["pistol", Vector3.ZERO, 0.0, 0.0, G | P.F_PISTOL], ["pistolaim", Vector3.ZERO, 0.0, 0.0, G | P.F_PISTOL | P.F_AIM], ["car", Vector3.ZERO, 0.0, 0.0, G | P.F_CAR], ["charge", Vector3(0, 0, -11), 0.0, 0.0, G | P.F_CHARGE], ["jump", Vector3(0, 0, -5), 0.0, 0.0, P.F_ALIVE], ["reload", Vector3.ZERO, 0.0, 0.0, G | P.F_RELOAD]],
	}
	var list: Array = sets[args.get("set", "a")]; var cls := int(args.get("class", "0")); var i := 0; var ms: Array[CharacterModel] = []; var ps: Array = []
	for q: Array in list:
		var c := cls if cls >= 0 else i % 4; var m := CharacterModel.create(c, defs[c], i % 2, i); get_root().add_child(m); m.position = spot + Vector3(-3.55 + i * 1.42, 0, 0); m.rotation.y = deg_to_rad(float(args.get("yaw", "150"))); var p := CharacterModel.Pose.new(); p.vel = q[1]; p.pitch = q[2]; p.crouch = q[3]; p.flags = q[4]; p.on_ground = (int(q[4]) & P.F_GROUND) != 0; ms.append(m); ps.append(p); i += 1
	var t := 0.0; var total := float(args.get("time", "0.9"))
	while t < total:
		for k in ms.size(): ms[k].animate(1.0 / 60.0, ps[k], 0.0)
		t += 1.0 / 60.0
	var us := Time.get_ticks_usec(); for r in 200: for k in ms.size(): ms[k].animate(0.0, ps[k], 0.0)
	print("animate ", (Time.get_ticks_usec() - us) / 200.0 / ms.size(), " us each")
	var cam := Camera3D.new(); get_root().add_child(cam); cam.fov = 48; cam.make_current(); cam.near = 0.02
	cam.position = spot + Vector3(0, 1.35, 5.3 if args.get("view", "") != "side" else 5.3); cam.rotation = Vector3(-0.06, 0, 0)
	for k in 2: await process_frame
	await RenderingServer.frame_post_draw; get_root().get_texture().get_image().save_png(args.get("out", "/tmp/p") + ".png")
	quit()
