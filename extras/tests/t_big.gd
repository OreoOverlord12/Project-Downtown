extends "res://extras/tests/round100.gd"
# 16 against 16 on Creekside: the page for hosting, the scoreboard, the list of who shot whom and the end of the match.
# --out=/tmp/big --z=1.0 (menu size)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	out = args.get("out", "/tmp/big")
	for pair: Array in [["window_mode", 0], ["shadows", 1], ["quality", 0], ["antialiasing", 0], ["player_name", "Tester"], ["news_seen", ProjectSettings.get_setting("application/config/version")], ["host_map", "creekside"], ["ui_scale", float(args.get("z", "1.0"))]]:
		Settings.values[pair[0]] = pair[1]
	Settings.apply()
	DirAccess.make_dir_recursive_absolute(out)
	ProgressLab.somebody_new()
	RenderingServer.render_loop_enabled = false
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await frames(20)
	ProgressLab.everything()
	var map := MapList.of("creekside")
	main.menu.show_host()
	await frames(4)
	await shot("host_usual")
	print("usual: ", Settings.num(map.setting("host_team_size")), " v, ", Settings.num(map.setting("host_score")), " kills")
	for s: HSlider in main.menu.find_children("*", "HSlider", true, false):
		if s.max_value == 16:
			s.value = 16
	await frames(4)
	await shot("host_16")
	print("biggest: ", Settings.num(map.setting("host_team_size")), " v, bots up to ", Settings.num(map.setting("host_bot_fill")), ", ", Settings.num(map.setting("host_score")), " kills")
	Settings.put("host_who", 0); Settings.put("host_off", "city"); main.menu.show_host()
	await frames(4)
	for s: HSlider in main.menu.find_children("*", "HSlider", true, false):
		if s.max_value == 16:
			s.value = 16
	await shot("practice_16")
	press(main.menu, "Start")
	get_viewport().disable_3d = true # without a graphics card the match would run out of time
	print("in the match: ", await wait_for(func() -> bool: return main.client != null and main.client.status == GameClient.Status.PLAYING and main.overlay != null, 90.0))
	main.overlay.deployed.emit(0)
	print("alive: ", await wait_for(func() -> bool: return main.client == null or main.client.alive, 90.0))
	# By the clock on the wall: without a graphics card the game's own time hardly moves.
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < float(args.get("secs", "45")) * 1000.0:
		await get_tree().process_frame
	print("people: ", main.client.roster.size())
	Input.action_press("scoreboard")
	await frames(6)
	await shot("scores")
	Input.action_release("scoreboard")
	await frames(3)
	await shot("playing")
	main.client.phase = Protocol.Phase.ENDED
	main.client.winner = 0
	await frames(6)
	await shot("end")
	get_tree().quit()
