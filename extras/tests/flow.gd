extends Node
# --do=practice|host|crash|join|quick [--map=creekside --fill=12] [--set=quick_off:city,quick_last:city]
var main: Node
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="): return a.get_slice("=", 1)
	return d
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func now() -> float: return Time.get_ticks_msec() / 1000.0
func _ready() -> void:
	Engine.max_fps = 60
	main = load("res://main.tscn").instantiate(); add_child(main)
	Settings.put("host_port", int(arg("port", "24777"))); Settings.put("player_name", arg("name", "Host"))
	Settings.put("host_bot_fill", 4 if arg("bots", "0") == "1" else 0)
	if arg("map", "") != "":
		Settings.put("host_map", arg("map", "")); Settings.put("host_off", ",".join(MapList.all().filter(func(e: MapList.Entry) -> bool: return e.id != arg("map", "")).map(func(e: MapList.Entry) -> String: return e.id))); Settings.put("host_bot_fill_creekside", int(arg("fill", "0")))
	for q in arg("set", "").split(",", false): Settings.put(q.get_slice(":", 0), int(q.get_slice(":", 1)) if q.get_slice(":", 1).is_valid_int() else q.get_slice(":", 1)) # --set=quick_off:city
	await wait(0.3)
	var act := arg("do", "practice"); var t := now()
	if act in ["join", "wait"]: main._join(arg("addr", "127.0.0.1:24777"))
	elif act == "quick": main._quick_search()
	elif act == "code": main._join(FileAccess.get_file_as_string(arg("code", "/tmp/code")).strip_edges()); act = "quick"
	else: main._start_game(main.Mode.PRACTICE if act == "practice" else main.Mode.HOST)
	var pid: int = main.server_pid
	if act == "quick":
		while main.client == null and now() - t < 30: await wait(0.05)
		print("[quick] %.1f s: %s" % [now() - t, "found a game" if main._mode in [main.Mode.QUICK_JOIN, main.Mode.CODE_JOIN] else "hosting my own, note '%s'" % main._quick_note])
	if act == "join": main.client.need_code.connect(func(code: String, varies: bool) -> void:
		print("[join] %.1f s: not getting in, my code is '%s' varies=%s" % [now() - t, code, varies])
		var f := FileAccess.open(arg("code", "/tmp/code"), FileAccess.WRITE); f.store_string(code); f.close())
	while main.client == null and act in ["host", "practice", "crash"] and now() - t < 20: await wait(0.05) # the map loads first
	pid = main.server_pid
	print("[%s] server pid %d" % [act, pid])
	while (main.client == null or main.client.status != GameClient.Status.PLAYING) and (main.client != null or act == "quick") and now() - t < 60: await wait(0.05)
	if main.client == null: print("[%s] ended in %.1f s; menu page '%s'" % [act, now() - t, main.menu._page]); show_msg(); await wait(0.2); get_tree().quit(); return
	print("[%s] in the match after %.1f s; host=%s address='%s' router=%d" % [act, now() - t, main.client.is_host, main.client.host_address, main.client.host_state])
	var until := now() + float(arg("secs", "4")); var sent := false; var mode: int = main._mode
	if arg("codeout", "") != "" and main.client != null:
		while main.client.host_code == "" and now() < until: await wait(0.1)
		await wait(3.0); print("[%s] code %s, meeting points %d" % [act, main.client.host_code, main.client.host_reached]); var cf := FileAccess.open(arg("codeout", ""), FileAccess.WRITE); cf.store_string(main.client.host_code); cf.close()
	if act == "quick":
		while now() < until:
			await wait(0.2)
			if main._mode != mode and main.client != null and main.client.status == GameClient.Status.PLAYING:
				mode = main._mode; print("[quick] %.1f s: now in another match, mode %d, host=%s" % [now() - t, mode, main.client.is_host])
	while now() < until and main.client != null:
		await wait(0.2)
		if act == "host" and not sent and arg("code", "") != "" and FileAccess.file_exists(arg("code", "")):
			sent = true; var code := FileAccess.get_file_as_string(arg("code", "")).strip_edges()
			await wait(1.0); print("[host] pasting code ", code, "; address shown: '", main.client.host_address, "' router=", main.client.host_state, " varies=", main.client.host_varies); main.client.let_in(code)
	if act == "crash": print("[crash] killing myself"); OS.kill(OS.get_process_id()); return
	if main.client == null: print("[%s] match ended by itself" % act); show_msg(); await wait(0.2); get_tree().quit(); return
	print("[%s] map %s, %s, water %.2f, others in sight of the server: %d" % [act, main.client.map_path, main.client.map.display_name if main.client.map != null else "none", main.client.world.water, main.client.remotes.size()])
	print("[%s] players: %s" % [act, ", ".join(main.client.roster.values().map(func(e: GameClient.Entry) -> String: return "%s(%s)" % [e.name, ["RED", "BLUE"][e.team]]))])
	pid = main.server_pid; t = now(); main._end_match(""); print("[%s] left in %.2f s; server still running: %s" % [act, now() - t, OS.is_process_running(pid) if pid > 0 else "-"])
	await wait(0.3); get_tree().quit()
func show_msg() -> void:
	for l: Label in main.menu.find_children("*", "Label", true, false):
		if l.autowrap_mode != 0 and l.text != "": print("   message: ", l.text)
