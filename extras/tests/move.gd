extends Node
# Plays along (standing around) and reports what happens when hosts leave.
#   --do=host|code|quick --name= --code=<file> --secs= --class= --leave=<seconds after getting in> --how=leave|quit|stopserver
var main: Node; var t0 := 0.0; var left := false; var was := {}; var lines := 0; var in_at := -1.0; var gone_at := -1.0
func arg(k: String, d: String) -> String: # the last one counts, so a test can add its own to the usual ones
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="): d = a.trim_prefix("--" + k + "=")
	return arg("code", "") if k == "codeout" and d == "CODE" else d
func now() -> float: return Time.get_ticks_msec() / 1000.0
func wall() -> String: return "%.2f" % fmod(Time.get_unix_time_from_system(), 1000.0)
func say(s: String) -> void: print("[%s %s] %s" % [arg("name", "?"), wall(), s])
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
## Hosts on that map. With --vote=1 it's only the first one, and everybody votes for another one after each match.
func only(id: String) -> void:
	var others: Array = MapList.all().filter(func(e: MapList.Entry) -> bool: return e.id != id).map(func(e: MapList.Entry) -> String: return e.id)
	Settings.put("host_off", "" if arg("vote", "0") == "1" else ",".join(others)); Settings.put("host_last", others[0]); Settings.put("quick_last", others[0])
func _ready() -> void: go.call_deferred()
func go() -> void:
	Engine.max_fps = 60
	main = load("res://main.tscn").instantiate(); add_child(main)
	Settings.put("host_port", int(arg("port", "24777"))); Settings.put("player_name", arg("name", "Host")); Settings.put("class_index", int(arg("class", "0")))
	Settings.put("host_bot_fill", int(arg("fill", "4"))); Settings.put("host_minutes", int(arg("minutes", "15"))); Settings.put("host_score", int(arg("goal", "50"))); Settings.put("host_who", 2 if arg("open", "0") == "1" else 1)
	if arg("map", "") != "": only(arg("map", "")); Settings.put("host_bot_fill_creekside", int(arg("fill", "4"))); Settings.put("host_team_size_creekside", maxi(12, int(arg("fill", "4")))); Settings.put("host_score_creekside", int(arg("goal", "50")));
	Progress.earned.connect(func(r: Progress.Report) -> void: say("PAID %s fresh %d total %d facts %s purse %d first %d" % [r.key, r.fresh, r.pay.total(), str(r.facts.to_list()).replace(" ", ""), r.after, int(r.first_match)]))
	await wait(0.2 + float(arg("wait", "0"))); t0 = now(); purse("START")
	# --gun=rifle_heavy --second=bat --sight=2 : what they pick, as far as it's unlocked
	var mine: ClassDef = ClassDef.load_all()[int(arg("class", "0"))]
	for i in mine.primaries.size(): if mine.primaries[i].model == arg("gun", ""): MyGear.pick_main(mine, i); MySights.pick(arg("gun", ""), int(arg("sight", "0")))
	for i in mine.secondaries.size(): if mine.secondaries[i].model == arg("second", ""): MyGear.pick_second(mine, i)
	# --squad=make:3 makes a squad and waits for 3 people, --squad=join:4 comes in after 4 s. --do=wait then only comes along
	if arg("squad", "") != "":
		var file := "/tmp/squad_code"; var q: Squad = main.squad
		q.changed.connect(func() -> void: say("SQUAD %d %s%s" % [q.state, ", ".join(q.members().map(func(m: Squad.Member) -> String: return "%s:%d" % [m.name, m.doing])), " lead" if q.i_lead() else ""]))
		q.ended.connect(func(why: String) -> void: say("SQUAD ended: " + why))
		if arg("squad", "").begins_with("make"):
			q.make(); var out := FileAccess.open(file, FileAccess.WRITE); out.store_string(q.code); out.close()
			var from := now()
			while q.members().size() < int(arg("squad", "").get_slice(":", 1)) and now() - from < 40.0: await wait(0.1)
			await wait(0.5)
		else:
			await wait(float(arg("squad", "").get_slice(":", 1)))
			q.enter(FileAccess.get_file_as_string(file).strip_edges() if arg("code2", "") == "" else arg("code2", ""))
	if float(arg("again", "0")) > 0.0: get_tree().create_timer(float(arg("again", "0"))).timeout.connect(func() -> void: say("PRESSES Quick Match, menu page %s" % (main.menu._page if main.menu != null else "-")); if main.menu != null: main.menu.quick.emit())
	match arg("do", "host"):
		"host": main._start_game(main.Mode.HOST)
		"quick": main._quick_search()
		"practice": main._start_game(main.Mode.PRACTICE)
		"serve":
			main._serve_only()
			while main.server == null or not main.server.running: await wait(0.1)
			var f := FileAccess.open(arg("codeout", ""), FileAccess.WRITE); f.store_string(main.server.code); f.close(); say("serving, code " + main.server.code); in_at = now()
			main.server.log_line.connect(func(l: String) -> void: say("  server: " + l)); main.server.stopped.connect(func(r: String) -> void: say("server stopped '%s'" % r))
		"code":
			while not FileAccess.file_exists(arg("code", "")): await wait(0.2)
			main._join(FileAccess.get_file_as_string(arg("code", "")).strip_edges())
		"join": main._join(arg("addr", ""))
		"browse": # Custom Match > Join: takes the first match on the list
			while main.menu == null: await wait(0.1)
			main.menu.show_join(); var from := now()
			while main.menu._browser.games().is_empty() and now() - from < 30.0: await wait(0.1)
			var found: Array = main.menu._browser.games(); say("LIST after %.1f s: %s" % [now() - from, ", ".join(found.map(func(l: MatchBrowser.Listed) -> String: return "%s on %s %d/%d" % [l.name, MapList.of(l.map).id, l.people, l.seats]))])
			await wait(2.0); var rows: Array = main.menu._lan_list.find_children("*", "Button", true, false); say("ROWS %d" % rows.size())
			if not rows.is_empty(): (rows[0] as Button).pressed.emit()
	while now() - t0 < float(arg("secs", "60")):
		await wait(0.05); look()
		var g: GameClient = main.client
		if arg("vote", "0") == "1" and g != null and g.can_vote() and g.my_vote < 0:
			for i in g.ballot.size(): if g.ballot[i].map.path != g.map_path: g.vote(i); say("votes for %s" % g.ballot[i].map.title); break
		if g != null and g.alive: # --mark=1 points at something every few seconds; everybody says whose marks they see
			if arg("mark", "0") == "1" and int(now()) % 6 == 0 and g.squad_marks.is_empty(): g.pitch = -0.4; g.mark_for_squad()
			var from: String = ",".join(g.squad_marks.keys().map(func(i: int) -> String: return g.roster[i].name if g.roster.has(i) else "?"))
			if from != "" and from != get_meta("marks", ""): set_meta("marks", from); say("MARKS from " + from)
		if left and arg("stay", "0") == "0" and now() - gone_at > float(arg("linger", "1")): break
	say("END " + state()); purse("END"); main._quit()
## What this player owns, for pay_check.py
func purse(when: String) -> void: say("PURSE %s balance %d matches %d characters %d notices %s" % [when, Progress.balance(), Progress.data.matches, int(Progress.data.characters), str(Progress.notices)])
## What the others have in their hands, as this player sees it
func gear() -> void:
	var c: GameClient = main.client; if c == null: return
	var out: Array[String] = []
	if c.kit != null: out.append("me:%s,%s,%d" % [c.kit.primary.model, c.kit.secondary.model, MySights.of(c.kit.primary.model)])
	for r: RemotePlayer in c.remotes.values():
		var e: GameClient.Entry = c.roster.get(r.id)
		if e != null and not e.is_bot and r.kit != null: out.append("%s:%s,%s,%d" % [e.name, r.kit.primary.model, r.kit.secondary.model, Sights.of(r.sights, r.kit.primary.model)])
	out.sort(); say("GEAR " + " ".join(out))
## The final numbers of all real people, as this player got them from the host
func final(c: GameClient) -> void:
	var rows: Array[String] = []
	for e: GameClient.Entry in c.roster.values(): if not e.is_bot: rows.append("%s,%d,%d,%d,%d,%d" % [e.name, e.team, e.kills, e.assists, e.damage, e.played])
	rows.sort(); say("FINAL %s-%d winner %d me %d | %s" % [c.game_id, c.match_no, c.winner, c.my_id, " ".join(rows)])
func state() -> String:
	var c: GameClient = main.client
	if c == null: return "no match; menu page %s, message '%s'" % [main.menu._page if main.menu != null else "-", texts()]
	if c.status != GameClient.Status.PLAYING: return "status %d" % c.status
	var host := "?"; var people: Array[String] = []; var bots := 0
	for e: GameClient.Entry in c.roster.values():
		if e.is_host: host = e.name
		if e.is_bot: bots += 1
		else: people.append("%s#%d %s %d/%d" % [e.name, e.id, "RB"[e.team], e.kills, e.deaths])
	people.sort()
	return "gen %d host %s | %s %d:%d left %ds no %d | %s + %d bots | %s ping %d" % [c.gen, host, c.map.display_name if c.map != null else "no map", c.scores[0], c.scores[1], c.seconds_left(), c.match_no, ", ".join(people), bots, "alive" if c.alive else "dead", c.ping_ms]
func texts() -> String:
	var out := ""
	if main.menu != null:
		for l: Label in main.menu.find_children("*", "Label", true, false):
			if l.autowrap_mode != 0 and l.text.length() > 30: out += l.text + " "
	return out.left(160)
# orders while it runs: a file <name>.cmd next to the code file
var pics := 0
func shot(n: String) -> void:
	if arg("pics", "0") == "0": return
	pics += 1; var k := pics
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/shots"); get_viewport().get_texture().get_image().save_png("/tmp/shots/mv_%s%02d_%s.png" % [arg("name", "?"), k, n]); say("PICTURE %02d %s" % [k, n])
func orders() -> void:
	var f := arg("code", "").get_base_dir() + "/" + arg("name", "?") + ".cmd"
	if arg("code", "") == "" or not FileAccess.file_exists(f): return
	var what := FileAccess.get_file_as_string(f).strip_edges(); DirAccess.remove_absolute(f); say("ORDER %s; %s" % [what, state()])
	if what.begins_with("shot"): shot(what.trim_prefix("shot ").strip_edges()); return
	match what:
		"pause": main._open_pause()
		"tab": Input.action_press("scoreboard")
		"untab": Input.action_release("scoreboard")
		"leave": main._end_match("")
		"quit": main._quit()
		"join": main._join(FileAccess.get_file_as_string(arg("code", "")).strip_edges())
		"state": say("STATE " + state())
		"gear": gear()
		"host": main._start_game(main.Mode.HOST)
		"quick": main._quick_search()
		"chat": main.client.say_chat("Hello from " + arg("name", "?"), false)
		"orphans": Node.print_orphan_nodes()
		"mem": say("MEM %.1f MB, objects %d, nodes %d, orphans %d" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
func look() -> void:
	orders()
	var c: GameClient = main.client
	var s := {"playing": c != null and c.status == GameClient.Status.PLAYING, "gen": c.gen if c != null else -1, "cover": main._cover != null, "move": main._move.why if main._move != null else -1, "alive": c != null and c.alive, "host": c != null and c.is_host}
	if c != null and arg("walk", "1") == "1" and not c.input_override.is_valid(): c.input_override = drive
	if s.playing and main.overlay is ClassPicker and not c.deployed: main.overlay.deployed.emit(int(arg("class", "0")))
	if c != null and not c.has_meta("ears"):
		c.set_meta("ears", true); c.chat.connect(func(who: String, team: int, only: bool, text: String) -> void: say("CHAT from %s: %s" % [who, text]))
	if s.playing and in_at < 0: in_at = now(); say("IN after %.1f s: %s" % [now() - t0, state()])
	if arg("codeout", "") != "" and s.playing and c.is_host and c.host_reached > 0 and not FileAccess.file_exists(arg("codeout", "")):
		var f := FileAccess.open(arg("codeout", ""), FileAccess.WRITE); f.store_string(c.host_code); f.close(); say("code " + c.host_code)
	if s != was:
		if s.playing and was.get("playing", false) and s.gen != was.gen: pass
		if s.cover and not was.get("cover", false): shot("cover")
		if not s.cover and was.get("cover", false): shot("after"); get_tree().create_timer(1.5).timeout.connect(shot.bind("after2"))
		if s.cover != was.get("cover", false): say("cover %s" % ("ON" if s.cover else "off; " + state()))
		if s.move != was.get("move", -1): say("move %s %s" % [["LEAVING", "LOST", "RETURN"][s.move] if s.move >= 0 else "done", state() if s.move >= 0 else ""])
		if s.gen != was.get("gen", -1) and s.gen >= 0 and s.playing: say("NOW IN GEN %d: %s" % [s.gen, state()])
		if s.alive and not was.get("alive", false): say("spawned; " + state())
		if not s.playing and was.get("playing", false) and main._move == null: say("OUT: " + state())
		was = s
	if main._cover != null and main._cover._text.text != get_meta("t", ""): set_meta("t", main._cover._text.text); say("   screen: %s / %s" % [main._cover._title.text, main._cover._text.text]); shot("text")
	if c != null and s.playing and c.phase != get_meta("ph", -1): set_meta("ph", c.phase); set_meta("ph_at", now()); say("PHASE %s; %s" % [["playing", "over"][c.phase], state()]); if c.phase == Protocol.Phase.ENDED: final(c)
	if arg("leaveat", "") == "ended" and s.playing and c.phase == Protocol.Phase.ENDED and not left and now() - float(get_meta("ph_at", 0.0)) > float(arg("after", "2")):
		left = true; gone_at = now(); say("LEAVING on the final scoreboard; " + state()); main._end_match("")
	if arg("leave", "") != "" and in_at > 0 and not left and now() - in_at > float(arg("leave", "0")):
		left = true; gone_at = now(); say("LEAVING (%s) %s" % [arg("how", "leave"), state()])
		match arg("how", "leave"):
			"leave": main._end_match("")
			"quit": main._quit()
			"stopserver":
				for b: Button in main.menu.find_children("*", "Button", true, false):
					if b.text == "Stop server": b.pressed.emit()
# Runs through the city along the bots' walking map and shoots at enemies it sees, so people get killed.
var nav: BotNav; var path := PackedVector3Array(); var pi := 0; var stuck := 0
func drive(c: GameClient, cmd: PlayerCmd) -> void:
	if not c.alive or c.map == null: return
	if nav == null: nav = BotNav.new(); nav.build(c.map)
	if not nav.is_ready(): return
	var pos := c.state.pos; var eye := c.state.eye(); var team := c.my_team()
	if path.is_empty() or pi >= path.size() or stuck > 90: path = nav.path(team, pos, nav.random_point(team)); pi = 0; stuck = 0
	var target: RemotePlayer = null; var best := 45.0
	if c.seq % 4 == 0 or get_meta("foe", 0) != 0:
		for r: RemotePlayer in c.remotes.values():
			if not r.shown or r.team == team: continue
			var dist := eye.distance_to(r.shown_pos)
			if dist < best and not c.world.ray(eye, r.shown_pos + Vector3(0, 0.9, 0), 1e9): best = dist; target = r
	set_meta("foe", target.id if target != null else 0)
	if target != null:
		var d := target.shown_pos + Vector3(0, 0.95, 0) - eye; c.yaw = atan2(-d.x, -d.z); c.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		cmd.buttons = PlayerCmd.FIRE if c.seq % 12 < 9 else 0; cmd.move_x = 127 if c.seq % 80 < 40 else -127; stuck = 0
		return
	while pi < path.size() and Vector2(path[pi].x - pos.x, path[pi].z - pos.z).length() < 0.5: pi += 1
	if pi < path.size(): var d := path[pi] - pos; c.yaw = atan2(-d.x, -d.z)
	c.pitch = 0.0; cmd.move_y = 127
	stuck = stuck + 1 if c.state.vel.length() < 0.4 else 0
