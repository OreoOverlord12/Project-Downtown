extends Node
# One player in a match with votes on the next map. --do=host|join --vote=city,creekside (one per match, "-" = none) --secs=120
# --leave=60: goes home then. --die=loading: gone in the middle of the first map change
# Matches end after the first kill. See vote_test.sh. Says what happens and whether it was right.
var main: Node; var act := ""; var plan: PackedStringArray; var fails := 0; var t0 := 0
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + k + "="): return a.get_slice("=", 1)
	return d
func say(t: String) -> void: print("[%s %5.1f] %s" % [arg("name", act), (Time.get_ticks_msec() - t0) / 1000.0, t])
func ok(t: String, good: bool) -> void: fails += int(not good); say(("ok   " if good else "FAIL ") + t)
func c() -> GameClient: return main.client
func place() -> String: return MapList.of(c().map_path).id if c() != null else "-"
func people() -> String: return ", ".join(c().roster.values().filter(func(e: GameClient.Entry) -> bool: return not e.is_bot).map(func(e: GameClient.Entry) -> String: return "%s/%s%s" % [e.name, "RB"[e.team], "*" if c().is_mate(e) else ""]))
func _ready() -> void:
	Engine.max_fps = 60; t0 = Time.get_ticks_msec(); act = arg("do", "host"); plan = arg("vote", "").split(",", false)
	main = load("res://main.tscn").instantiate(); add_child(main)
	for q: Array in [["player_name", arg("name", act)], ["host_port", int(arg("port", "24790"))], ["host_score", int(arg("goal", "1"))], ["host_score_creekside", int(arg("goal", "1"))], ["host_bot_fill", int(arg("fill", "4"))], ["host_bot_fill_creekside", int(arg("fill2", "8"))], ["host_team_size", int(arg("size", "8"))], ["host_team_size_creekside", 16], ["host_off", arg("off", "")], ["host_last", arg("last", "creekside")], ["news_seen", "99"]]: Settings.put(q[0], q[1])
	await get_tree().create_timer(0.4).timeout
	if act == "host": main._start_game(main.Mode.HOST)
	else: main._join(arg("addr", "127.0.0.1:" + arg("port", "24790")))
	var round_ := 0; var voting := false; var voted := false; var was := ""; var was_no := -1; var was_team := -1; var was_id := 0; var gap := 0; var over := false; var began := 0; var deployed := false; var changes := 0; var lost := false
	while Time.get_ticks_msec() - t0 < float(arg("secs", "120")) * 1000.0:
		await get_tree().process_frame
		if float(arg("leave", "0")) > 0.0 and Time.get_ticks_msec() - t0 > float(arg("leave", "0")) * 1000.0: say("leaves"); main._quit(); return
		if arg("die", "") == "loading" and main._changing != "": say("dies while loading"); OS.kill(OS.get_process_id()); return
		if c() == null or c().status != GameClient.Status.PLAYING:
			if main.menu != null and main.menu._page in ["home", "join"] and Time.get_ticks_msec() - t0 > 8000 and not lost:
				lost = true; ok("still in the match (menu page %s)" % main.menu._page, false)
				for l: Label in main.menu.find_children("*", "Label", true, false): if l.autowrap_mode != 0 and l.text != "": say("   message: " + l.text)
			if gap == 0 and was != "": gap = Time.get_ticks_msec()
			continue
		if main.overlay is ClassPicker and not deployed and c().roster.has(c().my_id):
			deployed = true; main.overlay.deployed.emit(randi() % 5); say("in, on %s, team %d, people %s" % [place(), c().my_team(), people()])
		if not c().roster.has(c().my_id) or not c().deployed: continue
		if place() != was or c().match_no != was_no:
			if was != "":
				ok("match %d on %s%s" % [c().match_no, place(), "" if gap == 0 else ", loading took %.1f s" % ((Time.get_ticks_msec() - gap) / 1000.0)], c().match_no == was_no + 1)
				ok("same team (%d) and number (%d), 0 kills" % [c().my_team(), c().my_id], (c().my_team() == was_team or arg("moves", "0") == "1") and c().my_id == was_id and c().roster[c().my_id].kills == 0)
				changes += int(place() != was); began = Time.get_ticks_msec()
			was = place(); was_no = c().match_no; was_team = c().my_team(); was_id = c().my_id; gap = 0; over = false; voted = false
		if began > 0 and c().alive and c().phase == Protocol.Phase.PLAYING: say("alive again after %.1f s, cover %s, controls %s" % [(Time.get_ticks_msec() - began) / 1000.0, main._cover != null, c().controls_on]); began = 0
		if c().phase == Protocol.Phase.ENDED and not over:
			over = true; round_ += 1; say("over, %d s to go, choices: %s" % [c().seconds_left(), ", ".join(c().ballot.map(func(b: GameClient.Choice) -> String: return "%s(%d seats%s)" % [b.map.id, b.seats, "" if b.fits else ", too small"]))])
		if c().can_vote() and not voted and c().seconds_left() < 13:
			voted = true; var want: String = plan[(round_ - 1) % plan.size()] if plan.size() > 0 else "-"
			var shown: Array = main.hud.find_children("*", "MapCard", true, false).filter(func(m: MapCard) -> bool: return m.is_visible_in_tree()); ok("%d cards to see, the pointer is %s" % [shown.size(), "there" if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE else "not there"], shown.size() == c().ballot.size() and (Input.mouse_mode == Input.MOUSE_MODE_VISIBLE or DisplayServer.get_name() == "headless"))
			for m: MapCard in shown: if m.map.id == want: m.pressed.emit()
			await get_tree().create_timer(1.0).timeout; if c() != null: say("voted %s: %s, %d s to go" % [want, ", ".join(c().ballot.map(func(b: GameClient.Choice) -> String: return "%s %d" % [b.map.id, b.votes])), c().seconds_left()])
	if c() != null and c().status == GameClient.Status.PLAYING: say("people: %s" % people())
	say("map changes: %d, failed: %d" % [changes, fails])
	main._quit()
