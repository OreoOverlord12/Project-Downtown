extends SceneTree
# pictures of sights: --jobs=class:slot:sight:state[:shape:color];...  --out=/tmp/sg --crop=w,h
var args := {}
class Over extends Control:
	var shape := 0; var color := 0; var on := false
	func _draw() -> void: if on: SightArt.dot(self, (size * 0.5).floor(), shape, Sights.COLORS[color])
func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	go.call_deferred()
func go() -> void:
	get_root().size = Vector2i(1280, 720); get_root().msaa_3d = Viewport.MSAA_4X
	RenderingServer.viewport_set_update_mode(get_root().get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	var map: GameMap = load("res://maps/city.tscn").instantiate(); get_root().add_child(map); map.load_look(); map.match_brightness()
	for q in map.find_children("*", "MeshInstance3D", true, false): if q.get_parent() is MapLook and not String(q.name) in ["road0", "street0", "diner", "road1"]: q.visible = false
	var over := Over.new(); over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); get_root().add_child(over)
	var defs := ClassDef.load_all(); var cam := Camera3D.new(); get_root().add_child(cam); cam.near = 0.04; cam.make_current(); cam.position = Vector3(3, 1.62, -1.2); cam.rotation = Vector3(0, 0.25, 0); cam.fov = 63.0
	var n := 0; var cr := String(args.get("crop", "426,380")).split(",")
	for q in String(args.jobs).split(";"):
		var v := q.split(":"); var c := int(v[0]); var slot := int(v[1]); var d := defs[c]; var g := d.weapon(slot); var s := PlayerState.new(); s.on_ground = true; s.slot = slot; var si := int(v[2]); var vm := ViewModel.new(); cam.add_child(vm)
		vm.set_weapon(c, d, g, 1, c + 1, si); vm.update(1.0, s, g, Vector2.ZERO); vm._raise = 0.0
		over.on = v[3] == "aim" and Sights.kind(g.model, si) == Sights.Kind.DOT; over.shape = int(v[4]) if v.size() > 4 else 0; over.color = int(v[5]) if v.size() > 5 else 0; over.queue_redraw(); cam.fov = 63.0
		var zoom := tan(deg_to_rad(95.0) * 0.5) / tan(deg_to_rad(Sights.view(g, si)) * 0.5)
		if v[3] == "aim": s.aim_t = 1000; cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(95.0) * 0.5) / zoom * 9.0 / 16.0))

		if v[3] == "charge": s.charging = true; s.vel = Vector3(0, 0, -9.8); cam.fov = 71.0
		if v[3] == "slide": s.slide_t = 40; s.crouch = 10; s.vel = Vector3(0, 0, -7); cam.fov = 66.0; cam.position.y = 1.02; cam.rotation.z = 0.045
		else: cam.position.y = 1.62; cam.rotation.z = 0.0
		for i in (int(v[4]) if v[3] in ["charge", "slide"] and v.size() > 4 else 60): vm.update(0.016, s, g, Vector2.ZERO)
		for k in 2: await process_frame
		await RenderingServer.frame_post_draw; var im := get_root().get_texture().get_image(); var w := int(cr[0]); var h := int(cr[1])
		im.get_region(Rect2i(640 - w / 2, 360 - h / 2 + (0 if v[3] == "aim" else 720 / 2 - h / 2), w, h)).save_png("%s_%02d.png" % [args.get("out", "/tmp/sg"), n]); n += 1; vm.queue_free()
	quit()
