extends "res://extras/tests/t_cars.gd"
# Ping grenades thrown onto roofs: does everybody within 20 meters, seen from above, get marked, at whatever height? [--map=creekside]
func run() -> void:
	sv = Ears.new(); get_root().add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.bots = false; o.port = 24000 + randi() % 700; o.score_limit = 0; o.time_limit_minutes = 0
	for a in OS.get_cmdline_user_args(): if a.begins_with("--map="): o.map_path = MapList.of(a.trim_prefix("--map=")).path
	await sv.start(o); sv.set_physics_process(false)
	for i in 6: await physics_frame
	step(30); seed(3); var ping: GrenadeDef
	for d in sv.defs: for g in d.grenades: if g.kind == GrenadeDef.Kind.PING: ping = g
	var area := MapPlan.of(o.map_path).area; var roofs := 0; var got := [0, 0, 0, 0, 0]; var all := [0, 0, 0, 0, 0]; var highest := 0.0; var beyond := 0
	for k in 4000:
		if roofs >= 120: break
		var top := Vector3(randf_range(area.position.x, area.end.x), 19.5, randf_range(area.position.y, area.end.y))
		if not sv.world.ray_throw(top, top - Vector3(0, 19, 0), sv.tick): continue
		var roof := sv.world.ray_pos; if roof.y < 5.0: continue
		roofs += 1; highest = maxf(highest, roof.y); clear(); var me := add(1, 0, 0, roof + Vector3(0, 0.1, 0)); var who: Array[GameServer.Player] = []; var far: Array[float] = []
		for n in 10:
			var r := 2.4 * (n + 0.5); var a := randf() * TAU; var at := roof + Vector3(sin(a), 0, cos(a)) * r; at.y = 2.4
			if not sv.world.ray_floor(at, at - Vector3(0, 5, 0)): continue
			who.append(add(10 + n, 1, 0, sv.world.ray_pos + Vector3(0, 0.05, 0)))
		var c := PlayerCmd.new(); c.set_look(0.0, -1.4); var g := Grenade.new(); g.set_def(ping); g.pos = roof + Vector3(0, 1.2, 0); g.before = g.pos; g.team = 0; g.owner = 1; g.vel = Vector3(0, [0.0, 14.0, 20.0][k % 3], 0); g.thrown_at = sv.tick; sv.grenades.append(g)
		while not sv.grenades.is_empty(): step()
		if arg_on("--show=1") and roofs % 6 == 0: print("   roof %.1f, went off at %s, %s" % [roof.y, g.pos.snapped(Vector3.ONE * 0.1), who.map(func(p: GameServer.Player) -> String: return "%.0f%s" % [p.state.pos.distance_to(g.pos), "+" if p.marked_until > sv.tick else "-"])])
		for p in who:
			var flat := Vector2(p.state.pos.x - g.pos.x, p.state.pos.z - g.pos.z).length(); var marked := p.marked_until > sv.tick
			if flat < 20.0: all[int(flat / 4.0)] += 1; got[int(flat / 4.0)] += int(marked)
			elif flat > 20.1 and marked: beyond += 1
	print("%s: %d roofs up to %.1f m" % [o.map_path, roofs, highest]); for b in 5: print("   %2d to %2d m away on the ground: %d of %d marked" % [b * 4, b * 4 + 4, got[b], all[b]])
	ok("everybody within 20 m is marked", got == all); ok("nobody beyond", beyond == 0); quit(fails)
func arg_on(a: String) -> bool: return OS.get_cmdline_user_args().has(a)
