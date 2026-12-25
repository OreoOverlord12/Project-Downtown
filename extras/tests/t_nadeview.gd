extends Node
# Does the thrower see their own grenade fly the way the server moves it? Server and client in one program, each with a world of its own.
var sv: GameServer; var cl: GameClient; var yaw := 0.0; var pitch := 0.1; var btn := 0; var mx := 0; var my := 0; var fails := 0; var n := 0
var srv := {}; var mine := {}; var other := {}
func ok(w: String, c: bool) -> void: n += 1; fails += int(not c); printerr(("ok   " if c else "FAIL ") + w)
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func _ready() -> void: go.call_deferred()
func go() -> void:
	InputSetup.apply()
	var vp := SubViewport.new(); vp.own_world_3d = true; add_child(vp)
	sv = GameServer.new(); vp.add_child(sv)
	var o := GameServer.Options.new(); o.local_only = true; o.port = 24793; o.bots = false; o.score_limit = 0
	await sv.start(o)
	cl = GameClient.new(); add_child(cl); cl.joined.connect(func() -> void: cl.deploy(0)); cl.join("127.0.0.1", 24793, "Thrower", 0)
	cl.input_override = func(_c: GameClient, c: PlayerCmd) -> void: c.buttons = btn; c.move_x = mx; c.move_y = my; cl.yaw = yaw; cl.pitch = pitch
	for i in 400:
		await get_tree().physics_frame
		if cl.alive: break
	ok("in the match", cl.alive); await wait(1.0)
	for run: Array in [["standing, up the street", 0.4, 0.15, 0, 0, -1.0], ["running", 2.0, 0.3, 0, 127, -1.0], ["at a wall close by", 1.5, -0.2, 127, 0, -1.0], ["straight down", 0.0, -1.4, 0, 0, -1.0], ["dying right after the throw", 3.0, 0.4, 0, 0, 0.3]]:
		var p: GameServer.Player = sv.players.values()[0]
		if not p.alive or p.state.grenades == 0: sv._spawn(p); await wait(1.0)
		yaw = run[1]; pitch = run[2]; mx = run[3]; my = run[4]; await wait(0.4)
		srv.clear(); mine.clear(); btn = PlayerCmd.GRENADE; await wait(0.15); btn = 0
		if run[5] > 0.0: await wait(run[5]); sv._kill(p, null, Protocol.Kill.SWITCHED, Vector3.ZERO)
		await wait(3.2); mx = 0; my = 0
		var worst := 0.0; var both := 0; var far := 0.0; var start: Vector3 = mine.get(1, [Vector3.ZERO])[0]
		for a: int in mine:
			if a <= 150: far = maxf(far, start.distance_to(mine[a][1]))
			if srv.has(a): both += 1; worst = maxf(worst, (srv[a] as Vector3).distance_to(mine[a][0]))
		ok("%s: the thrower sees it fly (%.1f m), at most %.3f m from the server's over %d steps" % [run[0], far, worst, both], both > 140 and worst < 0.02 and far > (0.2 if run[2] < -1 else 1.5))
		ok("   gone afterwards", cl.grenades._views.is_empty() and mine.size() > 145 and mine.size() < 200)
	printerr("%d checks, failed %d" % [n, fails]); get_tree().quit()
func _physics_process(_d: float) -> void:
	if sv != null:
		for g in sv.grenades: srv[g.age] = g.pos
	if cl != null and cl.grenades != null:
		for v in cl.grenades._views:
			if v.mine: mine[v.g.age] = [v.g.pos, v.node.position]
