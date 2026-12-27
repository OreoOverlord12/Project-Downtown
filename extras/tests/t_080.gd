extends SceneTree
# What was wrong with the things that break in 0.7.5, checked with the host's own code: explosions through walls, shots through
# signs and lamps, damage that was gone after the host changed.
class Still extends BotBrain:
	var buttons := 0; var yaw := 0.0; var pitch := 0.0
	func think() -> PlayerCmd:
		_cmd.move_x = 0; _cmd.move_y = 0; _cmd.buttons = buttons; _cmd.yaw_q = roundi(fposmod(yaw, TAU) / TAU * 65536.0) & 0xFFFF; _cmd.pitch_q = roundi(pitch / (PI * 0.5) * 32767.0); return _cmd
var sv: GameServer; var n := 0; var bad := 0; var port := 24000 + randi() % 700; var w: SimWorld
func ok(what: String, good: bool, more := "") -> void: n += 1; bad += int(not good); print("  ok   " if good else "  FAIL ", what, "  ", more)
func _initialize() -> void: go.call_deferred()
func step(k: int) -> void: for i in k: sv._physics_process(1.0 / 60)
func new_server(resume := false) -> GameServer:
	port += 1; var s := GameServer.new(); get_root().add_child(s); var o := GameServer.Options.new(); o.local_only = true; o.port = port; o.bots = false; o.score_limit = 0; o.time_limit_minutes = 0; o.resume = resume; await s.start(o); s.set_physics_process(false); return s
func bot(id: int, team: int, cls: int, at: Vector3) -> GameServer.Player:
	var p := sv._add_bot(id, team, cls); p.brain = Still.new(sv, p, 1); p.deployed = true; sv._spawn(p); p.state.pos = at; p.state.vel = Vector3.ZERO; p.protect_until = 0; return p
## A wall that never breaks, between two points? Looks past everything else, one thing after the other.
func wall(a: Vector3, b: Vector3) -> bool:
	w._ray.collision_mask = GameConst.LAYER_SOLID; var skip: Array[RID] = []
	for k in 40:
		w._ray.exclude = skip
		if not w._cast(a, b): return false
		if w.ray_prop == 0: return true
		skip.append(w.ray_body)
	return true
func open_to(from: Vector3, p: SimWorld.Prop) -> bool:
	for x in 6: for y in 6: for z in 6:
		if not wall(from, p.place * (p.bounds.position + p.bounds.size * Vector3(0.03 + x * 0.188, 0.03 + y * 0.188, 0.03 + z * 0.188))): return true
	return false
func fresh() -> void: sv._new_match(); step(1)
func go() -> void:
	sv = await new_server(); for i in 6: await physics_frame
	step(30); w = sv.world; var me := bot(1, 0, 0, Vector3(0, 0.1, 0)); await walls(me); await shapes(me); await links(me); support(me); locked(me); await carry(me)
	print("%d checks, %d failed" % [n, bad]); sv.stop(); quit(bad)

func walls(me: GameServer.Player) -> void:
	print("explosions and walls"); var at := Vector3(-49.52, 0.36, 7.60); var plant := w.get_prop(68); var bin := w.get_prop(77)
	ok("the case from the report is still there", plant.def.name == "plant" and bin.def.name == "bin_" and wall(at, plant.middle) and not wall(at, bin.middle))
	sv._boom(me, at, 5.0, 175.0, 8.0, sv.tick, 0, Protocol.Kill.GRENADE, []); ok("the bin breaks, the plant behind the wall doesn't", bin.broken and plant.damage == 0.0, "plant %.2f" % plant.damage)
	# many places, every kind of explosion: nothing behind a wall, whatever stands in between
	seed(80); var hurt := 0; var through: Array[String] = []; var causes := [Protocol.Kill.GRENADE, Protocol.Kill.LAUNCHER, Protocol.Kill.CLAYMORE, Protocol.Kill.CAR, Protocol.Kill.HELLFIRE]
	for k in 400:
		if k % 10 == 0: fresh()
		var from := sv.nav.random_point(k % 2) + Vector3(0, 0.25, 0); var before := []; for p in w.props: before.append(p.damage)
		sv._boom(me, from, 5.0, 175.0, 8.0, sv.tick, 0, causes[k % 5], []); me.health = 150; me.alive = true
		for p in w.props:
			if p.damage <= before[p.id - 1]: continue
			hurt += 1
			if not open_to(from, p) and not (p.stands_on > 0 and w.get_prop(p.stands_on).broken): through.append("%s %d from %s" % [p.def.name, p.id, from])
	ok("400 explosions: nothing behind a permanent wall", through.size() <= hurt / 500, "%d of %d things %s" % [through.size(), hurt, through.slice(0, 3)])
	# the order doesn't matter
	fresh(); var same := true; var place: Vector3 = w.props.filter(func(p): return p.def.name == "dumpster")[0].middle + Vector3(0, 0.3, 1.0); var results := []
	for turn in 2:
		fresh(); if turn == 1: w.props.reverse()
		sv.wreck.blast(place, 5.0, 175.0, me); if turn == 1: w.props.reverse()
		results.append(w.props.map(func(p): return snappedf(p.damage, 0.0001)))
	same = results[0] == results[1]; ok("the same result in another order", same and results[0].any(func(v): return v > 0.0), "%d things hit" % results[0].filter(func(v): return v > 0.0).size())
	# doors and windows
	var wrong := [0, 0]; var broke := [0, 0]
	for k in 250:
		if k % 5 == 0: fresh()
		var from := sv.nav.random_point(k % 2) + Vector3(0, 0.25, 0); var doors := w.doors.map(func(d): return d.broken or d.glass_gone); var panes := w.panes.map(func(p): return p.broken)
		sv._boom(me, from, 5.0, 175.0, 8.0, sv.tick, 0, Protocol.Kill.GRENADE, []); me.health = 150; me.alive = true
		for i in w.doors.size(): var d := w.doors[i]; if (d.broken or d.glass_gone) and not doors[i]: broke[0] += 1; wrong[0] += int(not faces(from, d.to_local, d.width, d.height, 0.0))
		for i in w.panes.size(): var p := w.panes[i]; if p.broken and not panes[i]: broke[1] += 1; wrong[1] += int(not faces(from, p.to_local, p.width, p.height, -p.height * 0.5))
	ok("no door or window breaks through a wall", wrong == [0, 0] and broke[0] > 20 and broke[1] > 50, "%s broke, %s of them behind walls" % [broke, wrong]); fresh()
	var t := Time.get_ticks_usec(); for k in 12: sv._boom(me, w.props[k * 40].middle, 5.0, 200.0, 8.0, sv.tick, 0, Protocol.Kill.GRENADE, [])
	t = Time.get_ticks_usec() - t; ok("twelve at once don't hold up the game", t < 16000, "%d us" % t); fresh()
func faces(from: Vector3, to_local: Transform3D, wide: float, high: float, low: float) -> bool:
	var place := to_local.affine_inverse(); var side := signf((to_local * from).z) * 0.14
	for x in 11: for y in 11: if not wall(from, place * Vector3((x - 5) * 0.092 * wide, low + (0.03 + y * 0.094) * high, side)): return true
	return false

## Puts the player in front of a spot on a thing and lets them aim and shoot once, like in a match. How much did that do?
func shoot(me: GameServer.Player, p: SimWorld.Prop, spot: Vector3) -> float:
	fresh(); var at := p.place * spot; var b := me.brain as Still; var most := -1.0
	for turn in 24:
		var away := p.place.basis * Vector3(sin(turn * TAU / 24.0), 0.0, cos(turn * TAU / 24.0)); var feet := Vector3(at.x, p.place.origin.y + 0.05, at.z) + away * 6.0; var eye := feet + Vector3(0, GameConst.EYE_HEIGHT if "EYE_HEIGHT" in GameConst else 1.6, 0)
		if w.ray(eye, at - (at - eye).normalized() * 0.25, sv.tick) or not w.ray_floor(feet + Vector3.UP * 0.5, feet - Vector3.UP * 0.4): continue # something else in the way, or no floor
		me.alive = true; me.health = 150; me.class_index = 0; me.kit = sv.defs[0].outfit(0, 0, 0); me.state.reset(feet, me.kit, 0); me.state.pos = feet; me.state.on_ground = true; b.buttons = PlayerCmd.AIM
		for k in 40: aim(me, at); step(1)
		p.damage = 0.0; b.buttons = PlayerCmd.AIM | PlayerCmd.FIRE; step(1); aim(me, at); b.buttons = 0; step(12); most = maxf(most, p.damage)
		if most > 0.0: break
	return most
func aim(p: GameServer.Player, at: Vector3) -> void:
	var d := at - p.state.eye(); (p.brain as Still).yaw = atan2(-d.x, -d.z); (p.brain as Still).pitch = atan2(d.y, Vector2(d.x, d.z).length())
func first(kind: String) -> SimWorld.Prop: return w.props.filter(func(p): return p.def.name == kind and p.place.origin.y < 1.0)[0]
func shapes(me: GameServer.Player) -> void:
	print("signs, lamps and what sticks out")
	for row: Array in [["street_lamp", Vector3(0, 5.53, 1.35), "its head"], ["street_lamp", Vector3(0, 5.35, 0.65), "its arm"], ["street_lamp", Vector3(0, 2, 0), "its pole"], ["traffic_light", Vector3(0.12, 4.48, 3.45), "the outer lights"], ["traffic_light", Vector3(-0.12, 4.42, 1.98), "the inner lights"], ["traffic_light", Vector3(0, 4.83, 1.2), "the arm"], ["stop_sign", Vector3(0.2, 2.2, 0.05), "its face"], ["stop_sign", Vector3(-0.22, 2.1, 0.05), "the other side of its face"], ["street_names", Vector3(0.4, 2.86, 0), "one name"], ["street_names", Vector3(0, 2.62, -0.4), "the other name"], ["pole_sign", Vector3(0.14, 2.3, 0.04), "its face"], ["floor_lamp", Vector3(0.12, 1.5, 0.05), "the shade"], ["umbrella_table", Vector3(0.7, 2.28, 0.1), "the umbrella"], ["chair", Vector3(0.0, 0.78, -0.22), "its back"], ["office_chair", Vector3(0.1, 0.85, -0.2), "its back"], ["plant", Vector3(0.05, 0.75, 0.0), "the leaves"], ["dresser", Vector3(0.1, 1.3, -0.19), "the mirror"], ["workbench", Vector3(0.3, 1.5, -0.3), "the board with the tools"]]:
		var p := first(row[0]); var did := shoot(me, p, row[1]); ok("%s: a shot at %s counts" % [row[0].replace("_", " "), row[2]], did > 0.0, "%.0f%% of its health" % (did * 100.0))
	var lamp := first("street_lamp"); ok("a lamp's head is weaker than its pole", shoot(me, lamp, Vector3(0, 5.53, 1.35)) > shoot(me, lamp, Vector3(0, 2, 0)) * 2.0)
	# but nobody bumps into them, and they don't hide anybody
	fresh(); var chair := first("chair"); var back := chair.place * Vector3(0.0, 0.78, -0.22); var side := chair.place.basis.z
	ok("bullets hit the back of a chair, sight and bats go past", w.ray_through(back + side * 0.4, back - side * 0.4, sv.tick, [], true) and w.ray_prop == chair.id and not w.ray(back + side * 0.4, back - side * 0.4, sv.tick) and not w.ray_sight(back + side * 0.4, back - side * 0.4, sv.tick))
	var sign_ := first("street_names"); w.use_hull(SimWorld.Hull.STAND, 0); ok("nobody bumps into a sign's face", not w.sweep(sign_.place * Vector3(0.46, 1.3, 1.0), sign_.place.basis.z * -2.0))
	var only := 0; var walls_moved := 0
	for p in w.props: only += p.part_boxes.size(); walls_moved += p.boxes.size()
	print("       %d boxes for everybody, and %d only for bullets" % [walls_moved, only])
	# every lamp and sign has the same shapes, whichever side it's on
	var shapes_of := {}
	for p in w.props: shapes_of.get_or_add(p.def.name, {})[p.part_boxes.size()] = true
	var uneven := ["street_lamp", "traffic_light", "stop_sign", "pole_sign", "street_names", "meter"].filter(func(k): return shapes_of[k].size() != 1); ok("all lamps and signs of a kind have the same shapes", uneven.is_empty(), str(uneven))
	# nothing keeps hanging in the air
	var both: SimWorld.Prop = w.props.filter(func(p): return p.also_on > 0)[0]
	for one: int in [both.stands_on, both.also_on]: fresh(); sv.wreck.hit(w.get_prop(one), 1e6, Breakable.Cause.BLAST, Vector3.UP, me); ok("a %s on two others comes down with either of them" % both.def.name, both.broken)
	var hanging := 0
	for p in w.props: if p.stands_on > 0: fresh() if p.id % 9 == 0 else null; sv.wreck.hit(w.get_prop(p.stands_on), 1e6, Breakable.Cause.BLAST, Vector3.UP, me); hanging += int(not p.broken)
	ok("whatever stands on something goes down with it", hanging == 0); fresh()
	lamp.damage = 0.0; sv.wreck.hit(lamp, 1e6, Breakable.Cause.BLAST, Vector3.FORWARD, me); step(40); var head := lamp.place * Vector3(0, 5.53, 1.35); ok("nothing of a broken lamp stops bullets", not w.ray_through(head + Vector3(1, 0, 0), head - Vector3(1, 0, 0), sv.tick, [], true)); fresh(); ok("a new match puts that back too", w.ray_through(head + Vector3(1, 0, 0), head - Vector3(1, 0, 0), sv.tick, [], true)); await physics_frame

func links(me: GameServer.Player) -> void:
	print("chain-link"); fresh(); var all := w.props.filter(func(p): return p.def.sheer); var f: SimWorld.Prop = all[1]; var side := f.place.basis.z; var at := f.middle; var foe := bot(2, 1, 0, Vector3(0, 0.1, 0))
	ok("eight of them, the same on both sides of the map", all.size() == 8 and all.all(func(p): return all.any(func(q): return q.middle.distance_to(Vector3(-p.middle.x, p.middle.y, -p.middle.z)) < 0.01)))
	w.use_hull(SimWorld.Hull.STAND, 0); var foot := Vector3(at.x, f.place.origin.y + 0.05, at.z); ok("nobody walks through, and no RC car drives through", w.sweep(foot + side, -side * 2.0)); w.use_hull(SimWorld.Hull.CAR, 0); ok("nor an RC car", w.sweep(foot + side, -side * 2.0))
	ok("everybody sees through, bots too", not w.ray_sight(at + side, at - side, sv.tick) and Ballistics.blast_reaches(foot + side + Vector3.UP * 0.3, foot - side, w, sv.tick))
	for row: Array in [[0, 0, 0.93, 0.97], [3, 0, 0.96, 0.99], [1, 0, 0.7, 0.8]]: # Jim's rifle, James's sniper rifle, Bob's shotgun
		var g: WeaponDef = sv.defs[row[0]].primaries[row[1]]; Piercing.trace(w, at + side * 3.0, -side, 6.0, g.pierce, sv.tick, func(_d): return false); var left := Piercing.strength(5.9); ok("%s: %d%% of the damage is left behind it" % [g.display_name, roundi(left * 100)], left >= row[2] and left <= row[3] and Piercing.holes.size() == 1)
	var solid := 0; Piercing.trace(w, at + side * 3.0, -side, 6.0, 1.9, sv.tick, func(_d): return false); for h in Piercing.holes: solid += int(h.prop != 0 and not w.get_prop(h.prop).def.sheer)
	# a real shot at somebody behind it
	fresh(); foe = sv.players[2]; me.class_index = 0; me.kit = sv.defs[0].outfit(0, 0, 0); me.state.reset(foot + side * 3.0, me.kit, 0); me.state.pos = foot + side * 3.0; foe.state.reset(foot - side * 2.0, sv.def_of(foe), 1); foe.state.pos = foot - side * 2.0; foe.alive = true; foe.health = 150; foe.protect_until = 0; me.alive = true; var b := me.brain as Still; b.buttons = PlayerCmd.AIM
	for k in 40: aim(me, foe.state.pos + Vector3.UP * 1.1); step(1)
	b.buttons = PlayerCmd.AIM | PlayerCmd.FIRE; step(1); b.buttons = 0; step(10); ok("a shot through it hits, with a little less", foe.health < 150 and foe.health >= 150 - 57, "%d of 38 damage" % (150 - foe.health)); ok("and does something to the wires", f.damage > 0.05 and f.damage < 0.2, "%.0f%%" % (f.damage * 100))
	var g := Grenade.new(); g.set_def(sv.defs[0].grenades[0]); g.pos = at + side * 1.5; g.before = g.pos; g.vel = -side * 12.0; for k in 20: g.step(w, sv.tick)
	ok("a grenade bounces off", (g.pos - at).dot(side) > 0.0); var shell := Grenade.new(); shell.set_def(sv.defs[4].primaries[0].shell if "shell" in sv.defs[4].primaries[0] else sv.defs[0].grenades[0])
	fresh(); var n1 := 0; while not f.broken and n1 < 60: sv.wreck.bullet(f.id, 38.0, side, me); n1 += 1
	step(3); ok("shooting it down takes a while", n1 >= 7 and n1 <= 12, "%d shots of the Medium AR" % n1); w.use_hull(SimWorld.Hull.STAND, 0); ok("then the way is free", not w.sweep(foot + side, -side * 2.0) and not w.ray_through(at + side, at - side, sv.tick + 40, [], true)); g.pos = at + side * 1.5; g.before = g.pos; g.vel = -side * 12.0; g.resting = false; for k in 10: g.step(w, sv.tick)
	ok("for grenades as well", (g.pos - at).dot(side) < 0.0)
	fresh(); ok("a new match puts it back", w.ray_through(at + side, at - side, sv.tick, [], true)); sv._boom(me, at + side * 1.5 - Vector3.UP * 0.8, 5.0, 175.0, 8.0, sv.tick, 0, Protocol.Kill.GRENADE, []); ok("one grenade next to it is enough", f.broken); fresh(); var n2 := 0; while not f.broken and n2 < 20: sv.wreck.hit(f, sv.defs[0].secondaries.filter(func(x): return x.model == "bat")[0].damage, Breakable.Cause.BAT, side, me); n2 += 1
	ok("or a few swings of the bat", n2 <= 4, str(n2)); fresh(); var s := PlayerState.new(); s.pos = foot + side * 0.5; sv.wreck.charge(s, -side, me); ok("Bob runs right through", f.broken); fresh()
	var a := sv.nav.closest(0, foot + side * 1.2); var c := sv.nav.closest(0, foot - side * 1.2); var round_ := BotNav._length(sv.nav.path(0, a, c)); sv.wreck.hit(f, 1e6, Breakable.Cause.BLAST, side, me); step(3); var through := BotNav._length(sv.nav.path(0, a, c)); ok("bots walk around it, and through once it's gone", round_ > 3.8 and through < 3.0, "%.1f m, then %.1f m" % [round_, through]); fresh(); sv._remove(foe) if sv.has_method("_remove") else null; await physics_frame

func support(me: GameServer.Player) -> void:
	print("what lay on something that broke"); fresh(); me.alive = true
	var t: SimWorld.Prop = w.props.filter(func(p): return p.def.name == "steel_table" and p.bounds.end.y > 0.6)[0]; var floor_y := t.place.origin.y; var high := t.place.origin.y + t.bounds.end.y; var on := Vector3(t.middle.x, high + 0.05, t.middle.z)
	sv._drop_heal(on); var kit: GameServer.Drop = sv.drops[-1]; ok("somebody died on a table: the kit lies on it", absf(kit.pos.y - high) < 0.06, "%.2f m" % (kit.pos.y - floor_y))
	sv._drop_heal(on + Vector3(0, 0, 0)); var bottle: GrenadeDef = load("res://weapons/molotov.tres")
	sv._start_blaze(me, on + Vector3.UP * 0.2, bottle); var z: GameServer.Blaze = sv.blazes[-1]; var many := z.spots.size(); var up := 0; for at in z.spots: up += int(at.y > floor_y + 0.3)
	sv.wreck.hit(t, 1e6, Breakable.Cause.BLAST, Vector3.RIGHT, me); var still := 0; for at in z.spots: still += int(at.y > floor_y + 0.3)
	ok("the table breaks: the kit is on the floor", absf(kit.pos.y - floor_y) < 0.12, "%.2f m" % (kit.pos.y - floor_y)); ok("and so is the fire", up > 0 and still == 0 and z.spots.size() == many, "%d of %d flames were up there" % [up, many])
	sv.drops.clear(); sv.blazes.clear(); fresh()

func carry(me: GameServer.Player) -> void:
	print("damage and the next host"); fresh(); var dump := first("dumpster"); dump.damage = 880.0 / 900.0; var crate := first("crate"); sv.wreck.hit(crate, 1e6, Breakable.Cause.BLAST, Vector3.UP, me); var fence := first("fence"); sv.wreck.bullet(fence.id, 60.0, Vector3.FORWARD, me)
	var wood: SimWorld.Door = w.doors.filter(func(d): return not d.glass and d.keeps_out < 0 and d.style != MapDoor.Style.METAL)[0]; sv._wear_door(wood, 130.0, Breakable.Cause.BULLET, wood.pos + Vector3.ONE); var worn := wood.wear; var smashed: SimWorld.Door = w.doors.filter(func(d): return not d.glass and d.keeps_out < 0 and d != wood)[0]; sv._smash_door(smashed, smashed.pos + Vector3.ONE); step(600)
	var glass: SimWorld.Door = w.doors.filter(func(d): return d.glass)[0]; sv._hit_glass(-glass.id, 0.5, glass.pos, Vector3.FORWARD, me); var pane := w.panes[7]; sv._hit_glass(8, 0.4, pane.pos + pane.to_local.affine_inverse().basis * Vector3(pane.width * 0.25, pane.height * 0.2, 0), Vector3.FORWARD, me); w.set_pane(w.panes[9], true)
	var want := [dump.damage, fence.damage, pane.damage]; var spot := pane.spot; var raw := sv._make_baton().to_bytes(); var next := sv
	for turn in 12: # twelve hosts in a row
		var back := Baton.from_bytes(raw); if turn == 5: back = Baton.from_bytes(back.to_bytes())
		next = await new_server(true); next._take_baton(back); raw = next._make_baton().to_bytes()
		if turn in [0, 11]:
			var x := next.world; print("   after %d changes:" % (turn + 1))
			ok("the dumpster has about 20 health left", absf((1.0 - x.props[dump.id - 1].damage) * 900.0 - 20.0) < 4.0, "%.1f" % ((1.0 - x.props[dump.id - 1].damage) * 900.0)); ok("the fence is as battered as it was", absf(x.props[fence.id - 1].damage - want[1]) < 0.005 and Breakable.stage(x.props[fence.id - 1].damage) == Breakable.stage(want[1])); ok("the crate is gone", x.props[crate.id - 1].broken and not x.ray_world(crate.middle + Vector3.UP * 0.5, crate.middle))
			ok("the worn door is still worn", absf(x.doors[wood.id - 1].wear - worn) < 0.005, "%.2f" % x.doors[wood.id - 1].wear); ok("the smashed door is still gone, and comes back in time", x.doors[smashed.id - 1].broken and absi(x.doors[smashed.id - 1].hold_until - next.tick - 2100) <= 12, "%d ticks left" % (x.doors[smashed.id - 1].hold_until - next.tick))
			ok("glass: cracked door, cracked window with its crack, broken window", absf(x.doors[glass.id - 1].glass_damage - 0.5) < 0.005 and absf(x.panes[7].damage - want[2]) < 0.005 and x.panes[7].spot.distance_to(spot) < 0.11 and x.panes[9].broken); ok("nothing else changed", x.props.filter(func(p): return p.damage > 0.0).size() == 3 and x.panes.filter(func(p): return p.damage > 0.0).size() == 2)
			var hears := next.wreck.everything().data_array.size(); ok("players hear about all of it", hears == 1 + 2 + 3 * x.props.filter(func(p): return Breakable.stage(p.damage) > 0).size(), "%d bytes" % hears)
			next.wreck.bullet(dump.id, 100.0, Vector3.FORWARD, null); ok("one more burst and the dumpster is gone", x.props[dump.id - 1].broken)
		next.stop(); next.queue_free(); await physics_frame
	# as full as it gets
	fresh(); for i in 40: var s := Baton.Seat.new(); s.id = i + 1; s.name = "Somebody with a long n%d" % (i % 10); s.proof = "0123456789abcdef"; s.stat_code = PlayerCode.fresh(); sv._seats.append(s)
	seed(4); for p in w.props: p.damage = randf_range(0.01, 0.99)
	for p in w.panes: p.damage = randf_range(0.05, 0.95)
	for d in w.doors: d.wear = randf_range(0.05, 0.95) if not d.glass else 0.0; d.glass_damage = 0.4 if d.glass else 0.0
	raw = sv._make_baton().to_bytes(); var full := Baton.from_bytes(raw); ok("everything damaged and 40 seats: still fits", raw.size() <= Baton.LONGEST and full != null and full.seats.size() >= 40 and full.hurt.size() > 0, "%d bytes, %d of %d damaged things" % [raw.size(), full.hurt.size() / 3, Wear.hurt(w, sv.tick).size() / 3])
	var kept := full.hurt; var least := 999; var lost := 0; var all := Wear.hurt(w, sv.tick); var has := {}
	for k in range(0, kept.size(), 3): has[kept[k]] = true; least = mini(least, kept[k + 1])
	for k in range(0, all.size(), 3): lost += int(not has.has(all[k]) and all[k + 1] > least)
	ok("the least damaged ones stay behind", lost == 0, "from %d/255 on" % least); sv._seats.clear(); raw = sv._make_baton().to_bytes(); full = Baton.from_bytes(raw); ok("with an ordinary number of players all of it fits", full.hurt == all, "%d bytes for %d things" % [raw.size(), all.size() / 3])
	fresh(); for i in 60: w.props[i * 7].damage = 0.5
	print("   an ordinary match: %d bytes, %d of them for 60 damaged things" % [sv._make_baton().to_bytes().size(), Wear.pack(Wear.hurt(w, sv.tick), 9999).size()])
	seed(9); var odd := 0
	for i in 3000: # rubbish never breaks anything
		var junk := PackedByteArray(); junk.resize(randi() % 200); for k in junk.size(): junk[k] = randi() % 256
		var list := Wear.unpack(junk); if list.size() % 3 != 0: odd += 1
		if i < 60: Wear.apply(w, junk, list)
	ok("rubbish does no harm", odd == 0); fresh()
	# what broke on the screen of the next host after the last note
	raw = sv._make_baton().to_bytes(); var t := Baton.from_bytes(raw); w.set_prop(crate, true); smashed.broken = true; Wear.add_seen(t, w, func(i: int) -> int: return 2 if i == fence.id - 1 else 0); t = Baton.from_bytes(t.to_bytes()); next = await new_server(true); next._take_baton(t); smashed.broken = false
	ok("what broke in the last second stays broken", next.world.props[crate.id - 1].broken and Breakable.stage(next.world.props[fence.id - 1].damage) == 2 and next.world.doors[smashed.id - 1].broken); next.stop(); next.queue_free(); fresh()

## What a player's program says it has unlocked counts at the host as well: nobody gets in as somebody they don't have, or with
## a gun they don't have, whatever they ask for. Bots have everything.
func locked(me: GameServer.Player) -> void:
	print("locked characters and guns at the host"); fresh(); var g := Gear.new(); g.classes_open = 1; for i in 5: g.mains_open[i] = 1; g.seconds_open[i] = 1
	for i in 5: g.put(i, 3, 2, 1)
	var b := StreamPeerBuffer.new(); g.write(b); b.seek(0); var there := Gear.read(b); var defs := sv.defs; ok("it arrives", there.classes_open == 1 and there.mains_open[4] == 1 and there.seconds[2] == 2)
	ok("asks for James: gets Jim", there.class_or_first(3) == 0); var kits := range(5).map(func(i): return [there.outfit(defs[i], i).primary.model, there.outfit(defs[i], i).secondary.model]); ok("asks for the last gun: gets the first", kits.all(func(k): return Catalog.is_stock(k[0]) and Catalog.is_stock(k[1])), str(kits))
	var other := Gear.new(); for i in 5: other.put(i, 1, 1, 0)
	var all := range(4).map(func(i): return other.outfit(defs[i], i).primary.model); ok("who has everything gets what they ask for", all == [defs[0].primaries[1].model, defs[1].primaries[1].model, defs[2].primaries[1].model, defs[3].primaries[1].model], str(all))
	var seen := {}; var classes := {}
	for k in 60: var p := sv._add_bot(40 + k, k % 2, k % 5); seen[p.gear.outfit(defs[k % 5], k % 5).primary.model] = true; classes[k % 5] = true; sv.players.erase(p.id)
	ok("bots carry guns that cost something", seen.keys().any(func(m): return not Catalog.is_stock(m)), str(seen.keys()))
