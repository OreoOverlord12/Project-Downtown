extends SceneTree
# first person pictures: --class=0 --slot=0 --states=hip,aim,run,reload:0.3 --out=/tmp/v
var args := {}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	go.call_deferred()
func go() -> void:
	var sz: PackedStringArray = String(args.get("size", "960x540")).split("x"); get_root().size = Vector2i(int(sz[0]), int(sz[1])); get_root().msaa_3d = Viewport.MSAA_4X
	var map: GameMap = load("res://maps/city.tscn").instantiate(); get_root().add_child(map); map.load_look()
	for q in map.find_children("*", "MeshInstance3D", true, false): if q.get_parent() is MapLook and not String(q.name) in ["road0", "street0", "diner", "road1"]: q.visible = false
	var defs := ClassDef.load_all(); var cam := Camera3D.new(); get_root().add_child(cam); cam.near = 0.04; cam.make_current(); cam.position = Vector3(3, 1.62, -1.2); cam.rotation = Vector3(0, 0.25, 0); cam.fov = 63.0
	var vm := ViewModel.new(); cam.add_child(vm); var n := 0
	for q in String(args.get("jobs", "0:0:hip,0:0:aim")).split(","):
		var v := q.split(":"); var c := int(v[0]); var slot := int(v[1]); var d := defs[c]; var g := d.weapon(slot); var s := PlayerState.new(); s.on_ground = true; s.slot = slot
		vm.set_weapon(c, d, g, n % 2, c + 1); vm.update(1.0, s, g, Vector2.ZERO); vm._raise = 0.0
		match v[2]:
			"aim": s.aim_t = 1000; cam.fov = 45.0
			"run": s.sprinting = true; s.vel = Vector3(0, 0, -7); cam.fov = 63.0
			"reload": s.reload_t = 10; vm.reload(1.0); cam.fov = 63.0; for i in int(float(v[3]) * 50.0): vm.update(0.02, s, g, Vector2.ZERO)
			"fire": vm.fire(g.kick_up, g.fire_interval); cam.fov = 63.0
			"shell":
				cam.fov = 63.0; s.reload_t = maxi(1, int(g.reload_ticks() * (1.0 - float(v[3])))); vm._loading = 1.0
			"pump":
				cam.fov = 63.0; vm.pump(1.0); vm.weapon.animate(float(v[3]))
			"bolt":
				cam.fov = 63.0; vm.weapon.work_it(1.0); vm.weapon.animate(float(v[3]))
			_: cam.fov = 63.0
		if v[2] in ["shell", "pump", "bolt"]: vm.update(0.0001, s, g, Vector2.ZERO)
		elif v[2] != "reload" and v[2] != "fire": for i in 60: vm.update(0.016, s, g, Vector2.ZERO)
		elif v[2] == "fire": vm.update(float(v[3]), s, g, Vector2.ZERO)
		else: vm.update(0.0001, s, g, Vector2.ZERO)
		for k in 2: await process_frame
		await RenderingServer.frame_post_draw; get_root().get_texture().get_image().save_png("%s_%d.png" % [args.get("out", "/tmp/v"), n]); n += 1
	quit()
