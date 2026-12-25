extends SceneTree
# James's red dot during Hellfire: --jobs=yaw:pitch:kick;... --out=
var args := {}
class Over extends Control:
	func _draw() -> void: SightArt.dot(self, (size * 0.5).floor(), 0, Sights.COLORS[0])
func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	go.call_deferred()
func go() -> void:
	get_root().size = Vector2i(1280, 720); get_root().msaa_3d = Viewport.MSAA_4X
	var map: GameMap = load("res://maps/city.tscn").instantiate(); get_root().add_child(map); map.load_look(); map.match_brightness()
	var defs := ClassDef.load_all(); var cam := Camera3D.new(); get_root().add_child(cam); cam.near = 0.04; cam.make_current(); cam.position = Vector3(-14, 1.62, 0.5)
	cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(66.0) * 0.5) * 9.0 / 16.0))
	var people: Array[CharacterModel] = []
	for i in 4:
		var m := CharacterModel.create(i, defs[i], 0, i); get_root().add_child(m); m.position = Vector3(0 + i * 3, 0, -1.6 + i * 1.1); m.rotation.y = PI / 2; people.append(m); var p := CharacterModel.Pose.new(); p.flags = Protocol.F_ALIVE | Protocol.F_GROUND
		for k in 30: m.animate(0.03, p, 0.0)
	var heat := ColorRect.new(); heat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/infrared.gdshader"); heat.material = mat; get_root().add_child(heat)
	var over := Over.new(); over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); get_root().add_child(over)
	var vm := ViewModel.new(); cam.add_child(vm); vm.set_weapon(3, defs[3], defs[3].primary, 1, 3, 1); vm.update(1.0, PlayerState.new(), defs[3].primary, Vector2.ZERO); vm._raise = 0.0; var n := 0
	for q in String(args.jobs).split(";"):
		var v := q.split(":"); cam.rotation = Vector3(float(v[1]), float(v[0]), 0); var s := PlayerState.new(); s.on_ground = true; s.aim_t = 1000
		for i in 60: vm.update(0.016, s, defs[3].primary, Vector2.ZERO)
		if float(v[2]) > 0: vm.fire(3.0, 1.2); vm.update(float(v[2]), s, defs[3].primary, Vector2(0.3, 0.1))
		var glass := vm.glass_on_screen(); mat.set_shader_parameter("lens_at", glass[0]); mat.set_shader_parameter("lens_turn", CharacterModel.glass_turn(glass)); print(glass)
		for m in people: m.set_heat(true, glass)
		for k in 2: await process_frame
		await RenderingServer.frame_post_draw; get_root().get_texture().get_image().save_png("%s_%02d.png" % [args.get("out", "/tmp/sg"), n]); n += 1
	quit()
