extends "res://extras/tests/ui81.gd"
# From the menu to a match on Creekside and back, and then one in the city: does everything look right each time?
# --out=/tmp/r100


func wait_for(what: Callable, most: float) -> bool:
	var t := Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t < most * 1000.0:
		await get_tree().create_timer(0.1).timeout
	return what.call()


func shot(what: String) -> void:
	if RenderingServer.get_rendering_device() != null: # not with --rendering-driver dummy
		await super(what)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	out = args.get("out", "/tmp/r100")
	for pair: Array in [["window_mode", 0], ["shadows", 1], ["quality", 1], ["antialiasing", 1], ["player_name", "Tester"], ["news_seen", ProjectSettings.get_setting("application/config/version")], ["host_map", "creekside"], ["volume", 0.0]]:
		Settings.values[pair[0]] = pair[1]
	Settings.apply()
	DirAccess.make_dir_recursive_absolute(out)
	ProgressLab.somebody_new()
	RenderingServer.render_loop_enabled = false
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await frames(20)
	ProgressLab.everything()
	await shot("menu_before")
	for map: String in ["creekside", "city"]:
		Settings.put("host_who", 0); Settings.put("host_off", "city" if "creekside" in map else "creekside")
		main.menu.show_host()
		await frames(4)
		press(main.menu, "Start")
		await frames(4)
		await shot(map + "_loading")
		var t := Time.get_ticks_msec()
		print("in the match: ", await wait_for(func() -> bool: return main.client != null and main.client.status == GameClient.Status.PLAYING and main.overlay != null, 60.0), " after ", (Time.get_ticks_msec() - t) / 1000.0, " s on ", main.client.map.display_name)
		await shot(map + "_pick")
		main.overlay.deployed.emit(0)
		print("alive: ", await wait_for(func() -> bool: return main.client == null or main.client.alive, 20.0), " still in the match: ", main.client != null)
		await get_tree().create_timer(2.0).timeout
		await shot(map + "_start")
		Input.action_press("scoreboard")
		await frames(4)
		await shot(map + "_scores")
		Input.action_release("scoreboard")
		main._open_pause()
		await frames(6)
		await shot(map + "_pause")
		main._end_match("")
		await frames(20)
		await shot("menu_after_" + map)
	get_tree().quit()
