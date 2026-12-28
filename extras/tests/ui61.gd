extends Node
# Pictures of the new menus: --z=1.0 --what=home,weapons,picker
var args := {}; var main: Node; var n := 0
func frames(k: int) -> void: for i in k: await get_tree().process_frame
func shot(what: String) -> void:
	RenderingServer.render_loop_enabled = true; await frames(4); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("/tmp/u61/%02d_%s.png" % [n, what]); n += 1; print("shot ", what)
func button(root: Node, t: String) -> Button:
	for b: Button in root.find_children("*", "Button", true, false): if b.text == t and b.is_visible_in_tree(): return b
	print("no button ", t); return null
func press(root: Node, t: String) -> void:
	var b := button(root, t); if b != null: b.pressed.emit()
func _ready() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	Settings.values["window_mode"] = 0; Settings.values["shadows"] = 1; Settings.values["quality"] = 1; Settings.values["antialiasing"] = 1; Settings.values["player_name"] = "Tester"; Settings.values["ui_scale"] = float(args.get("z", "1.0")); Settings.values["news_seen"] = str(ProjectSettings.get_setting("application/config/version")); Settings.values["sights"] = {}
	DirAccess.make_dir_recursive_absolute("/tmp/u61"); main = load("res://main.tscn").instantiate(); add_child(main); await frames(6)
	var what := String(args.get("what", "home,weapons,picker")).split(",")
	if "home" in what: await shot("home")
	if "weapons" in what:
		press(main.menu, "Weapons"); await frames(3); var p: WeaponsPage = main.menu.find_children("*", "WeaponsPage", true, false)[0]; await shot("rifle")
		MySights.pick("rifle", 1); MySights.pick_shape("rifle", 1); MySights.pick_color("rifle", 1); p._fill_rows(); await shot("rifle_zoom")
		MySights.pick("rifle", 2); p._fill_rows(); await shot("rifle_iron")
		p._at = 1; p._fill(); await shot("shotgun"); p._at = 3; p._fill(); await shot("sniper"); MySights.pick("sniper", 1); p._fill_rows(); await shot("sniper_dot"); p._at = 4; p._fill(); await shot("pistol")
		press(main.menu, "Save"); await frames(2)
	if "picker" in what:
		main._practice_port = 45555 + randi() % 300; main._token = "x"; main._mode = main.Mode.PRACTICE; main.server = GameServer.new(); main.add_child(main.server); var o: GameServer.Options = main._options(); o.bot_fill = 2; main.server.start(o); main._connect_to("127.0.0.1", o.port, "x")
		while main.client.status != GameClient.Status.PLAYING or main.overlay == null: await frames(1)
		await frames(10); await shot("picker"); var pk: ClassPicker = main.overlay
		for i in ([] if "one" in what else [0, 1, 2, 3]): pk._open_info(i); await shot("info%d" % i); pk._close_top(); await frames(1)
		pk._open_weapons(); await shot("weapons_in_match"); pk._close_top()
	get_tree().quit()
