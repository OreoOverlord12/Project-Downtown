extends SceneTree
# Things that break, and bullets that go through them: everything that was promised for 0.7.5, checked with the host's own code.
class Still extends BotBrain:
	var buttons := 0; var yaw := 0.0; var pitch := 0.0; var my := 0; var mx := 0
	func think() -> PlayerCmd:
		_cmd.move_x = mx; _cmd.move_y = my; _cmd.buttons = buttons; _cmd.yaw_q = roundi(fposmod(yaw, TAU) / TAU * 65536.0) & 0xFFFF; _cmd.pitch_q = roundi(pitch / TAU * 65536.0); return _cmd
var sv: GameServer; var n := 0; var bad := 0
func ok(what: String, good: bool, more := "") -> void: n += 1; bad += int(not good); print("  ok   " if good else "  FAIL ", what, " ", more)
func _initialize() -> void: go.call_deferred()
func step(k: int) -> void: for i in k: sv._physics_process(1.0 / 60)
func bot(id: int, team: int, cls: int, at: Vector3) -> GameServer.Player:
	var p := sv._add_bot(id, team, cls); p.brain = Still.new(sv, p, 1); p.deployed = true; sv._spawn(p); p.state.pos = at; p.state.vel = Vector3.ZERO; p.protect_until = 0; return p
func aim(p: GameServer.Player, at: Vector3) -> void:
	var d := at - p.state.eye(); (p.brain as Still).yaw = atan2(-d.x, -d.z); (p.brain as Still).pitch = atan2(d.y, Vector2(d.x, d.z).length())
func some(kind: String, low := true) -> SimWorld.Prop:
	for p in sv.world.props: if p.def.name == kind and not p.broken and (not low or p.place.origin.y < 1.0): return p
	return null
func go() -> void:
	sv = GameServer.new(); get_root().add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.port = 24000 + randi() % 700; o.bots = false; o.score_limit = 0; o.time_limit_minutes = 0; await sv.start(o); sv.set_physics_process(false); for i in 6: await physics_frame
	step(30); var w := sv.world; print(w.props.size(), " things")
	ok("every thing has a kind of its own in the list", w.props.all(func(p): return Breakable.KINDS.has(p.def.name)))
	ok("and something to hit", w.props.all(func(p): return (not p.boxes.is_empty() and p.body.is_valid()) or (p.def.sheer and p.parts.is_valid() and p.clip.is_valid())))
	# --- damage adds up
	var a := bot(1, 0, 0, Vector3(0, 0.2, 0)); var b := bot(2, 1, 0, Vector3(0, 0.2, 3)); var f := some("fence"); var need := ceili(f.def.health / 38.0); var hits := 0
	while not f.broken and hits < 50: sv.wreck.bullet(f.id, 38.0, Vector3.FORWARD, a if hits % 2 else b); hits += 1
	ok("two people on one fence: their damage adds up", hits == need, "%d shots, %d expected" % [hits, need]); var count: int = sv.wreck.broken_by_group.get("fences", 0); sv.wreck.bullet(f.id, 500.0, Vector3.FORWARD, a); ok("it can't break twice", sv.wreck.broken_by_group.get("fences", 0) == count and count == 1)
	var y := f.middle.y; var side := f.place.basis.z; ok("nothing in the way any more, for people and sight", not w.ray_world(f.middle + side, f.middle - side) and not w.ray_sight(f.middle + side, f.middle - side, sv.tick) and not w.ray_floor(f.middle + side, f.middle - side))
	w.use_hull(SimWorld.Hull.STAND, 0); ok("somebody can walk through", not w.sweep(Vector3(f.middle.x, f.place.origin.y + 0.1, f.middle.z) + side * 1.0, -side * 2.0))
	step(1); await physics_frame; await physics_frame
	var pa := f.place * Vector3(0, 0.1, 1.2); var pb := f.place * Vector3(0, 0.1, -1.2); var path := sv.nav.path(0, pa, pb); var long := 0.0; for i in range(1, path.size()): long += path[i].distance_to(path[i - 1])
	ok("bots know the new way", long < 4.0 and sv.nav.open_ways() > 0, "%.1f m" % long)
	# --- strong and weak things
	var dump := some("dumpster"); sv.wreck.bullet(dump.id, 300.0, Vector3.FORWARD, a); ok("a dumpster takes far more than a fence", not dump.broken and dump.damage < 0.15, "%.2f" % dump.damage)
	var stage := 0; var seen := {}; while not dump.broken: sv.wreck.hit(dump, 175.0, Breakable.Cause.BLAST, Vector3.FORWARD, a); stage += 1; seen[Breakable.stage(dump.damage)] = true
	ok("and shows damage on the way", seen.size() == 4 or (seen.has(1) and seen.has(2) and seen.has(3)), "%d grenades" % stage)
	# --- explosions, and walls that protect
	sv._new_match(); step(2); ok("a new match puts everything back", w.props.all(func(p): return not p.broken and p.damage == 0.0) and sv.nav.open_ways() == 0)
	f = some("fence"); var beside := 0; for p in w.props: if p.def.name == "fence" and p.middle.distance_to(f.middle) < 7.0: beside += 1
	sv._boom(a, f.middle + side * 0.6, 5.0, 175.0, 8.0, sv.tick, 0, Protocol.Kill.GRENADE, []); ok("a grenade breaks the fence next to it", f.broken); step(1)
	var chair: SimWorld.Prop = null
	for p in w.props:
		if p.def.name in ["chair", "bookcase", "table"]:
			for dir: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
				if w.ray_world(p.middle, p.middle + dir * 1.8) and w.ray_prop == 0 and w.ray_pos.distance_to(p.middle) < 1.2:
					var out := w.ray_pos + dir * 0.6; if not w.ray_world(out, out + Vector3.UP * 0.3) and sv.wreck._hidden(out, p): chair = p; sv.wreck.blast(out, 3.0, 175.0, a); break
			if chair != null: break
	ok("a wall protects what's behind it", chair != null and chair.damage == 0.0, chair.def.name if chair else "none found")
	# --- what stands on something else
	sv._new_match(); var top: SimWorld.Prop = null; for p in w.props: if p.stands_on > 0: top = p; break
	var under := w.get_prop(top.stands_on); sv.wreck.hit(under, 9999.0, Breakable.Cause.BLAST, Vector3.FORWARD, a); ok("what stood on it goes too", top.broken, "%s on %s" % [top.def.name, under.def.name])
	# --- all at once
	sv._new_match(); step(2); var t := Time.get_ticks_usec(); for k in 12: sv._boom(a, w.props[k * 40].middle, 5.0, 200.0, 8.0, sv.tick, 0, Protocol.Kill.GRENADE, [])
	var took := Time.get_ticks_usec() - t; ok("twelve explosions in one tick", took < 16000, "%d us, %d things broke" % [took, w.props.filter(func(p): return p.broken).size()])
	t = Time.get_ticks_usec(); for p in w.props: sv.wreck.hit(p, 1e6, Breakable.Cause.BLAST, Vector3.FORWARD, a)
	sv.wreck.tell(a); took = Time.get_ticks_usec() - t; ok("everything breaks at once", w.props.all(func(p): return p.broken), "%d us" % took); t = Time.get_ticks_usec(); step(1); await physics_frame; print("       next tick ", Time.get_ticks_usec() - t, " us")
	var bits := Wear.gone(sv.world); ok("fits into the note for the next host", bits.size() < 200, "%d bytes" % bits.size()); sv._new_match(); step(1); sv.wreck.take_over(bits, PackedInt32Array()); ok("and comes out the same", w.props.all(func(p): return p.broken)); sv._new_match()
	var bt := sv._make_baton(); w.set_prop(w.props[5], true); w.set_pane(w.panes[7], true); var raw := sv._make_baton().to_bytes(); var back := Baton.from_bytes(raw); sv._new_match(); sv.wreck.take_over(back.wreck, back.hurt); ok("through the real message too", w.props[5].broken and w.panes[7].broken and not w.props[6].broken and raw.size() < Baton.LONGEST, "%d bytes" % raw.size()); sv._new_match()
	var nx := GameServer.new(); get_root().add_child(nx); var no := GameServer.Options.new(); no.local_only = true; no.port = o.port + 1; no.resume = true; no.bots = false; await nx.start(no); nx.set_physics_process(false); nx._take_baton(back); ok("a new host goes on with the same things broken", nx.world.props[5].broken and nx.world.panes[7].broken and nx.world.props.filter(func(p): return p.broken).size() == 1); nx.stop(); nx.queue_free()
	# --- through a fence at somebody
	f = some("fence"); side = f.place.basis.z; a.state.pos = Vector3(f.middle.x, f.place.origin.y + 0.05, f.middle.z) + side * 4.0; b.state.pos = Vector3(f.middle.x, f.place.origin.y + 0.05, f.middle.z) - side * 1.5; step(150); a.class_index = 0; a.kit = sv.defs[0].outfit(0, 0, 0); a.state.reset(a.state.pos, a.kit, 0); a.state.on_ground = true; step(40)
	for gun: Array in [["rifle", 38.0], ["smg", 30.0], ["sniper", 75.0], ["pistol", 35.0], ["shotgun", 9.0]]:
		var g := load("res://weapons/%s.tres" % gun[0]) as WeaponDef; var eye := a.state.eye(); var dir := (b.state.pos + Vector3(0, 1.0, 0) - eye).normalized(); Piercing.trace(w, eye, dir, 100.0, g.pierce, sv.tick, func(_d): return false)
		print("       ", gun[0], " through a fence: ", "stopped" if Piercing.holes.is_empty() else "%d%% left" % roundi(Piercing.strength(6.0) * 100), g.pierce, Piercing.holes.map(func(h): return [h.at, h.prop, h.pane, h.door, h.after]))
	aim(a, b.state.pos + Vector3(0, 1.0, 0)); var hp := b.health; a.state.vel = Vector3.ZERO; aim(a, b.state.pos + Vector3(0, 1.0, 0)); (a.brain as Still).buttons = PlayerCmd.FIRE | PlayerCmd.AIM; for i in 40: step(1); if b.health < hp: print("       ", a.kit.weapon(a.state.slot).display_name, " tick ", i, " ", hp - b.health, " by ", b.last_attacker); break
	(a.brain as Still).buttons = 0; ok("bullets hit somebody behind a fence, but weaker", b.health < hp and hp - b.health < 38, "%d instead of 38" % (hp - b.health)); ok("and the fence takes damage", f.damage > 0.0)
	# --- buildings and house doors hold
	var strong := 0; var shots := 0
	for i in 400:
		var from := sv.nav.random_point(0) + Vector3(0, 1.2, 0); var dir := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized(); Piercing.trace(w, from, dir, 60.0, 4.0, sv.tick, func(_d): return false); shots += 1; strong = maxi(strong, Piercing.holes.filter(func(h): return h.pane == 0 and not (h.door != 0 and w.get_door(h.door).glass)).size())
	ok("never through more than two solid things", strong <= 2, "%d at most in %d shots" % [strong, shots])
	for d in w.doors: if d.keeps_out >= 0 and not d.glass: var out := d.pos + Vector3(0, 1, 0); var z: Vector3 = d.to_local.basis.inverse() * Vector3.BACK; Piercing.trace(w, out + z * 0.5, -z, 1.0, 4.0, sv.tick, func(_d): return false); ok("house doors stop everything", Piercing.holes.is_empty()); break
	var wd: SimWorld.Door = w.doors.filter(func(d): return d.keeps_out < 0 and d.style == MapDoor.Style.WOOD)[0]; var z: Vector3 = wd.to_local.basis.inverse() * Vector3.BACK; Piercing.trace(w, wd.pos + Vector3(0, 1, 0) + z * 0.5, -z, 1.0, 1.9, sv.tick, func(_d): return false); ok("a wooden door lets a rifle through with a big loss", Piercing.holes.size() == 1 and Piercing.strength(INF) < 0.5, "%d%% left" % roundi(Piercing.strength(INF) * 100))
	Piercing.trace(w, wd.pos + Vector3(0, 1, 0) + z * 0.5, -z, 1.0, 1.0, sv.tick, func(_d): return false); ok("but no pistol", Piercing.holes.is_empty())
	for i in 7: sv._wear_door(wd, 38.0, Breakable.Cause.BULLET, wd.pos + z)
	ok("seven rifle shots smash it", wd.broken); step(GameConst.DOOR_REPAIR_TICKS + 5); ok("and it's whole again later", not wd.broken and wd.wear == 0.0)
	# --- slow connections
	f = some("fence"); sv.wreck.hit(f, 9999.0, Breakable.Cause.BLAST, side, b); var gone := sv.tick; w.viewer = a.id; ok("who still saw it standing hits it", w.ray(f.middle + side, f.middle - side, gone - 5)); ok("who saw it gone doesn't", not w.ray(f.middle + side, f.middle - side, gone + 1)); w.viewer = b.id; ok("who broke it doesn't either", not w.ray(f.middle + side, f.middle - side, gone - 5)); w.viewer = 0; step(60); ok("after that it's gone for everybody", not w.ray(f.middle + side, f.middle - side, sv.tick) and w._fading.is_empty())
	# --- standing on it, and lying on it
	sv._new_match(); step(2); var cr: SimWorld.Prop = null; for p in w.props: if p.def.name in ["crate", "pallet", "bench", "dumpster"] and p.stands_on == 0 and p.carries.is_empty() and p.place.origin.y < 1.0 and not w.ray_world(p.middle + Vector3.UP * p.bounds.size.y * 0.6, p.middle + Vector3.UP * 3.0): cr = p; if p.def.name == "dumpster": break
	a.state.pos = Vector3(cr.middle.x, cr.place.origin.y + cr.bounds.end.y + 0.3, cr.middle.z); a.state.vel = Vector3.ZERO; step(40); var high := a.state.pos.y; var gr := Grenade.new(); gr.set_def(a.kit.grenade if "kit" in a else sv.defs[0].grenades[0]); gr.pos = cr.middle + Vector3.UP * cr.bounds.size.y * 0.5; gr.owner = a.id; gr.team = a.team; gr.fuse = 9999; gr.resting = true; sv.grenades.append(gr)
	sv.wreck.hit(cr, 1e6, Breakable.Cause.BLAST, Vector3.FORWARD, b); step(50); ok("standing on a %s that breaks: they come down" % cr.def.name, a.state.on_ground and a.state.pos.y < high - 0.05, "%.2f -> %.2f" % [high, a.state.pos.y]); ok("and so does a grenade", gr.pos.y < cr.middle.y); sv.grenades.clear()
	# --- Bob
	sv._new_match(); step(2)
	for p in w.props: if p.def.name in ["fence", "picket"] and not w.ray_world(p.middle + p.place.basis.z * 0.2, p.middle + p.place.basis.z * 3.6) and not w.ray_world(p.middle - p.place.basis.z * 0.2, p.middle - p.place.basis.z * 3.0): f = p; break
	side = f.place.basis.z; var bob := bot(3, 0, 1, Vector3(f.middle.x, f.place.origin.y + 0.05, f.middle.z) + side * 3.0); bob.ready_at.fill(0); bob.state.ability_cd = 0; aim(bob, f.middle - side * 9.0); (bob.brain as Still).pitch = 0.0; step(10); (bob.brain as Still).buttons = PlayerCmd.ABILITY; (bob.brain as Still).my = 127; step(50)
	ok("Bob charges through a fence", f.broken and (f.to_local * bob.state.pos).z < -0.5, "%.1f m" % (f.to_local * bob.state.pos).z)
	(bob.brain as Still).buttons = 0; (bob.brain as Still).my = 0
	# --- the bat
	var bin := some("trash_can"); var way := Vector3.ZERO; for k in 8: var v := Vector3.FORWARD.rotated(Vector3.UP, k * PI / 4); w.use_hull(SimWorld.Hull.STAND, 0); if not w.ray_world(bin.middle + v * 0.4 + Vector3.UP * 0.3, bin.middle + v * 1.6 + Vector3.UP * 0.3): way = v; break
	a.state.pos = Vector3(bin.middle.x, bin.place.origin.y + 0.05, bin.middle.z) + way * 1.0; a.state.vel = Vector3.ZERO; step(20); var c := PlayerCmd.new(); var dd := bin.middle - a.state.eye(); c.yaw_q = roundi(fposmod(atan2(-dd.x, -dd.z), TAU) / TAU * 65536.0) & 0xFFFF; c.pitch_q = roundi(-0.3 / TAU * 65536.0); var bat := load("res://weapons/bat.tres") as WeaponDef; var kd := sv.def_of(a).duplicate() as ClassDef; kd.primary = bat; kd.secondary = bat; sv._swing(a, c, kd, sv.tick); ok("a bat dents a trash can", bin.damage > 0.2, "%.2f" % bin.damage)
	# --- fire
	var wood := some("crate"); if wood == null: wood = some("bench")
	var zb := GameServer.Blaze.new(); zb.def = load("res://weapons/molotov.tres"); zb.middle = wood.place.origin; zb.spots.append(wood.place.origin); sv.wreck.burn(zb, 1.0, a); ok("fire eats wood", wood.damage > 0.0); var iron := some("mailbox"); zb.middle = iron.place.origin; zb.spots.clear(); zb.spots.append(iron.place.origin); sv.wreck.burn(zb, 1.0, a); ok("but not metal", iron.damage == 0.0)
	# --- nobody can break anything between matches
	sv.phase = Protocol.Phase.ENDED; var q := some("crate"); q.damage = 0.0; sv.wreck.hit(q, 9999.0, Breakable.Cause.BLAST, Vector3.FORWARD, a); ok("nothing breaks after the match", not q.broken)
	print("%d checks, %d failed" % [n, bad]); sv.stop(); quit(bad)
