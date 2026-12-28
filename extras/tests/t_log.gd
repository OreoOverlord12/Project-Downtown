extends Node
# Does the logbook of a player's game agree with what the server knows? Bots play, one real client watches and plays along. --secs= --goal=
class Spy extends GameServer:
	var truth := {"deaths": [], "spawns": {}, "specials": {}, "ground": {}, "alive": {}, "squares": {}}; var plan: MapPlan; var on := false; var probe := MatchLog.new()
	func _kill(o: Player, by: Player, cause: Protocol.Kill, push: Vector3) -> void:
		var was := o.alive; var k := {}; for p: Player in players.values(): k[p.id] = p.kills
		super(o, by, cause, push)
		if on and was and cause != Protocol.Kill.SWITCHED:
			var who := -1; for id: int in k: if players.has(id) and players[id].kills > k[id]: who = id
			truth.deaths.append([who, players[who].class_index if who >= 0 else -1, o.id, o.class_index, cause])
	func _spawn(p: Player) -> void:
		super(p); if on: truth.spawns[p.class_index] = truth.spawns.get(p.class_index, 0) + 1
	func _send_snapshots() -> void:
		super()
		if not on or phase != Protocol.Phase.PLAYING: return
		for p: Player in players.values():
			if p.decoy_of != 0 or not p.alive: continue
			truth.alive[p.class_index] = truth.alive.get(p.class_index, 0) + 2
			if p.state.on_ground: truth.ground[p.class_index] = truth.ground.get(p.class_index, 0) + 2; probe.plan = plan; var s := probe.square_of(p.state.pos); truth.squares[s] = truth.squares.get(s, 0) + 2
	func _broadcast(ch: int, b: StreamPeerBuffer) -> void:
		if on and b.data_array[0] == Protocol.S.SPECIAL: truth.specials[b.data_array[2]] = truth.specials.get(b.data_array[2], 0) + 1
		super(ch, b)
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + k + "="): return a.substr(a.find("=") + 1)
	return d
func _ready() -> void:
	InputSetup.apply()
	for f in LogBook.files(): DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var sv := Spy.new(); sv.plan = MapPlan.of(GameConst.CITY); add_child(sv); var o := GameServer.Options.new(); o.port = 24400 + randi() % 90; o.use_internet = false; o.score_limit = int(arg("goal", "0")); o.time_limit_minutes = 0; o.bot_fill = 6
	sv.start(o); while not sv.running: await get_tree().process_frame
	var c := GameClient.new(); c.mode = "practice"; add_child(c); c.join("127.0.0.1", o.port, "Tester", 2); while c.status != GameClient.Status.PLAYING or c.log == null or c.log.first < 0: await get_tree().process_frame
	c.input_override = func(me: GameClient, cmd: PlayerCmd) -> void: cmd.move_y = 127; me.yaw += 0.01; cmd.buttons = PlayerCmd.FIRE if randf() < 0.3 else (PlayerCmd.ABILITY if randf() < 0.02 else 0)
	sv.on = true; c.deploy(2); var secs := int(arg("secs", "60")); print("recording, first update at ", c.log.first)
	await get_tree().create_timer(secs).timeout
	sv.on = false; for i in 30: await get_tree().physics_frame
	var t0 := Time.get_ticks_usec(); var page := c.log.page(); var t1 := Time.get_ticks_usec(); MatchLog.add_places(page, c.log.places); var t2 := Time.get_ticks_usec(); LogBook.save(c.log); var t3 := Time.get_ticks_usec(); LogBook.wait(); var t4 := Time.get_ticks_usec(); var text := JSON.stringify(page)
	print("page %.1f ms, places %.1f ms (in the background); a save holds the game up for %.1f ms and is done after %.1f ms; %d bytes, of that places %d (%d raw)" % [(t1 - t0) / 1e3, (t2 - t1) / 1e3, (t3 - t2) / 1e3, (t4 - t2) / 1e3, text.length(), String(page.places).length(), page.places_size])
	var back := LogBook.read(LogBook.files()[0]).places(); var at := 0; var groups := 0; var sum := 0; var want := 0
	while at < back.size():
		var cnt := back[at + 2]
		for i in cnt: sum += back[at + 3 + cnt + i]
		at += 3 + cnt * 3; groups += 1
	for g: int in c.log.places: for s: int in c.log.places[g]: want += c.log.places[g][s] & 0xFFFFFFFF
	print("read back: %d groups, %d ticks, written %d" % [groups, sum, want])
	var T: Dictionary = sv.truth; var mine := []
	for d: Array in page.deaths: mine.append([d[1], d[2] if d[1] >= 0 else -1, d[3], d[4], d[5]])
	var ids := {}; for id: int in c.log._who: ids[c.log._who[id]] = id
	var same := 0; var n := 0
	for i in mini(mine.size(), T.deaths.size()):
		var a: Array = mine[i]; var b: Array = T.deaths[i]; n += 1
		if ids.get(a[0], -1) == b[0] and a[1] == b[1] and ids.get(a[2], -1) == b[2] and a[3] == b[3] and a[4] == b[4]: same += 1
		else: print("  differs ", a, " ", b)
	print("deaths: server %d, logbook %d, identical %d" % [T.deaths.size(), mine.size(), same])
	var sp := {}; var al := {}; for l: Array in page.lives: if l[5] == 1: sp[l[1]] = sp.get(l[1], 0) + 1
	for l: Array in page.lives: al[l[1]] = al.get(l[1], 0) + l[3]
	print("spawns  server ", _sorted(T.spawns), "  logbook ", _sorted(sp)); print("alive s server ", _sorted(T.alive, 60.0), "  logbook ", _sorted(al, 60.0))
	var us := {}; for q: Array in page.specials: us[q[1]] = us.get(q[1], 0) + q[2]
	print("specials server ", _sorted(T.specials), "  logbook ", _sorted(us))
	var sq := {}; var gr := {}
	var vis := 0
	for g: int in c.log.places: for s: int in c.log.places[g]: var n1: int = c.log.places[g][s] & 0xFFFFFFFF; sq[s] = sq.get(s, 0) + n1; gr[g % 16] = gr.get(g % 16, 0) + n1; vis += c.log.places[g][s] >> 32
	print("squares walked into: ", vis)
	var off := 0; var all := 0; var keys := {}; for s: int in sq: keys[s] = 1
	for s: int in T.squares: keys[s] = 1
	for s: int in keys: off += absi(int(sq.get(s, 0)) - int(T.squares.get(s, 0))); all += int(T.squares.get(s, 0))
	print("ground s server ", _sorted(T.ground, 60.0), "  logbook ", _sorted(gr, 60.0), "; squares used %d, time in a different square %.2f%%" % [sq.size(), 50.0 * off / maxf(all, 1)])
	print("people ", page.players); print("first lives ", page.lives.slice(0, 5)); print("first deaths ", page.deaths.slice(0, 3)); print("rest ", {"game": page.game, "numbers": page.numbers, "own": page.own_numbers, "mode": page.mode, "seconds": page.seconds, "over": page.over, "winner": page.winner, "floors": page.floors, "match": page.match})
	if o.score_limit > 0: print("winner on the server ", sv.winner, " scores ", sv.scores)
	c.leave(); print("files ", LogBook.files()); print("tester in it: ", FileAccess.get_file_as_string(LogBook.files()[0]).to_lower().contains("tester")); var path := LogBook.export(); print("exported to ", path, " ", FileAccess.get_file_as_string(path).length(), " ", JSON.parse_string(FileAccess.get_file_as_string(path)).matches.size())
	c.queue_free(); sv.stop(); await get_tree().create_timer(0.3).timeout; get_tree().quit()
func _sorted(d: Dictionary, by := 1.0) -> String:
	var out := []; for k in 5: out.append(("%.1f" % (d.get(k, 0) / by)) if by != 1.0 else str(d.get(k, 0)))
	return "[" + ", ".join(out) + "]"
