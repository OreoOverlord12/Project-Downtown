extends Node
# A real match with two players and bots over a real connection: do all of them agree on what is broken? One is there from the
# start, the other one joins in the middle. --secs= --port= (of a relay that makes the connection bad, leading to 25720)
# --map=creekside --size=16: there. A footbridge falls while only the first one watches.
var sv: GameServer; var n := 0; var bad := 0; var a := {}
func ok(what: String, good: bool, more := "") -> void: n += 1; bad += int(not good); print("  ok   " if good else "  FAIL ", what, " ", more)
func ticks(k: int) -> void: for i in k: await get_tree().physics_frame
func join(name_: String) -> GameClient:
	var c := GameClient.new(); add_child(c); c.join("127.0.0.1", int(a.get("port", "25720")), name_, 0)
	for k in 900:
		await ticks(1)
		if c.status == GameClient.Status.PLAYING: break
	return c
func same(c: GameClient) -> String:
	var wrong := 0
	for i in sv.world.props.size(): if sv.world.props[i].broken != c.world.props[i].broken: wrong += 1
	for i in sv.world.panes.size(): if sv.world.panes[i].broken != c.world.panes[i].broken: wrong += 1
	for i in sv.world.props.size(): if Breakable.stage(sv.world.props[i].damage, sv.world.props[i].def.bridge) != c.props._stage[i] and c.props._waiting.is_empty(): wrong += 1
	return "" if wrong == 0 else "%d differ" % wrong
## Bots go on shooting, so news is always on the way. But a difference must never last: how many pictures until there is none?
func settle(c: GameClient) -> int:
	for k in 180:
		if same(c) == "": return k
		await ticks(1)
	return -1
func _ready() -> void:
	for q in OS.get_cmdline_user_args(): a[q.get_slice("=", 0).trim_prefix("--")] = q.substr(q.find("=") + 1)
	InputSetup.apply(); Settings.values["voice"] = 0; sv = GameServer.new(); add_child(sv); var o := GameServer.Options.new(); o.use_internet = false; o.bots = true; o.bot_fill = 6; o.port = 25720; var m := MapList.of(a.get("map", "city")); o.map_path = m.path; o.team_size = m.most; o.bot_fill = int(a.get("size", "6")); o.score_limit = 0; o.time_limit_minutes = 0; sv.start(o); await ticks(20)
	var one := await join("One"); ok("the first one is in", one.status == GameClient.Status.PLAYING); one.deploy(0); var secs := int(a.get("secs", "20"))
	for i in secs * 6:
		await ticks(10); var p: GameServer.Player = sv.players.values()[randi() % sv.players.size()]; sv._boom(p, sv.world.props[randi() % sv.world.props.size()].middle, 4.0, 150.0, 5.0, sv.tick, 0, Protocol.Kill.GRENADE, [])
	var bridge: Variant = null
	for q in sv.world.props:
		if q.def.bridge and not q.broken and bridge == null: bridge = q
	if bridge != null:
		for k in 6: sv._boom(sv.players.values()[0], bridge.middle + Vector3(0, 0.3, 0), 5.0, 175.0, 6.0, sv.tick, 0, Protocol.Kill.GRENADE, []); await ticks(3)
		ok("a footbridge falls", bridge.broken)
	GameClient._secret = "somebody else"; one.set("seen", 1); var two := await join("Two"); ok("the second one joins in the middle", two.status == GameClient.Status.PLAYING); await ticks(5); var s0 := await settle(two); ok("and sees the same at once", s0 >= 0 and s0 < 40, "after %d ticks" % s0)
	for i in secs * 6:
		await ticks(10); var p: GameServer.Player = sv.players.values()[randi() % sv.players.size()]; sv._boom(p, sv.world.props[randi() % sv.world.props.size()].middle, 4.0, 150.0, 5.0, sv.tick, 0, Protocol.Kill.GRENADE, [])
	await ticks(90); var gone := sv.world.props.filter(func(p): return p.broken).size(); var s1 := await settle(one); var s2 := await settle(two); ok("both agree with the host", s1 >= 0 and s2 >= 0, "%d things gone; agreed after %d and %d ticks" % [gone, s1, s2])
	ok("nothing old is still waiting", one.props._waiting.all(func(c): return c.tick > sv.tick - 60)); sv._new_match(); await ticks(60)
	ok("a new match: everything is back for all", await settle(one) >= 0 and await settle(two) >= 0 and sv.world.props.filter(func(p): return p.broken).size() < 5, "%s %s" % [same(one), same(two)])
	if sv.car_fires != null and one.vehicle_views != null:
		for k in sv.car_fires.cars.size(): if k % 5 == 0: sv.car_fires.hurt(k, 99999.0)
		await ticks(60); var odd := 0
		for c: GameClient in [one, two]: for k in sv.car_fires.cars.size(): if c.vehicle_views._cars[k].next != sv.car_fires.cars[k].state: odd += 1
		ok("all agree on the vehicles", odd == 0, "%d burning, %d wrong" % [sv.car_fires.cars.filter(func(q): return q.state != 0).size(), odd])
	print("connected: ", one.status == GameClient.Status.PLAYING and one.silence() < 2.0, " ", two.status == GameClient.Status.PLAYING and two.silence() < 2.0); print("%d checks, %d failed; host's ticks %d us on average, %d at worst" % [n, bad, sv.stat_tick_usec, sv.stat_tick_worst]); one.leave(); two.leave(); sv.stop(); get_tree().quit(bad)
