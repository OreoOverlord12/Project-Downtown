extends "res://extras/tests/t_pad.gd"
# The same for the menus of a match: class screen, info, weapons, menu, mute players, settings. --pics=folder
func go() -> void:
	quick()
	main = load("res://main.tscn").instantiate(); add_child(main); await frames(8); nav = PadNav.live
	Settings.values["player_name"] = "Tester"; Settings.values["news_seen"] = About.version(); Settings.values["fps_limit"] = 0; Settings.values["sync"] = 0; Settings.values["quality"] = 0; Settings.values["shadows"] = 0; Settings.values["host_bot_fill"] = 2; Settings.values["host_who"] = 0; Settings.values["host_off"] = "creekside"; Settings.values["host_minutes"] = 0; Settings.apply(); main.menu.show_home(); await frames(3)
	await tap(JOY_BUTTON_DPAD_DOWN); for i in 2: await tap(JOY_BUTTON_DPAD_DOWN)
	ok("on the way: %s" % called(on()), on() is Button and (on() as Button).text == "Custom Match"); await tap(JOY_BUTTON_A, 8); await tap(JOY_BUTTON_RIGHT_SHOULDER, 8); btn("Start").grab_focus(); await frames(2); ok("the page: %s" % called(on()), on() is Button and (on() as Button).text == "Start"); await tap(JOY_BUTTON_START)
	for i in 400:
		if main.client != null and main.client.status == GameClient.Status.PLAYING and main.overlay != null: break
		await get_tree().create_timer(0.1).timeout
	ok("the class screen is there", main.overlay is ClassPicker); await look_at("picker")
	(main.overlay as ClassPicker)._cards[0].grab_focus(); await frames(2); await tap(JOY_BUTTON_Y, 8); await look_at("info"); await tap(JOY_BUTTON_B, 6); ok("back on the card: %s" % called(on()), on() == (main.overlay as ClassPicker)._cards[(main.overlay as ClassPicker)._current])
	btn("Weapons").grab_focus(); await frames(2); await tap(JOY_BUTTON_A, 8); await look_at("picker_weapons"); await tap(JOY_BUTTON_B, 6); ok("back from the weapons: %s" % called(on()), on() is Button and (on() as Button).text.begins_with("Deploy"))
	var up_from: Control = (main.overlay as ClassPicker)._cards[1]; up_from.grab_focus(); await frames(2); await tap(JOY_BUTTON_DPAD_UP, 4); ok("up on a class goes around and doesn't close the screen: %s" % called(on()), main.overlay is ClassPicker and on() != up_from)
	up_from.grab_focus(); await frames(2); await tap(JOY_BUTTON_A, 4); ok("A picks the class", (main.overlay as ClassPicker)._current == 1); await get_tree().create_timer(0.6).timeout; await tap(JOY_BUTTON_X, 10); ok("X deploys, no frame in the match", main.overlay == null and main.client.deployed)
	await get_tree().create_timer(1.0).timeout; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; await frames(3); ok("playing: the frame is gone (%s)" % Input.mouse_mode, not nav._clip.visible)
	var g: GameClient = main.client; var seen: Array[int] = []
	for i in 5: seen.append(g._want); await tap(JOY_BUTTON_Y, 4)
	ok("Y goes back and forth between the two guns: %s" % [seen], seen == [0, 1, 0, 1, 0]); g._take_out(GameConst.Slot.MELEE); await tap(JOY_BUTTON_Y, 4); ok("from the melee weapon to the main gun: %d" % g._want, g._want == 0); g._take_out(GameConst.Slot.SECOND); await get_tree().create_timer(1.0).timeout; await tap(JOY_BUTTON_RIGHT_STICK, 2); ok("quick melee: %d, back to %d" % [g._want, g._quick_back], g._want == 2 and g._quick_back == 1); await tap(JOY_BUTTON_Y, 4); ok("Y in the middle of it: the other gun (%d)" % g._want, g._want == 0)
	var wheel := InputEventMouseButton.new(); wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN; wheel.pressed = true; seen.clear(); for i in 4: seen.append(g._want); g._unhandled_input(wheel)
	ok("the mouse wheel still has all three: %s" % [seen], seen == [0, 1, 2, 0]); g._take_out(0); InputSetup.using_pad = true; await frames(20); print("     hud: ", main.hud._others.map(func(l: Label) -> String: return l.text if l.visible else "")); await shot("hud_pad")
	await tap(JOY_BUTTON_START, 6); ok("Start opens the menu: %s" % called(on()), main.overlay is PauseMenu and on() != null); await look_at("pause")
	btn("Settings").grab_focus(); await frames(2); await tap(JOY_BUTTON_A, 8); await look_at("pause_settings"); await tap(JOY_BUTTON_B, 8); if btn("Don't save") != null: await get_tree().create_timer(0.4).timeout; btn("Don't save").grab_focus(); await frames(2); await tap(JOY_BUTTON_A, 8)
	ok("back in the menu, on: %s" % called(on()), on() is Button and (on() as Button).text == "Settings")
	# as the host of a match with somebody else in it: the invitation, and muting
	var c: GameClient = main.client; var one := GameClient.Entry.new(); one.id = 77; one.name = "Somebody"; c.roster[77] = one; c.is_host = true; c.host_code = "K7PQ4"; c.host_address = "198.51.100.4:24777"; main._open_pause(); await frames(6); await look_at("pause_host")
	for b: Button in nav._all().filter(func(q: Control) -> bool: return q is Button and (q as Button).text.begins_with("Copy")): var t := b.text; b.grab_focus(); await frames(2); await tap(JOY_BUTTON_A, 4); ok("%s: %s" % [t, b.text], b.text == "Copied" and DisplayServer.clipboard_get() != ""); DisplayServer.clipboard_set("")
	btn("Mute players").grab_focus(); await frames(2); c.roster[77] = one; await tap(JOY_BUTTON_A, 8); await look_at("mute"); c.roster[77] = one; await tap(JOY_BUTTON_B, 6); ok("back in the menu, on: %s" % called(on()), on() is Button and (on() as Button).text == "Mute players")
	c.roster.erase(77); await tap(JOY_BUTTON_B, 6); ok("B goes on playing", main.overlay == null)
	await tap(JOY_BUTTON_DPAD_UP, 8); ok("D-pad up: class screen again", main.overlay is ClassPicker); await tap(JOY_BUTTON_B, 6); ok("B closes it", main.overlay == null)
	# the screen while the match moves to another host
	var cover := MoveCover.new("The host left", "Looking for the others..."); main.add_child(cover); cover._time = 3.9; await get_tree().create_timer(0.4).timeout; await frames(4); ok("while moving: %s" % called(on()), on() is Button and (on() as Button).text == "Leave match"); await shot("cover"); cover.queue_free(); await frames(3)
	main._open_pause(); await frames(6); btn("Leave match").grab_focus(); await frames(2); await tap(JOY_BUTTON_A, 20); ok("left: %s, %s" % [main.menu._page if main.menu != null else "-", called(on())], main.menu != null and main.menu.on_home() and on() != null)
	print("failed: ", fails); main._quit()
