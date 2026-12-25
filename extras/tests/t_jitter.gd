extends SceneTree
# How twitchy bots are up close: reversals, hops and sideways speed within 12 m of an enemy. --secs= --skill= --size=
var args := {}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	run.call_deferred()
func run() -> void:
	var sv := GameServer.new(); get_root().add_child(sv)
	var o := GameServer.Options.new(); o.local_only = true; o.bot_skill = int(args.get("skill", "1")); o.port = 24500 + randi() % 200; o.score_limit = 0; o.time_limit_minutes = 0; o.map_path = "res://maps/city.tscn"; o.team_size = 8; o.bot_fill = int(args.get("size", "6"))
	await sv.start(o); sv.set_physics_process(false); for i in 10: await physics_frame
	var old := {}; var near := 0; var flips := 0; var hops := 0; var side := 0.0; var acc := 0.0; var was := {}; var turn := 0.0; var yaws := {}; var run_len: Array[int] = []; var since := {}; var spin_flips := 0; var spin := {}
	for i in int(args.get("secs", "240")) * 60:
		sv._physics_process(1.0 / 60)
		for p in sv.players.values():
			if not p.alive or p.state.car_on or p.state.charging or p.decoy_of != 0: old.erase(p.id); was.erase(p.id); since.erase(p.id); spin.erase(p.id); continue
			var foe: GameServer.Player = null; var best := 12.0
			for q in sv.players.values(): if q.alive and q.team != p.team and q.state.pos.distance_to(p.state.pos) < best and absf(q.state.pos.y - p.state.pos.y) < 1.5: best = q.state.pos.distance_to(p.state.pos); foe = q
			if foe == null or p.brain._target == 0: old.erase(p.id); was.erase(p.id); since.erase(p.id); spin.erase(p.id); continue
			var to: Vector3 = foe.state.pos - p.state.pos; to.y = 0; to = to.normalized(); var lat: float = p.state.vel.dot(to.cross(Vector3.UP)); near += 1; side += absf(lat)
			if was.has(p.id): acc += (p.state.vel - was[p.id][0]).length() * 60.0; hops += 1 if was[p.id][1] and not p.state.on_ground and p.state.vel.y > 3.0 else 0
			was[p.id] = [p.state.vel, p.state.on_ground]
			if absf(lat) > 1.2:
				var sg := signf(lat)
				if old.has(p.id) and old[p.id] != sg: flips += 1; run_len.append(i - since.get(p.id, i)); since[p.id] = i
				if not since.has(p.id): since[p.id] = i
				old[p.id] = sg
			var y: float = p.brain._yaw
			if yaws.has(p.id):
				var dy := wrapf(y - yaws[p.id], -PI, PI); turn += absf(dy)
				if absf(dy) > 0.004: 
					if spin.has(p.id) and spin[p.id] != signf(dy): spin_flips += 1
					spin[p.id] = signf(dy)
			yaws[p.id] = y
	run_len.sort(); var s := near / 60.0
	print("skill %s: %.0f s of close fights; direction changes %.2f per s (typical run %.2f s), hops %.2f per s, sideways %.1f m/s, acceleration %.0f m/s2, turning %.1f rad/s, turn flips %.1f per s" % [args.get("skill", "1"), s, flips / s, run_len[run_len.size() / 2] / 60.0 if run_len else 0.0, hops / s, side / near, acc / near, turn / s, spin_flips / s])
	quit()
