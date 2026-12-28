extends Node
const ProgressLab := preload("res://extras/tests/progress_lab.gd")
# Pictures of everything that came with 0.8.0. --what=home,shop,buy,picker,... --z=1.0 (menu size) --out=/tmp/u80
# Uses made-up progress in a folder for tests, see ProgressLab. Nothing of the player's own is touched.
var args := {}; var main: Node; var n := 0; var out := "/tmp/u80"
func frames(k: int) -> void: for i in k: await get_tree().process_frame
func shot(what: String) -> void:
	RenderingServer.render_loop_enabled = true; await frames(2); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [out, n, what]); n += 1; print("shot ", what); RenderingServer.render_loop_enabled = false
func button(root: Node, t: String) -> Button:
	for b: Button in root.find_children("*", "Button", true, false): if b.text == t and b.is_visible_in_tree(): return b
	print("no button ", t); return null
func press(root: Node, t: String) -> void:
	var b := button(root, t); if b != null: b.pressed.emit()
## A button that has its words in labels inside, like those on the Weapons page.
func pick(root: Node, t: String) -> void:
	for b: Button in root.find_children("*", "Button", true, false):
		for l: Label in b.find_children("*", "Label", true, false): if l.text == t and b.is_visible_in_tree(): b.pressed.emit(); return
	print("no pick ", t)
func page() -> WeaponsPage: return main.menu.find_children("*", "WeaponsPage", true, false)[0]
func wait_guard() -> void: await get_tree().create_timer(0.4).timeout
func _ready() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	out = args.get("out", out)
	Settings.values["window_mode"] = 0; Settings.values["shadows"] = 1; Settings.values["quality"] = 1; Settings.values["antialiasing"] = 1; Settings.values["player_name"] = "Tester"; Settings.values["ui_scale"] = float(args.get("z", "1.0")); Settings.values["news_seen"] = ProjectSettings.get_setting("application/config/version"); Settings.values["sights"] = {}; Settings.values["gear"] = {}; Settings.values["volume"] = 0.0
	Settings.apply(); DirAccess.make_dir_recursive_absolute(out); ProgressLab.somebody_new(); RenderingServer.render_loop_enabled = false; main = load("res://main.tscn").instantiate(); add_child(main); await frames(20)
	var what := String(args.get("what", "home,shop,buy,settings,stats")).split(","); get_viewport().disable_3d = not "back" in what
	if "home" in what:
		main.menu.show_home(); await frames(3); await shot("home_new"); ProgressLab.give(2450); Progress.data.characters = true; main.menu.show_home(); await frames(4); await get_tree().create_timer(2.0).timeout; await shot("home_2450")
		var chip := main.menu.find_children("*", "Button", true, false).filter(func(b): return b is Tokenz.Chip)[0] as Button; chip.pressed.emit(); await frames(3); await shot("what_are_tokenz"); (main.menu.find_children("*", "Dialog", true, false)[0] as Dialog).close(); await frames(2)
		Progress.notices.append("You played before this update, so every character, weapon and sight is unlocked."); main.menu.show_home(); await frames(3); await shot("home_notice"); Progress.notices.clear()
	if "shop" in what:
		ProgressLab.somebody_new(); press(main.menu, "Weapons"); await frames(3); await shot("shop_new"); pick(page(), "Heavy AR"); await frames(3); await shot("shop_locked_poor"); press(page(), "Cancel"); await frames(2)
	if "buy" in what:
		ProgressLab.somebody_new(); ProgressLab.give(1375); Progress.data.characters = true; main.menu.show_home(); await frames(2); press(main.menu, "Weapons"); await frames(3); pick(page(), "Heavy AR"); await frames(3); await shot("shop_can_buy"); press(page(), "Buy"); await frames(2); await wait_guard(); await shot("buy_question")
		var d := page().find_children("*", "Dialog", true, false)[0] as Dialog; press(d, "Buy"); await frames(3); await wait_guard(); await shot("bought"); press(d, "Equip"); await frames(3); await shot("equipped")
		pick(page(), "Iron: ring"); await frames(3); await shot("sight_locked"); press(page(), "Buy"); await frames(2); await wait_guard(); await shot("sight_question"); d = page().find_children("*", "Dialog", true, false)[0] as Dialog; press(d, "Buy"); await wait_guard(); await frames(2); await shot("sight_bought"); press(d, "Equip"); await frames(3); await shot("sight_equipped")
		press(page(), "Carl"); page()._look_at(1); await frames(3); await shot("carl_second"); press(page(), "James"); page()._look_at(0); pick(page(), "DMR"); pick(page(), "Red dot"); await frames(3); await shot("james_both_locked"); press(page(), "Cancel"); await frames(2)
	if "full" in what:
		ProgressLab.everything(); press(main.menu, "Weapons"); await frames(3); press(page(), "Bob"); page()._look_at(0); await frames(2); await shot("shop_everything"); press(page(), "Save"); await frames(2)
	if "stats" in what:
		for k in 3:
			if k == 0: ProgressLab.somebody_new()
			elif k == 1: ProgressLab.average(9)
			else: ProgressLab.everything()
			StatsPage._tab = StatsPage.MONEY; press(main.menu, "Stats"); await frames(4); var sp: StatsPage = main.menu.find_children("*", "StatsPage", true, false)[0]
			while sp._step != StatsPage.Step.READY: await frames(1)
			await frames(3); await shot("stats_%d" % k); press(sp, "Back"); await frames(2)
	if "settings" in what:
		ProgressLab.average(9); SettingsPage._tab = 4; press(main.menu, "Settings"); await frames(4); await shot("settings"); var st: SettingsPage = main.menu.find_children("*", "SettingsPage", true, false)[0]; press(st, "Reset progress"); await frames(3); await shot("reset_question"); await wait_guard(); press(st.find_children("*", "Dialog", true, false)[0], "Reset"); await frames(4); await shot("after_reset"); press(st, "Undo reset"); await frames(3); await shot("undo_question"); await wait_guard(); press(st.find_children("*", "Dialog", true, false)[0], "Undo reset"); await frames(4); await shot("after_undo"); press(st, "Cancel"); await frames(2)
	if "picker" in what or "end" in what:
		ProgressLab.somebody_new(); main._practice_port = 45555 + randi() % 300; main._token = "x"; main._mode = main.Mode.PRACTICE; main.server = GameServer.new(); main.add_child(main.server); var o: GameServer.Options = main._options(); o.bot_fill = int(args.get("bots", "6")); main.server.start(o); main._connect_to("127.0.0.1", o.port, "x")
		while main.client == null or main.client.status != GameClient.Status.PLAYING or main.overlay == null: await frames(1)
		get_viewport().disable_3d = false; await frames(10)
		if "picker" in what: await shot("picker_locked")
		if "end" in what:
			(main.overlay as ClassPicker)._go(); await frames(20); var me: GameServer.Player = main.server.players[main.client.my_id]
			for i in 40: await frames(1)
			me.kills = 7; me.assists = 3; me.damage = 1200; me.played = 372; main.server.scores[me.team] = 50; main.server.scores[1 - me.team] = 41
			for k in 200:
				await frames(1); if main.client.phase == Protocol.Phase.ENDED: break
			await get_tree().create_timer(2.2).timeout; await shot("end_first_match")
			var c_key := InputEventKey.new(); c_key.physical_keycode = KEY_C; c_key.keycode = KEY_C; c_key.pressed = true; Input.parse_input_event(c_key); await frames(8); print("C on the scoreboard opens the characters: ", main.overlay is ClassPicker, ", locked: ", (main.overlay as ClassPicker)._locks.size() if main.overlay is ClassPicker else -1); await shot("picker_open")
			main.server.phase_end_tick = main.server.tick + 1; await get_tree().create_timer(0.6).timeout
			(main.overlay as ClassPicker)._select(1); (main.overlay as ClassPicker)._go(); await get_tree().create_timer(1.0).timeout; me.kills = 21; me.assists = 6; me.damage = 2950; me.played = 372; main.server.scores[me.team] = 38; main.server.scores[1 - me.team] = 50
			await get_tree().create_timer(3.2).timeout; await shot("end_second_match")
	get_tree().quit()
