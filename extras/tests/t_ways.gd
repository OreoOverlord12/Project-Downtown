extends SceneTree
# Bots and the ways through what they (or others) broke: fences, shelves, sofas, tables. With the host's own code, and real legs.
class Walker extends BotBrain: ## only walks to one place, the way bots do
	var to := Vector3.INF
	func think() -> PlayerCmd:
		_cmd.move_x = 0; _cmd.move_y = 0; _cmd.buttons = 0
		if to == Vector3.INF: return _cmd
		var way := _walk_to(to, server.tick)
		if way != Vector3.ZERO: _yaw = atan2(-way.x, -way.z); _cmd.yaw_q = roundi(fposmod(_yaw, TAU) / TAU * 65536.0) & 0xFFFF; _cmd.move_y = 127
		return _cmd
var sv: GameServer; var w: SimWorld; var n := 0; var bad := 0; var port := 24000 + randi() % 700
func ok(what: String, good: bool, more := "") -> void: n += 1; bad += int(not good); print("  ok   " if good else "  FAIL ", what, "  ", more)
func _initialize() -> void: go.call_deferred()
func step(k: int) -> void: for i in k: sv._physics_process(1.0 / 60)
func new_server(resume := false) -> GameServer:
	port += 1; var s := GameServer.new(); get_root().add_child(s); var o := GameServer.Options.new(); o.local_only = true; o.port = port; o.bots = false; o.score_limit = 0; o.time_limit_minutes = 0; o.resume = resume; await s.start(o); s.set_physics_process(false); return s
func bot(id: int, team: int) -> GameServer.Player:
	var p := sv._add_bot(id, team, 0); p.brain = Walker.new(sv, p, 1); p.deployed = true; sv._spawn(p); p.protect_until = 0; return p
func put(p: GameServer.Player, at: Vector3) -> void: p.alive = true; p.health = 150; p.state.reset(at + Vector3(0, 0.03, 0), sv.def_of(p), p.team); p.state.pos = at + Vector3(0, 0.03, 0); p.state.vel = Vector3.ZERO; (p.brain as Walker)._path.clear(); (p.brain as Walker)._path_at = 0; (p.brain as Walker)._goal = Vector3.INF; (p.brain as Walker)._repath = 0
func flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()
## Walks there and says how many seconds it took, or -1. "near" gets how close they came to a spot on the way.
func walk(p: GameServer.Player, from: Vector3, to: Vector3, most: float, spot := Vector3.INF, near := [99.0]) -> float:
	put(p, from); (p.brain as Walker).to = to
	for k in int(most * 60.0):
		step(1); if spot != Vector3.INF: near[0] = minf(near[0], flat(p.state.pos, spot))
		if flat(p.state.pos, to) < 0.75 and absf(p.state.pos.y - to.y) < 1.0: (p.brain as Walker).to = Vector3.INF; return k / 60.0
	(p.brain as Walker).to = Vector3.INF; return -1.0
func smash(p: SimWorld.Prop, by: GameServer.Player) -> void: sv.wreck.hit(p, 1e6, Breakable.Cause.BLAST, Vector3.FORWARD, by)
func length(way: PackedVector3Array) -> float: return BotNav._length(way)
func fresh() -> void: sv._new_match(); step(2)
func go() -> void:
	sv = await new_server(); for i in 6: await physics_frame
	step(30); w = sv.world; var red := bot(1, 0); var blue := bot(2, 1); put(blue, Vector3(0, 0.1, 0)); fresh()
	print("inside a store"); var bin: SimWorld.Prop = w.props.filter(func(p): return p.def.name == "record_bin")[1]; var a := sv.nav.closest(0, bin.place * Vector3(0, 0.1, -1.0)); var b := sv.nav.closest(0, bin.place * Vector3(0, 0.1, 1.0))
	var before := length(sv.nav.path(0, a, b)); var slow := walk(red, a, b, 20.0); smash(bin, red); step(3); var after := length(sv.nav.path(0, a, b)); var near := [99.0]; var fast := walk(red, a, b, 20.0, bin.middle, near)
	ok("a bot takes the way through a broken record bin", after < before - 1.9 and fast > 0.0 and fast < slow and near[0] < 0.4, "%.1f m, %.1f s instead of %.1f m, %.1f s" % [after, fast, before, slow]); fresh(); ok("in a new match it stands again, and they walk around it", sv.nav.open_ways() == 0 and absf(length(sv.nav.path(0, a, b)) - before) < 0.1)
	print("every single way that opens"); var opened := {}; var stuck: Array[String] = []; var ways := 0
	for p in w.props:
		if p.stands_on > 0: continue
		smash(p, red); step(2)
		for team in 2:
			for gap: PackedVector3Array in sv.nav._gaps[team]:
				if team == 1 and gap in sv.nav._gaps[0]: continue
				ways += 1; opened[p.def.name] = opened.get(p.def.name, 0) + 1; var who := red if team == 0 else blue
				for k in 2: if walk(who, gap[k], gap[1 - k], 4.0) < 0.0: stuck.append("%s %d %s -> %s, got to %s" % [p.def.name, p.id, gap[k], gap[1 - k], who.state.pos])
		if p.broken: w.set_prop(p, false); for id in p.carries: w.set_prop(w.get_prop(id), false)
		sv.nav.close_up()
	ok("somebody can really walk every one of them, both ways", stuck.is_empty() and ways > 50, "%d ways: %s %s" % [ways, opened, stuck.slice(0, 5)])
	ok("lamps, bins, signs and chairs open nothing", not ["street_lamp", "floor_lamp", "trash_can", "bin_", "stop_sign", "pole_sign", "chair", "stool", "plant"].any(func(k): return opened.has(k))); fresh()
	print("a row of things"); var row := w.props.filter(func(p): return p.def.name == "gondola"); var first: SimWorld.Prop = null; var second: SimWorld.Prop = null
	for x in row: for y in row: if x != y and first == null and absf((x.to_local * y.middle).x) < 0.3 and x.middle.distance_to(y.middle) < 1.4: first = x; second = y
	if first == null: print("       (no two shelves stand back to back)")
	else:
		var p := first.place * Vector3(0, 0.1, -1.2); smash(first, red); step(2); var one := sv.nav.open_ways(); smash(second, red); step(2); ok("two shelves back to back: only when both are gone", sv.nav.open_ways() > one, "%d, then %d %s" % [one, sv.nav.open_ways(), p]); fresh()
	for p in w.props: if p.stands_on == 0 and p.middle.x > -4.0 and p.middle.x < 10.0 and p.middle.z > 8.0 and p.middle.z < 20.0: smash(p, red) # the whole market
	var t := 0; var worst := 0
	for k in 60: var q := Time.get_ticks_usec(); sv.nav.update(); q = Time.get_ticks_usec() - q; t += q; worst = maxi(worst, q)
	var many := 0; for k in 30:
		var from := sv.nav.closest(0, Vector3(randf_range(-3, 9), 0.2, randf_range(9, 19))); var to := sv.nav.closest(0, Vector3(randf_range(-3, 9), 0.2, randf_range(9, 19))); if from.distance_to(to) > 3.0: many += int(walk(red, from, to, 15.0) < 0.0)
	ok("a store in pieces: nobody gets stuck on 30 walks", many == 0, "%d ways, looking for them took %d us at worst in one tick" % [sv.nav.open_ways() / 2, worst]); fresh()
	print("while somebody is on the way"); var fence: SimWorld.Prop; var most := 0.0
	for p in w.props: # the one that saves the most
		if p.def.name != "fence": continue
		var x := sv.nav.closest(0, p.place * Vector3(0, 0.1, -3.0)); var y := sv.nav.closest(0, p.place * Vector3(0, 0.1, 3.0)); var d := length(sv.nav.path(0, x, y)); smash(p, red); step(2); d -= length(sv.nav.path(0, x, y)); w.set_prop(p, false); sv.nav.close_up(); if d > most: most = d; fence = p
	a = sv.nav.closest(0, fence.place * Vector3(0, 0.1, -3.0)); b = sv.nav.closest(0, fence.place * Vector3(0, 0.1, 3.0)); var long := walk(red, a, b, 60.0); put(red, a); (red.brain as Walker).to = b; step(20); smash(fence, red); var took := -1.0
	for k in 3600: step(1); if flat(red.state.pos, b) < 0.75: took = (k + 20) / 60.0; break
	(red.brain as Walker).to = Vector3.INF; ok("a fence goes down while a bot walks around it: it turns back and goes through", took > 0.0 and took < long - 0.5, "%.1f s instead of %.1f s" % [took, long]); fresh()
	print("after the host changed"); var broke := 0
	for i in w.props.size(): if i % 3 == 0 and w.props[i].stands_on == 0: smash(w.props[i], red); broke += 1
	step(w.props.size()); var here := sv.nav.open_ways(); var baton := Baton.from_bytes(sv._make_baton().to_bytes()); var next := await new_server(true); next._take_baton(baton); var kept := sv
	for i in 6: await physics_frame
	for i in w.props.size() + 60: next.nav.update()
	ok("the next host knows the same ways", next.nav.open_ways() == here and here > 10, "%d and %d, %d things broken" % [here, next.nav.open_ways(), broke]); next.stop(); next.queue_free(); sv = kept; fresh(); ok("and a new match closes all of them", sv.nav.open_ways() == 0)
	print("%d checks, %d failed" % [n, bad]); sv.stop(); quit(bad)
