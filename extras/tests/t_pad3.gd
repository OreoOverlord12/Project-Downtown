extends "res://extras/tests/t_pad.gd"
# New in 0.9.93 with a controller only: the window next to Quick Match, squads, the maps under "Host a game", and the
# vote on the next map after a match. --pics=folder
func card(n: String) -> MapCard:
	for c: MapCard in main.find_children("*", "MapCard", true, false): if c.is_visible_in_tree() and c.map.id == n: return c
	return null
func dialog() -> Dialog:
	for d: Dialog in main.find_children("*", "Dialog", true, false): if d.is_visible_in_tree() and not d.is_queued_for_deletion(): return d
	return null
func go() -> void:
	quick()
	main = load("res://main.tscn").instantiate(); add_child(main); await frames(8); nav = PadNav.live
	for q: Array in [["player_name", "Tester"], ["news_seen", "99"], ["fps_limit", 0], ["sync", 0], ["quality", 0], ["shadows", 0], ["quick_off", ""], ["host_off", ""], ["host_last", "creekside"], ["host_score", 1], ["host_score_creekside", 1], ["host_bot_fill", 4], ["host_bot_fill_creekside", 4]]: Settings.values[q[0]] = q[1]
	Settings.apply(); main.menu.show_home(); await frames(4)
	await tap(JOY_BUTTON_DPAD_DOWN); ok("first: %s" % called(on()), on() is Button and (on() as Button).text == "Quick Match")
	await tap(JOY_BUTTON_DPAD_RIGHT); ok("right of it: %s" % called(on()), on() is Button and (on() as Button).tooltip_text == "Game mode and maps"); var arrow := on()
	await tap(JOY_BUTTON_A, 8); ok("the window: %s" % called(on()), dialog() != null and dialog().is_ancestor_of(on())); await look_at("play")
	card("city").grab_focus(); await frames(2); await tap(JOY_BUTTON_A, 4); ok("A takes the City off: '%s'" % Settings.values["quick_off"], Settings.values["quick_off"] == "city" and on() == card("city"))
	card("creekside").grab_focus(); await frames(2); await tap(JOY_BUTTON_A, 4); ok("one map stays on: '%s'" % Settings.values["quick_off"], not "creekside" in Settings.values["quick_off"] and Settings.maps_on("quick_off").size() == 1)
	await tap(JOY_BUTTON_DPAD_LEFT, 4); ok("left goes to the City: %s" % called(on()), on() == card("city")); await tap(JOY_BUTTON_A, 4); ok("both on again: '%s'" % Settings.values["quick_off"], Settings.values["quick_off"] == "")
	await tap(JOY_BUTTON_B, 8); ok("B closes it, back on: %s" % called(on()), dialog() == null and on() == arrow and main.menu.on_home())
	btn("Squad").grab_focus(); await frames(2); await tap(JOY_BUTTON_A, 8); ok("squad: %s" % called(on()), dialog() != null and on() is Button and (on() as Button).text == "Make a squad"); await look_at("squad_none")
	btn("Make a squad").grab_focus(); await frames(2); await tap(JOY_BUTTON_A, 10); ok("made one: %s" % main.squad.code, main.squad.active()); await look_at("squad"); btn("Copy").grab_focus(); await frames(2); await tap(JOY_BUTTON_A, 4); ok("copied: %s" % DisplayServer.clipboard_get(), btn("Copied") != null and DisplayServer.clipboard_get() == main.squad.code); btn("Leave the squad").grab_focus(); await frames(2); await tap(JOY_BUTTON_A, 10)
	ok("left it, on: %s" % called(on()), not main.squad.active() and on() != null)
	if dialog() != null: await tap(JOY_BUTTON_B, 8)
	ok("back on: %s" % called(on()), dialog() == null and main.menu.on_home() and on() is Button and (on() as Button).text.begins_with("Squad"))
	btn("Custom Match").grab_focus(); await frames(2); await tap(JOY_BUTTON_A, 10); await look_at("join", 300); await tap(JOY_BUTTON_RIGHT_SHOULDER, 8); ok("RB: the other side (%s)" % main.menu._page, main.menu._page == "host"); await look_at("host", 500); card("city").grab_focus(); await frames(2); await tap(JOY_BUTTON_A, 6); ok("City off: '%s', on: %s" % [Settings.values["host_off"], called(on())], Settings.values["host_off"] == "city" and on() == card("city")); await tap(JOY_BUTTON_A, 6); ok("and on again: '%s'" % Settings.values["host_off"], Settings.values["host_off"] == "")
	await tap(JOY_BUTTON_START, 6)
	for i in 600:
		if main.client != null and main.client.status == GameClient.Status.PLAYING and main.overlay is ClassPicker: break
		await get_tree().create_timer(0.1).timeout
	await get_tree().create_timer(0.7).timeout; await tap(JOY_BUTTON_X, 10); ok("playing on %s" % main.client.map_path.get_file(), main.client.deployed)
	var asked := 0
	for round_ in 2:
		for i in 2400:
			if main.client.can_vote() and main.client.phase == Protocol.Phase.ENDED: break
			await get_tree().create_timer(0.1).timeout
		asked = main.client.match_no; await frames(6); ok("the vote: %s" % called(on()), on() is MapCard); await tap(JOY_BUTTON_A, 4); ok("A right after the end does nothing yet (%d)" % main.client.my_vote, main.client.my_vote < 0); await get_tree().create_timer(1.4).timeout
		await shot("vote%d" % round_); var want := "city" if "creekside" in main.client.map_path else "creekside"
		for i in 4: if on() != card(want): await tap(JOY_BUTTON_DPAD_RIGHT, 3)
		ok("on %s" % want, on() == card(want)); await tap(JOY_BUTTON_A, 4); ok("A votes for it (%d)" % main.client.my_vote, main.client.my_vote >= 0 and main.client.ballot[main.client.my_vote].map.id == want)
		for i in 600:
			if main.client != null and main.client.match_no != asked and main._changing == "" and main._cover == null and main.client.phase == Protocol.Phase.PLAYING: break
			await get_tree().create_timer(0.1).timeout
		ok("now on %s, playing, no frame left (%s)" % [main.client.map_path.get_file(), called(on())], want in main.client.map_path and main.client.deployed and main.overlay == null and not nav._clip.visible)
	print("failed: ", fails); main._quit()
