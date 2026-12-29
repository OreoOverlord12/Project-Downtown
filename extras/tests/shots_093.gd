extends Node
# Pictures of the Quick Match window, squads, hosting and the vote after a match. --out=folder [--scale=1.4]
var main: Node; var out := "/tmp/s93"; var quick := false ## without a graphics card a match is only fast enough while nothing gets drawn
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + k + "="): return a.get_slice("=", 1)
	return d
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.9)
	if quick: RenderingServer.render_loop_enabled = false
func friend(q: Squad, id: String, name: String, turn: int, doing: int, map := "") -> void:
	q._on_note({"t": "squad", "k": "here", "from": id, "v": GameConst.NET_VERSION, "name": name, "turn": turn, "doing": doing, "game": "x", "code": "K7PQ4" if doing == 2 else "", "map": map})
func _ready() -> void:
	out = arg("out", out); DirAccess.make_dir_recursive_absolute(out)
	for q: Array in [["window_mode", 0], ["quality", 0], ["shadows", 0], ["antialiasing", 0], ["resolution", int(arg("res", "360"))], ["player_name", "Tester"], ["news_seen", "99"], ["host_score", 2], ["host_score_creekside", int(arg("goal2", "2"))], ["host_bot_fill", 6], ["host_off", ""], ["host_last", "creekside"], ["quick_off", ""], ["ui_scale", float(arg("scale", "1.0"))]]: Settings.values[q[0]] = q[1]
	main = load("res://main.tscn").instantiate(); add_child(main); await wait(1.0); preload("res://extras/tests/progress_lab.gd").everything()
	if arg("only", "") != "vote":
		await shot("1_home")
		for b: Button in main.menu.find_children("*", "Button", true, false): if b.tooltip_text == "Game mode and maps": b.pressed.emit()
		await wait(0.4); await shot("2_play")
		var cards: Array = main.menu.find_children("*", "MapCard", true, false); (cards[0] as MapCard).pressed.emit(); await wait(0.2); await shot("3_play_one"); (cards[1] as MapCard).pressed.emit(); await wait(0.1)
		(main.menu.find_children("*", "Dialog", true, false)[0] as Dialog).close(); await wait(0.2); await shot("4_home_one"); Settings.put("quick_off", "")
		main.menu.open_squad(); await wait(0.3); await shot("5_squad_none"); main.squad.make(); await wait(0.3)
		friend(main.squad, "aaaaaaaaaaaaaaaa", "Moose", 1, 0); friend(main.squad, "bbbbbbbbbbbbbbbb", "Kazoo the Third", 2, 2, "creekside"); await wait(0.3); await shot("6_squad")
		(main.menu.find_children("*", "Dialog", true, false)[0] as Dialog).close(); await wait(0.2); await shot("7_home_squad"); main.squad.me.turn = 5; main.squad.changed.emit(); main.menu.say_who_leads(); await wait(0.3); await shot("8_not_leader"); main.squad.leave()
		main.menu.show_host(); await wait(0.3); await shot("9_host")
	quick = true; RenderingServer.render_loop_enabled = false; main._start_game(main.Mode.HOST); var t := Time.get_ticks_msec()
	while (main.client == null or main.client.status != GameClient.Status.PLAYING or not main.overlay is ClassPicker) and Time.get_ticks_msec() - t < 90000: await wait(0.2)
	await wait(1.0); if arg("class_open", "") == "" and main.overlay != null: main.overlay.deployed.emit(1)
	while main.client != null and not (main.client.can_vote() and main.client.phase == Protocol.Phase.ENDED) and Time.get_ticks_msec() - t < 200000: await wait(0.1)
	await wait(0.6); print("vote now: ", main.client.phase, " ", main.client.ballot.size(), " s left ", main.client.seconds_left(), " after ", Time.get_ticks_msec() - t, " screen ", main.overlay)
	await shot("a_vote"); print("then: ", main.client.phase, " ", main.client.seconds_left(), " voting ", main._voting, " screen ", main.overlay, " focus ", get_viewport().gui_get_focus_owner())
	if main.client.phase == Protocol.Phase.ENDED: main.client.vote(1); await wait(0.6); await shot("b_voted")
	while main._changing == "" and Time.get_ticks_msec() - t < 240000: await get_tree().process_frame
	await shot("c_loading")
	while main._changing != "" or main._cover != null: await get_tree().process_frame
	await wait(1.5); await shot("d_next"); print("next: deployed ", main.client.deployed, " screen ", main.overlay); main._quit()
