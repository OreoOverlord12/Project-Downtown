extends SceneTree
# Which house people start from, and whether every spot in them is usable
var sv: GameServer; var bad := 0
class Still extends BotBrain:
	func on_spawn(_y: float) -> void: pass
	func on_hurt(_b: GameServer.Player) -> void: pass
	func think() -> PlayerCmd: var c := _cmd; c.buttons = 0; c.move_x = 0; c.move_y = 0; return c
func ok(what: String, good: bool) -> void: print("  ok   " if good else "  FAIL ", what); if not good: bad += 1
func _initialize() -> void: run.call_deferred()
func step(n := 1) -> void: for i in n: sv._physics_process(1.0 / 60)
func add(id: int, team: int, cls: int, at := Vector3.INF) -> GameServer.Player:
	var p := GameServer.Player.new(); p.id = id; p.is_bot = true; p.team = team; p.class_index = cls; p.next_class = cls; p.brain = Still.new(sv, p, 0); p.name = "x%d" % id; p.deployed = true; sv.players[id] = p; sv._spawn(p); p.protect_until = 0
	if at != Vector3.INF: p.state.pos = at
	return p
func house(p: Vector3) -> String: return "main" if absf(p.z) < 10 else ("north" if p.z < 0 else "south")
func share(team: int, n := 40) -> Dictionary:
	var out := {"main": 0, "north": 0, "south": 0}; var before := sv.players.duplicate()
	for i in n: var p := add(50, team, i % 4); out[house(p.state.pos)] += 1; ok("own end of the map", signf(p.state.pos.x) == (-1.0 if team == 0 else 1.0)) if signf(p.state.pos.x) != (-1.0 if team == 0 else 1.0) else null; sv.players.erase(50)
	sv.players = before; return out
func say(t: int) -> String: return " / ".join((sv.homes._homes[t] as Array).map(func(h: HomePicker.Home) -> String: return "%s %.2f" % [house(h.middle), sv.homes.danger(h, t)]))
func run() -> void:
	sv = GameServer.new(); get_root().add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.bots = false; o.port = 24777; o.score_limit = 0; o.time_limit_minutes = 0; await sv.start(o); sv.set_physics_process(false); for i in 5: await physics_frame
	sv.phase = Protocol.Phase.PLAYING
	for t in 2: print("team ", t, ": ", (sv.homes._homes[t] as Array).map(func(h: HomePicker.Home) -> String: return "%s: %d spots, %d doors" % [house(h.middle), h.spots.size(), h.exits.size()]))
	ok("three houses each", sv.homes._homes[0].size() == 3 and sv.homes._homes[1].size() == 3)
	for t in 2:
		var s := 1.0 if t == 0 else -1.0 # red sits at x = -42, blue is the same turned by half a turn
		var at := func(x: float, z: float) -> Vector3: return Vector3(x * s, 0.1, z * s)
		sv.players.clear(); sv.homes.forget(); ok("nobody around: the main house %s" % [share(t)], share(t).main == 40)
		var e := add(1, 1 - t, 0, at.call(-34, 2)); print("     ", say(t)); var q := share(t); ok("enemy in front of the main house: %s" % [q], q.main == 0)
		e.state.pos = at.call(-34, -19); print("     ", say(t)); q = share(t); ok("enemy in front of the %s house: %s" % [house(e.state.pos), q], q[house(e.state.pos)] == 0)
		e.state.pos = at.call(-50, 11.5); print("     ", say(t)); q = share(t); ok("enemy behind the fence between main and %s: %s" % [house(at.call(-50, 20)), q], q[house(at.call(-50, 20))] == 0)
		e = add(1, 1 - t, 3, at.call(20, 0.4)); print("     ", say(t)); q = share(t); ok("sniper far down the street who sees the main house: %s" % [q], q.main == 0)
		e = add(1, 1 - t, 1, at.call(20, 0.4)); print("     ", say(t)); q = share(t); ok("the same with a shotgun: %s" % [q], q.main == 40)
		e.state.pos = at.call(20, 0.4); e.state.car_on = true; e.state.car_pos = at.call(-37, 1); print("     ", say(t)); q = share(t); ok("RC car at the main house: %s" % [q], q.main == 0); e.state.car_on = false
		sv.homes.note_loss(t, at.call(-39, 1)); print("     ", say(t)); q = share(t); ok("teammate just died in front of the main house: %s" % [q], q.main == 0); sv.tick += 660; q = share(t); ok("11 s later: %s" % [q], q.main == 40); sv.homes.forget()
		var copy := add(2, 1 - t, 2, at.call(-36, 0)); copy.decoy_of = 1; q = share(t); ok("a decoy doesn't count: %s" % [q], q.main == 40); sv.players.clear()
		for i in 3: add(i + 1, 1 - t, 0, at.call(-34, [-19, 0, 19][i]))
		print("     ", say(t)); q = share(t); ok("enemies everywhere: still somewhere %s" % [q], q.main + q.north + q.south == 40); sv.players.clear()
	# every spot: free, on the floor, and there's a way out and across the map
	var world := sv.world
	for t in 2:
		for h: HomePicker.Home in sv.homes._homes[t]:
			for sp in h.spots:
				sv.players.clear(); var p := add(1, t, 1, sp.origin); step(20); var moved := p.state.pos.distance_to(sp.origin)
				if moved > 0.25 or not p.state.on_ground: ok("%s spot %s moved %.2f" % [house(sp.origin), sp.origin, moved], false)
				var path := sv.nav.path(t, sp.origin, Vector3(0, 0, 3)) if sv.nav.has_method("path") else PackedVector3Array()
				if path.size() < 2 or path[-1].distance_to(Vector3(0, 0, 3)) > 1.5: ok("%s spot %s has no way to the middle: %s" % [house(sp.origin), sp.origin, path], false)
				for other in h.spots: if other != sp and other.origin.distance_to(sp.origin) < 1.25: ok("two spots too close: %s %s" % [sp.origin, other.origin], false)
	ok("all %d spots checked" % (sv.map.get_spawns(0).size() + sv.map.get_spawns(1).size()), true)
	var inside := sv.bot_map; while not inside.is_done(): inside.work(50000)
	var wrong := 0
	for s in inside.spots: if absf(s.pos.x) > 42.5 and absf(s.pos.x) < 55.5 and ((absf(s.pos.z) < 8) or (absf(s.pos.z) > 14.8 and absf(s.pos.z) < 26)): wrong += 1
	ok("bots have %d places to check, %d of them in houses" % [inside.spots.size(), wrong], wrong == 0)
	print("failed: ", bad); quit()
