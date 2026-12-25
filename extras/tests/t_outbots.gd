extends SceneTree
# Bots who start in the outer houses: do they all get out, and how fast?
var sv: GameServer
class Forced extends HomePicker:
	var which := 1
	func pick(team: int) -> Array[Transform3D]: which = 1 + randi() % 2 if randf() < 0.9 else 0; return (_homes[team][which] as HomePicker.Home).spots
class Counted extends HomePicker:
	var used := {}
	func pick(team: int) -> Array[Transform3D]:
		var r := super(team); var z := r[0].origin.z; var k := "main" if absf(z) < 10 else ("north" if z < 0 else "south"); used[k] = used.get(k, 0) + 1; return r
func _initialize() -> void: run.call_deferred()
func run() -> void:
	sv = GameServer.new(); get_root().add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.bots = true; o.bot_fill = 6; o.team_size = 8; o.port = 24790; o.score_limit = 0; o.time_limit_minutes = 0
	sv.homes = Counted.new() if OS.get_environment("NORMAL") else Forced.new(); await sv.start(o); sv.set_physics_process(false); for i in 5: await physics_frame
	for i in 6: # nobody plays, but the match needs somebody in it
		pass
	var began := {}; var where := {}; var times := {"main": [], "north": [], "south": []}; var stuck := []; var seen := {}
	for t in 60 * int(OS.get_environment("SECS") if OS.get_environment("SECS") else "240"):
		sv._physics_process(1.0 / 60)
		if t % 6: continue
		for p: GameServer.Player in sv.players.values():
			if p.decoy_of != 0: continue
			var key := "%d:%d" % [p.id, p.spawn_count]
			if not p.alive: began.erase(p.id); continue
			if not seen.has(key): seen[key] = true; began[p.id] = t; where[p.id] = p.state.pos
			if began.has(p.id):
				var out: float = p.state.pos.distance_to(where[p.id]); var home := "main" if absf(where[p.id].z) < 10 else ("north" if where[p.id].z < 0 else "south")
				if out > 13.0: times[home].append((t - began[p.id]) / 60.0); began.erase(p.id)
				elif t - began[p.id] > 60 * 14: stuck.append([p.name, home, where[p.id].snapped(Vector3.ONE * 0.1), p.state.pos.snapped(Vector3.ONE * 0.1), sv.defs[p.class_index].display_name, "speed %.1f" % p.state.vel.length(), "target %s" % (p.brain._target != null if "_target" in p.brain else "?"), "ammo %d" % p.state.loaded(), "spot %s" % [p.brain._spot.pos.snapped(Vector3.ONE * 0.1) if p.brain._spot != null else "-"]]); began.erase(p.id)
	for k: String in times: var l: Array = times[k]; l.sort(); print("%s: %d starts, out after %.1f s (half), %.1f s (9 of 10), %.1f s (slowest)" % [k, l.size(), l[l.size() / 2] if l else 0.0, l[l.size() * 9 / 10] if l else 0.0, l[-1] if l else 0.0])
	print("longer than 14 s: ", stuck.size()); for q in stuck.slice(0, 20): print("   ", q)
	print("kills ", sv.scores); if sv.homes is Counted: print("used ", (sv.homes as Counted).used); quit()
