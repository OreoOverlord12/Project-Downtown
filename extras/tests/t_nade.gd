extends SceneTree
func _initialize() -> void: go.call_deferred()
func go() -> void:
	var sv := GameServer.new(); get_root().add_child(sv)
	var o := GameServer.Options.new(); o.local_only = true; o.port = 24791; o.bots = false; o.score_limit = 0
	await sv.start(o)
	sv.set_physics_process(false)
	for i in 5: await physics_frame
	var p := GameServer.Player.new(); p.id = 9; p.is_bot = false; p.next_class = 2; sv.players[9] = p; sv._spawn(p)
	p.state.pos = Vector3(-24, 0.01, -8); p.state.buttons = 0
	for i in 260:
		sv.tick += 1
		var c := PlayerCmd.new(); c.seq = i + 1; c.set_look(0, -1.5); c.set_view_tick(sv.tick)
		if i == 60: c.buttons = PlayerCmd.FIRE
		sv._execute(p, c, sv.tick)
		if p.projectiles.size() and i % 6 == 0: print(i, " proj ", p.projectiles[0].pos - p.state.pos, " v ", p.projectiles[0].vel, " rest ", p.projectiles[0].resting, " age ", p.projectiles[0].age)
		if p.state.vel.length() > 1 and i % 5 == 0: print(i, " me v ", p.state.vel, " hp ", p.health)
	quit()
