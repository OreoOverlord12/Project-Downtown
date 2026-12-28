extends Node
# Pictures of the menus for 0.7.0: --z=1.0 --what=home,weapons,wheel,picker,info
var args := {}; var main: Node; var n := 0
func frames(k: int) -> void: for i in k: await get_tree().process_frame
func shot(what: String) -> void:
	RenderingServer.render_loop_enabled = true; await frames(2); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("/tmp/u70/%02d_%s.png" % [n, what]); n += 1; print("shot ", what); RenderingServer.render_loop_enabled = false
func button(root: Node, t: String) -> Button:
	for b: Button in root.find_children("*", "Button", true, false): if b.text == t and b.is_visible_in_tree(): return b
	print("no button ", t); return null
func press(root: Node, t: String) -> void:
	var b := button(root, t); if b != null: b.pressed.emit()
func _ready() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	Settings.values["window_mode"] = 0; Settings.values["shadows"] = 1; Settings.values["quality"] = 1; Settings.values["antialiasing"] = 1; Settings.values["player_name"] = "Tester"; Settings.values["ui_scale"] = float(args.get("z", "1.0")); Settings.values["news_seen"] = ProjectSettings.get_setting("application/config/version"); Settings.values["sights"] = {}; Settings.values["gear"] = {}
	Settings.apply() if Settings.has_method("apply") else null
	DirAccess.make_dir_recursive_absolute("/tmp/u70"); RenderingServer.render_loop_enabled = false; main = load("res://main.tscn").instantiate(); add_child(main); await frames(20)
	var what := String(args.get("what", "home,weapons,wheel,picker,info")).split(",")
	RenderingServer.render_loop_enabled = false
	if "home" in what: await shot("home")
	get_viewport().disable_3d = not "back" in what
	if "weapons" in what or "wheel" in what:
		press(main.menu, "Weapons"); await frames(3); var p: WeaponsPage = main.menu.find_children("*", "WeaponsPage", true, false)[0]
		if "weapons" in what:
			for both in ([0, 1, 2, 12, 13, 14] if not "all" in what else range(15)):
				var q: int = both / 3; var i: int = both % 3
				p._show_person(q); p._at = i; p._fill(); await frames(2); await shot("person%d_place%d" % [q, i])
				if q == 4 and i == 1 or "all" in what:
					for k in range(1, p._places[i].things.size()):
						p._places[i].now = k; p._places[i].pick.call(k); p._fill(); await frames(2); await shot("person%d_place%d_%d" % [q, i, k])
		if "wheel" in what:
			p._show_person(0); p._at = 0; p._places[0].now = 0; MyGear.pick_main(main.menu.defs[0] if "defs" in main.menu else ClassDef.load_all()[0], 0); MySights.pick("rifle", 1); MySights.pick_color("rifle", Sights.Kind.DOT, 5); MySights.pick_own("rifle", Sights.Kind.DOT, Color.from_hsv(0.83, 0.8, 1.0)); p._fill(); await frames(2); await shot("wheel_dot")
			p._show_person(3); p._at = 0
			for k in 3:
				MySights.pick_shape("sniper", Sights.Kind.SCOPE, k); MySights.pick_color("sniper", Sights.Kind.SCOPE, [0, 1, 5][k]); p._fill(); await frames(2); await shot("scope%d" % k)
		press(main.menu, "Save"); await frames(2)
	if "stats" in what:
		press(main.menu, "Stats"); await frames(3); var sp: StatsPage = main.menu.find_children("*", "StatsPage", true, false)[0]
		while sp._step != StatsPage.Step.READY: await frames(1)
		StatsPage._who = LogStats.Who.BOTS; sp._draw_filters(); sp._redraw()
		for t: String in StatsPage.TABS:
			press(sp, t); await frames(2)
			while sp._heat != null and sp._heat_at < sp._chosen.size(): await frames(1)
			await frames(4); await shot("stats_" + t.replace(" ", ""))
			if sp._scroll != null and sp._scroll.get_v_scroll_bar().max_value > sp._scroll.size.y + 10: sp._scroll.scroll_vertical = 5000; await frames(2); await shot("stats_" + t.replace(" ", "") + "_down")
		StatsPage._who = LogStats.Who.PEOPLE; press(sp, "Back"); await frames(2)
	if "news" in what:
		press(main.menu, "What's new"); await frames(4); await shot("news"); press(main.menu, "Back"); await frames(2)
	if "picker" in what or "info" in what:
		main._practice_port = 45555 + randi() % 300; main._token = "x"; main._mode = main.Mode.PRACTICE; main.server = GameServer.new(); main.add_child(main.server); var o: GameServer.Options = main._options(); o.bot_fill = 2; main.server.start(o); main._connect_to("127.0.0.1", o.port, "x")
		while main.client == null or main.client.status != GameClient.Status.PLAYING or main.overlay == null: await frames(1)
		await frames(10); await shot("picker"); var pk: ClassPicker = main.overlay
		if "info" in what:
			for i in 5: pk._open_info(i); await frames(2); await shot("info%d" % i); pk._close_top(); await frames(1)
			pk._open_weapons(); await frames(2); await shot("weapons_in_match"); pk._close_top()
	get_tree().quit()
