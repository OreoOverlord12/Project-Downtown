extends Node
# Bots play on a map as fast as the PC can, and everything that says something about the map is written down:
#   godot --headless --path . --script res://extras/tests/boot.gd -- --node=res://extras/tests/t_mapbots.gd --map=creekside --size=12 --secs=900 --goal=100 --skill=1 --out=/tmp/mb.json
# extras/tests/map_report.py makes pictures and numbers out of it.
class Watch extends GameServer:
	var walks := []; var fights := []; var stuck := []; var spawns := []; var matches := []; var began_at := 0; var ended := false; var seen := {}; var lost := []
	func _broadcast(ch: int, b: StreamPeerBuffer) -> void:
		var r := Wire.reader(b.data_array)
		if r.get_u8() == Protocol.S.DEATH:
			var v := r.get_u8(); var k := r.get_u8(); var c := r.get_u8(); r.get_u16(); var p: Player = players.get(k); var q: Player = players.get(v)
			if q != null and q.decoy_of == 0 and c != Protocol.Kill.SWITCHED:
				var by := p.state.pos if p != null and p != q else q.state.pos
				fights.append([tick, q.team, snapped(q.state.pos.x, 0.1), snapped(q.state.pos.y, 0.1), snapped(q.state.pos.z, 0.1), snapped(by.x, 0.1), snapped(by.y, 0.1), snapped(by.z, 0.1), c, tick - q.spawn_tick, p.class_index if p != null else -1, int(p != null and p.decoy_of != 0)])
		super(ch, b)
	func restart_bot(p: Player) -> void: stuck.append([tick, p.team, snapped(p.state.pos.x, 0.01), snapped(p.state.pos.y, 0.01), snapped(p.state.pos.z, 0.01), int(p.decoy_of != 0)]); super(p)
	func _spawn(p: Player) -> void: super(p); if p.decoy_of == 0: spawns.append([tick, p.team, snapped(p.state.pos.x, 0.1), snapped(p.state.pos.z, 0.1), 0]); seen[p.id] = spawns.size() - 1
	var down := [] ## bridges: [second, x, z]
	func look() -> void:
		if tick % 30 == 0:
			for p in world.props:
				if p.def.bridge and p.broken and not down.any(func(d: Array) -> bool: return d[3] == match_no and d[1] == int(p.middle.x)): down.append([tick / 60, int(p.middle.x), int(p.middle.z), match_no])
		if tick % 60 == 0:
			for p: Player in players.values(): if p.alive and p.decoy_of == 0: walks.append([p.team, snapped(p.state.pos.x, 0.1), snapped(p.state.pos.y, 0.1), snapped(p.state.pos.z, 0.1), p.class_index])
		if tick % 6 == 0:
			for p: Player in players.values():
				if p.alive and p.brain != null and p.brain._target != 0 and seen.has(p.id): spawns[seen[p.id]][4] = tick - spawns[seen[p.id]][0]; seen.erase(p.id) # first time they see somebody
		if phase == Protocol.Phase.ENDED and not ended: ended = true; matches.append([(tick - began_at) / 3600.0, scores[0], scores[1]])
		elif phase == Protocol.Phase.PLAYING and ended: ended = false; began_at = tick
var args := {}
func _ready() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	run.call_deferred()
func run() -> void:
	var sv := Watch.new(); add_child(sv); var map := MapList.of(args.get("map", "creekside")); var o := GameServer.Options.new(); o.map_path = map.path; o.local_only = true; o.port = 24000 + randi() % 900; o.bot_skill = int(args.get("skill", "1")); o.team_size = map.most; o.bot_fill = int(args.get("size", str(map.usual))); o.score_limit = int(args.get("goal", str(map.goal))); o.time_limit_minutes = int(args.get("minutes", "15"))
	var t0 := Time.get_ticks_msec(); await sv.start(o); print("server ready after ", Time.get_ticks_msec() - t0, " ms"); sv.set_physics_process(false); for i in 5: await get_tree().physics_frame
	var took := PackedInt32Array(); var secs := int(args.get("secs", "300")); var worst := []
	for i in secs * 60:
		var t := Time.get_ticks_usec(); sv._physics_process(1.0 / 60); took.append(Time.get_ticks_usec() - t); sv.look()
		if i % 600 == 0: await get_tree().physics_frame
		if i % 18000 == 17999: print("minute ", (i + 1) / 3600, " score ", sv.scores, " deaths ", sv.fights.size(), " restarts ", sv.stuck.size())
	var some := took.duplicate(); some.sort(); var sum := 0
	for t in some: sum += t
	var out := {"map": map.id, "size": o.bot_fill, "secs": secs, "walks": sv.walks, "fights": sv.fights, "stuck": sv.stuck, "spawns": sv.spawns, "matches": sv.matches, "packs": sv.packs.map(func(p): return [p.pos.x, p.pos.y, p.pos.z]), "spots": sv.bot_map.spots.map(func(s): return [snapped(s.pos.x, 0.1), snapped(s.pos.y, 0.1), snapped(s.pos.z, 0.1), int(s.inside), snapped(s.view, 0.1), s.checked[0], s.checked[1]]),
		"avg": sum / float(some.size()), "median": some[some.size() / 2], "p99": some[some.size() * 99 / 100], "p999": some[some.size() * 999 / 1000], "max": some[-1], "over8": some.size() - some.bsearch(8000)}
	if not sv.bot_map.crossings.is_empty(): print("over the creek, picked by red and blue: ", sv.bot_map.crossings.map(func(c: BotMap.Crossing) -> String: return "(%d, %d)%s %d:%d" % [c.pos.x, c.pos.z, " wet" if c.wet else (" bridge" if c.bridge != null else ""), c.used[0], c.used[1]]))
	print("broken at the end: ", sv.wreck.broken_by_group, " bridges down in all: ", sv.down.size(), " ", sv.down, "; vehicles blown up ", sv.car_fires.exploded, " of ", sv.car_fires.cars.size())
	var worn := []
	for i in sv.car_fires.cars.size(): worn.append(roundi(100.0 - 100.0 * sv.car_fires.cars[i].health / sv.car_fires.full(i)))
	worn.sort(); worn.reverse(); print("vehicles, how much of their health is gone in %: ", worn)
	FileAccess.open(args.get("out", "/tmp/mb.json"), FileAccess.WRITE).store_string(JSON.stringify(out)); print("done: ", sv.matches.size(), " matches, ", sv.fights.size(), " deaths, ", sv.stuck.size(), " restarts, spots ", sv.bot_map.spots.size(), ". Tick avg ", int(out.avg), " median ", out.median, " p99 ", out.p99, " p99.9 ", out.p999, " max ", out.max, " us"); sv.stop(); get_tree().quit()
