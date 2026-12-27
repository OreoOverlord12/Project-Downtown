extends SceneTree
# Every gun from every side, the way the game draws it: --guns=rifle,smg --out=/tmp/guns --sights=1 (one sheet per sight too)
# --size=640x400. One picture per gun: 10 views next to each other. Used to look for parts that float or don't line up.
const VIEWS: Array[Array] = [["right", 90.0, 0.0], ["left", -90.0, 0.0], ["top", 90.0, 89.0], ["bottom", 90.0, -89.0], ["front", 180.0, 0.0], ["back", 0.0, 0.0],
	["front right", 140.0, 22.0], ["front left", -140.0, 22.0], ["back right", 42.0, 28.0], ["back left", -42.0, 28.0], ["below right", 125.0, -30.0], ["below left", -55.0, -30.0]]
const COLUMNS := 3
var args := {}
func _initialize() -> void: go.call_deferred()
func bounds(n: Node3D) -> AABB:
	var out := AABB(); var first := true
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if not m.is_visible_in_tree(): continue
		var b := (n.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
		out = b if first else out.merge(b); first = false
	return out
func go() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	var out: String = args.get("out", "/tmp/guns"); DirAccess.make_dir_recursive_absolute(out)
	var wh: PackedStringArray = String(args.get("size", "640x400")).split("x"); var size := Vector2i(int(wh[0]), int(wh[1])); get_root().size = size
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.93, 0.55, 0.93); env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR; get_root().add_child(env)
	MapLook.plain_air(); var sun := DirectionalLight3D.new(); get_root().add_child(sun); sun.light_energy = 1.6
	var c := Camera3D.new(); get_root().add_child(c); c.make_current(); c.near = 0.01
	var names: PackedStringArray = String(args.get("guns", ",".join(PackedStringArray(WeaponModel.KINDS.keys())))).split(",")
	var views := VIEWS # --views=0,2,6 for only some of them
	if args.has("views"):
		views = []
		for q in String(args.views).split(","): views.append(VIEWS[int(q)])
	for g in names:
		var n := maxi(Sights.list(g).size(), 1) if args.get("sights", "0") != "0" else 1
		for k in n:
			var w: Node3D # not a gun, like a grenade: only its model
			if WeaponModel.KINDS.has(g): w = WeaponModel.create(g, 0, false, k); w.sync(99)
			else: w = Node3D.new(); Things.add(w, g, Things.material(GameConst.cloth_color(0)))
			get_root().add_child(w)
			var turn := float(args.get("open", "0")); if turn > 0.0 and w is WeaponModel and w.tilt != null: w.tilt.basis = Basis(WeaponModel.FOLDS[g][1], float(WeaponModel.FOLDS[g][2]) * turn)
			await process_frame
			var b := bounds(w); var mid := b.get_center(); var sheet := Image.create(size.x * COLUMNS, size.y * ceili(float(views.size()) / COLUMNS), false, Image.FORMAT_RGB8)
			if args.has("at"): var q: PackedStringArray = String(args.at).split(","); mid = Vector3(float(q[0]), float(q[1]), float(q[2]))
			for i in views.size():
				var v: Array = views[i]; var flat := VIEWS.find(v) < 6; var turned := Basis(Vector3.UP, deg_to_rad(v[1])) * Basis(Vector3.RIGHT, deg_to_rad(-v[2]))
				var wide := 0.0; var tall := 0.0
				for e in 8: var p := turned.transposed() * (b.get_endpoint(e) - b.get_center()); wide = maxf(wide, absf(p.x) * 2.0); tall = maxf(tall, absf(p.y) * 2.0)
				var need := maxf(tall, wide * size.y / size.x) * 1.12; if args.has("close"): need = float(args.close)
				if flat or args.has("close"): c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.size = need; c.global_transform = Transform3D(turned, mid + turned.z * 3.0)
				else: c.projection = Camera3D.PROJECTION_PERSPECTIVE; c.fov = 30.0; c.global_transform = Transform3D(turned, mid + turned.z * (need * 0.5 / tan(deg_to_rad(15.0)) + 0.05))
				sun.basis = turned * Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -0.7)
				await process_frame; await process_frame; await RenderingServer.frame_post_draw
				var img := get_root().get_texture().get_image(); img.convert(Image.FORMAT_RGB8); sheet.blit_rect(img, Rect2i(Vector2i.ZERO, size), Vector2i(i % COLUMNS * size.x, i / COLUMNS * size.y))
			sheet.save_png("%s/%s%s.png" % [out, g, "_%d" % k if n > 1 else ""]); print(g, " ", k, " ", b); w.queue_free(); await process_frame
	quit()
