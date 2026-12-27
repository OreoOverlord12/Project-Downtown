extends SceneTree
# Bot matches as fast as the PC can, for comparing two versions (it also runs in 0.7.4):  --secs=5400 --seed=1 --size=6 --out=/tmp/cmp.json
class Watch extends GameServer:
	var rows := []; var kills := {}; var deaths := {}; var alive_ticks := {}; var dealt := {}; var causes := {}; var gun_kills := {}; var gun_ticks := {}; var began_at := 0; var m_kills := 0; var m_damage := 0.0; var ended := false; var through := 0; var restarts := 0
	func _damage(o: Player, amount: int, by: Player, cause: Protocol.Kill, spot: Vector3, seq: int, push: Vector3, splash := false) -> void:
		var hp := o.health; super(o, amount, by, cause, spot, seq, push, splash); var d := maxi(hp - o.health, 0) if o.alive or o.health <= 0 else 0
		if by != null and by != o and o.decoy_of == 0: m_damage += d; dealt[by.class_index] = dealt.get(by.class_index, 0) + d
	func _broadcast(ch: int, b: StreamPeerBuffer) -> void:
		var r := Wire.reader(b.data_array)
		if r.get_u8() == Protocol.S.DEATH:
			var v := r.get_u8(); var k := r.get_u8(); var c := r.get_u8(); r.get_u16(); var p: Player = players.get(k); var q: Player = players.get(v)
			if c != Protocol.Kill.SWITCHED and q != null: deaths[q.class_index] = deaths.get(q.class_index, 0) + 1
			if p != null and k != v:
				if p.decoy_of != 0: p = players.get(p.decoy_of)
				if p != null: m_kills += 1; kills[p.class_index] = kills.get(p.class_index, 0) + 1; causes[c] = causes.get(c, 0) + 1; var g := def_of(p).primary.display_name; gun_kills[g] = gun_kills.get(g, 0) + 1
		super(ch, b)
	func restart_bot(p: Player) -> void: restarts += 1; super(p)
	func look() -> void:
		for p: Player in players.values(): if p.alive and p.decoy_of == 0: alive_ticks[p.class_index] = alive_ticks.get(p.class_index, 0) + 1; var g := def_of(p).primary.display_name; gun_ticks[g] = gun_ticks.get(g, 0) + 1
		if phase == Protocol.Phase.ENDED and not ended:
			ended = true; var w: Variant = get("wreck"); rows.append({"minutes": (tick - began_at) / 3600.0, "kills": m_kills, "damage": m_damage, "broken": w.broken_by_group.duplicate() if w != null else {}, "left": world.get("props").filter(func(x): return not x.broken).size() if w != null else 0, "windows": world.panes.filter(func(x): return x.broken).size(), "scores": scores.duplicate()})
		elif phase == Protocol.Phase.PLAYING and ended: ended = false; m_kills = 0; m_damage = 0.0; began_at = tick
var args := {}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	run.call_deferred()
func run() -> void:
	var sv := Watch.new(); get_root().add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.port = 24000 + randi() % 900; o.bot_skill = int(args.get("skill", "1")); o.bot_fill = int(args.get("size", "6")); o.score_limit = 50; o.time_limit_minutes = 15
	await sv.start(o); sv.set_physics_process(false); for i in 5: await physics_frame
	var took := PackedInt32Array(); var secs := int(args.get("secs", "600"))
	for i in secs * 60:
		var t := Time.get_ticks_usec(); sv._physics_process(1.0 / 60); took.append(Time.get_ticks_usec() - t); sv.look()
		if i % 600 == 0: await physics_frame
	took.sort(); var sum := 0
	for t in took: sum += t
	var rss := 0; for l in FileAccess.get_file_as_string("/proc/self/status").split("\n"): if l.begins_with("VmHWM"): rss = int(l.get_slice(":", 1).strip_edges().get_slice(" ", 0))
	var out := {"rows": sv.rows, "kills": sv.kills, "deaths": sv.deaths, "ticks": sv.alive_ticks, "dealt": sv.dealt, "causes": sv.causes, "guns": sv.gun_kills, "gun_ticks": sv.gun_ticks, "restarts": sv.restarts, "avg": sum / float(took.size()), "median": took[took.size() / 2], "p99": took[took.size() * 99 / 100], "p999": took[took.size() * 999 / 1000], "max": took[-1], "over8": took.size() - took.bsearch(8000), "n": took.size(), "memory": OS.get_static_memory_usage() / 1e6, "rss": rss}
	FileAccess.open(args.get("out", "/tmp/cmp.json"), FileAccess.WRITE).store_string(JSON.stringify(out)); print("done ", sv.rows.size(), " matches"); sv.stop(); quit()
