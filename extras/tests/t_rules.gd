extends SceneTree
# Checks the promised numbers with the server's own code.
class Still extends BotBrain:
	var want := PlayerCmd.new(); var yaw := 0.0; var pitch := 0.0; var btn := 0; var fwd := 0
	func on_spawn(_y: float) -> void: pass
	func on_hurt(_b: GameServer.Player) -> void: pass
	func think() -> PlayerCmd: want.buttons = btn; want.move_x = 0; want.move_y = fwd; want.set_look(yaw, pitch); return want
var sv: GameServer; var fails := 0
func ok(what: String, good: bool) -> void:
	printerr("  ", "ok   " if good else "FAIL ", what); if not good: fails += 1
func _initialize() -> void: run.call_deferred()
func step(n := 1) -> void: for i in n: sv._physics_process(1.0 / 60)
func add(id: int, team: int, cls: int, at: Vector3) -> GameServer.Player:
	if id == 1: sv.drops.clear()
	var p := GameServer.Player.new(); p.id = id; p.is_bot = true; p.team = team; p.class_index = cls; p.next_class = cls; p.brain = Still.new(sv, p, 0); p.name = "x%d" % id; p.deployed = true; sv._wait_anew(p); sv.players[id] = p; sv._spawn(p); plain(p); p.state.pos = at; p.state.ability_cd = 0; return p
# bots pick their guns by chance; here everybody has the first ones
func plain(p: GameServer.Player) -> void:
	p.gear = Gear.new(); p.kit = p.gear.outfit(sv.defs[p.class_index], p.class_index); var cd := p.state.ability_cd; p.state.reset(p.state.pos, p.kit, p.team); p.state.slides = false; p.state.ability_cd = cd; p.protect_until = 0
func aim(p: GameServer.Player, at: Vector3) -> void: var g := at - p.state.eye(); (p.brain as Still).yaw = atan2(-g.x, -g.z); (p.brain as Still).pitch = atan2(g.y, Vector2(g.x, g.z).length())
# James shoots once during Hellfire at somebody 9 m away. high: 0 = body, 9 = head, -1 = the ground "off" meters beside them, -2 = his own feet
func hell(cls: int, off: float, high: float, charging := false, pistol := false, their_team := 1) -> Array:
	sv.scores.assign([0, 0]); sv.phase = Protocol.Phase.PLAYING; sv.phase_end_tick = 0; var spot := Vector3(-24, 0.05, 0.5); sv.players.clear(); var me := add(1, 0, 3, spot); var o := add(2, their_team, cls, spot + Vector3(9, 0, 0)); var b: Still = me.brain; var tall := sv.defs[cls].height(0.0)
	var at := o.state.pos + Vector3(0, tall * 0.55, 0); if high == 9.0: at.y = o.state.pos.y + tall - sv.defs[cls].head_radius
	if high == -1.0: at = o.state.pos + Vector3(-0.2, 0.0, off)
	if high == -2.0: at = spot + Vector3(0.35, -0.1, 0)
	var gun := PlayerCmd.SLOT_LOW if pistol else 0; b.btn = gun; step(50); b.btn = gun | PlayerCmd.ABILITY; step(2); b.btn = gun | PlayerCmd.AIM; aim(me, at); step(40); aim(me, at)
	if charging: o.state.charging = true; o.state.ability_t = 60; o.state.pos = spot + Vector3(9, 0, 0)
	var had := me.state.loaded(); b.btn |= PlayerCmd.FIRE; var n := 0; while me.state.loaded() == had and n < 60: step(); n += 1
	return [o.health if o.alive else 0, o.state.vel.length(), me.health, me.state.vel.length()]
func run() -> void:
	sv = GameServer.new(); get_root().add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.bots = false; o.port = 24700 + randi() % 90; o.score_limit = 3; o.time_limit_minutes = 0
	await sv.start(o); sv.set_physics_process(false); for i in 5: await physics_frame
	var F := PlayerCmd.FIRE; var A := PlayerCmd.AIM; var spot := Vector3(-24, 0.05, 0.5)
	printerr("RC car")
	for g in 5:
		sv.players.clear(); var gun: WeaponDef = [sv.defs[0].primary, sv.defs[1].primary, sv.defs[2].primary, sv.defs[3].primary, sv.defs[0].secondary][g]
		var me := add(1, 0, g if g < 4 else 0, spot); var jim := add(2, 1, 0, Vector3(20, 0.05, 0.5)); var b: Still = me.brain; b.btn = A | (PlayerCmd.SLOT_LOW if g == 4 else 0)
		step(2); (jim.brain as Still).btn = PlayerCmd.ABILITY; step(3); (jim.brain as Still).btn = 0; step(20); jim.state.car_pos = spot + Vector3(9, 0, 0); jim.state.car_vel = Vector3.ZERO; step(30); aim(me, RcCar.middle(jim.state.car_pos)); step(20)
		var n := 0; var had := jim.state.car_on
		while jim.state.car_on and n < 9: b.btn |= F; var a := me.state.loaded(); while me.state.loaded() == a: step(); step(1); n += 1; b.btn &= ~F; step(2); if jim.state.car_on: aim(me, RcCar.middle(jim.state.car_pos)); while me.state.fire_cd > 0 or me.state.pistol_cd > 0: step()
		ok("%-16s blows it up with %d" % [gun.display_name, n], had and n == 1)
	sv.players.clear(); var me := add(1, 0, 0, spot); var jim := add(2, 1, 0, Vector3(20, 0.05, 0.5)); step(2); (jim.brain as Still).btn = PlayerCmd.ABILITY; step(3); (jim.brain as Still).btn = 0; step(20); jim.state.car_pos = spot + Vector3(1.6, 0, 0); step(20); (me.brain as Still).btn = A; aim(me, RcCar.middle(jim.state.car_pos)); step(20); (me.brain as Still).btn = A | F; step(30); (me.brain as Still).btn = 0
	ok("shooting it at 1.6 m hurts: health %d of 150, alive %s" % [me.health, me.alive], not jim.state.car_on and (me.health < 90 or not me.alive))
	printerr("windows"); var pane: SimWorld.Pane = null; for p in sv.world.panes: if p.kind == 1 and p.pos.z < -7 and absf(p.pos.x) < 4: pane = p
	for g in 5:
		sv.players.clear(); sv.world.set_pane(pane, false); var gun: WeaponDef = [sv.defs[0].primary, sv.defs[1].primary, sv.defs[2].primary, sv.defs[3].primary, sv.defs[0].secondary][g]; var p := add(1, 0, g if g < 4 else 0, Vector3(pane.pos.x, 0.15, pane.pos.z + 4.0)); var b: Still = p.brain; b.btn = A | (PlayerCmd.SLOT_LOW if g == 4 else 0); step(30); aim(p, pane.pos + Vector3(0.1, 0.1, 0)); step(5); var n := 0
		while not pane.broken and n < 9: b.btn |= F; var a := p.state.loaded(); while p.state.loaded() == a: step(); n += 1; b.btn &= ~F; step(2); while p.state.fire_cd > 0 or p.state.pistol_cd > 0: step()
		ok("%-16s breaks glass with %d" % [gun.display_name, n], n == [3, 1, 5, 1, 3][g])
	sv.world.set_pane(pane, false); sv.players.clear(); var c := add(1, 0, 0, Vector3(pane.pos.x, 0.15, pane.pos.z + 6)); c.state.car_on = true; c.state.car_pos = Vector3(pane.pos.x, 0.12, pane.pos.z + 1.5); sv._car_blast(c, sv.defs[0], sv.tick, 0); ok("the car bomb breaks glass", pane.broken)
	sv.world.set_pane(pane, false); sv.players.clear(); var low: SimWorld.Pane = null; for p in sv.world.panes: if p.pos.y - p.height * 0.5 < 1.1 and p.pos.z < -7 and absf(p.pos.z + 7.5) < 0.2 and p.kind == 1: low = p
	var bob := add(1, 0, 1, Vector3(low.pos.x, 0.15, low.pos.z + 4.5)); (bob.brain as Still).yaw = 0; step(15); (bob.brain as Still).btn = PlayerCmd.ABILITY; step(4); (bob.brain as Still).btn = 0; step(60); ok("Bob's charge breaks glass (window %d)" % low.id, low.broken)
	printerr("Bob"); sv.players.clear(); bob = add(1, 0, 1, spot); var s := bob.state; var bb: Still = bob.brain; bb.yaw = -PI / 2; step(30); s.ammo = 4; bb.btn = PlayerCmd.RELOAD; step(2); bb.btn = 0; var t := 0; while s.ammo < 6 and t < 300: step(); t += 1
	var t2 := 0; while s.reload_t > 0 and t2 < 200: step(); t2 += 1
	ok("2 shells missing: %.2f s, then ready in %.2f s" % [t / 60.0, t2 / 60.0], t < 85 and t2 < 20)
	s.ammo = 0; t = 0; while s.ammo < 6 and t < 600: step(); t += 1
	t2 = 0; while s.reload_t > 0 and t2 < 200: step(); t2 += 1
	ok("empty: reloads by itself, 6 shells in %.2f s, pump %.2f s" % [t / 60.0, t2 / 60.0], t > 150 and t < 230 and t2 > 20)
	s.ammo = 1; bb.btn = PlayerCmd.RELOAD; step(2); bb.btn = 0; step(50); var had := s.ammo; bb.btn = F; var a2 := s.ammo; t = 0; while s.ammo >= a2 and t < 60: step(); t += 1
	ok("shooting interrupts loading at %d shells after %.2f s" % [had, t / 60.0], s.ammo == had - 1 and t < 20); bb.btn = 0; step(120)
	s.pos = Vector3(-30, 0.05, 0.5); s.ability_cd = 0; bb.btn = PlayerCmd.ABILITY; step(2); bb.btn = 0; bob.health = 260; sv._damage(bob, 100, add(2, 1, 0, Vector3(30, 0.05, 0)), Protocol.Kill.GUN, Vector3.ZERO, 0, Vector3.ZERO); t = 2; while s.charging and t < 400: step(); t += 1
	ok("dash lasts %.2f s, a hit of 100 takes %d" % [t / 60.0, 260 - bob.health], t > 57 and t < 64 and 260 - bob.health == 33)
	# What the explosions above set on fire would blow up in the minute below.
	printerr("others"); sv.players.clear(); sv.car_fires.reset(); var tk := add(1, 0, 2, spot); step(2); (tk.brain as Still).btn = PlayerCmd.ABILITY; step(3); (tk.brain as Still).btn = 0; var ds := sv.players.values().filter(func(p: GameServer.Player) -> bool: return p.decoy_of == 1); ok("Tucker sends %d copies, %.1f damage per bullet" % [ds.size(), ds[0].weak_def.primary.damage], ds.size() == 3 and is_equal_approx(ds[0].weak_def.primary.damage, 5.0))
	var cd := tk.state.ability_cd; step(60); ok("recharging right away: %d ticks used in 1 s" % (cd - tk.state.ability_cd), cd - tk.state.ability_cd == 60)
	var first: Array = ds.map(func(q: GameServer.Player) -> int: return q.id); step(60 * 60); var left := sv.players.values().filter(func(q: GameServer.Player) -> bool: return q.decoy_of == 1); ok("still there after a minute: %d, moved %s" % [left.size(), left.map(func(q: GameServer.Player) -> int: return roundi(q.state.pos.distance_to(spot)))], left.size() == 3)
	(tk.brain as Still).btn = PlayerCmd.ABILITY; step(3); (tk.brain as Still).btn = 0; ds = sv.players.values().filter(func(q: GameServer.Player) -> bool: return q.decoy_of == 1); ok("new ones replace them", ds.size() == 3 and not ds.any(func(q: GameServer.Player) -> bool: return q.id in first))
	var foe := add(2, 1, 0, Vector3(20, 0.05, 0.5)); sv._damage(ds[0], 4, foe, Protocol.Kill.GUN, Vector3.ZERO, 0, Vector3.ZERO); step(2); ok("a single pellet ends one", sv.players.values().filter(func(q: GameServer.Player) -> bool: return q.decoy_of == 1).size() == 2)
	sv._damage(tk, 999, foe, Protocol.Kill.GUN, Vector3.ZERO, 0, Vector3.ZERO); step(1); ds = sv.players.values().filter(func(q: GameServer.Player) -> bool: return q.decoy_of == 1); ok("the others go when he dies", ds.size() == 0 and not tk.alive)
	tk.choosing = true; step(600); ok("class screen open: no respawn", not tk.alive); tk.choosing = false; step(3); ok("closed: back at once as the old class", tk.alive and tk.class_index == 2)
	sv._kill(tk, null, Protocol.Kill.SWITCHED, Vector3.ZERO); tk.choosing = true; step(400); sv._deploy(tk, 3); step(3); ok("Deploy: back at once as the new class", tk.alive and tk.class_index == 3)
	sv._kill(tk, null, Protocol.Kill.SWITCHED, Vector3.ZERO); tk.choosing = true; sv._new_match(); step(200); ok("a new match waits too", not tk.alive); tk.choosing = false; step(3); ok("and then lets him in", tk.alive); step(5)
	sv.players.clear(); var jm := add(1, 0, 3, spot); step(2); (jm.brain as Still).btn = PlayerCmd.ABILITY; step(2); (jm.brain as Still).btn = 0; t = 0; while jm.state.ability_t > 0: step(); t += 1
	t2 = 0; while jm.state.ability_cd > 0: step(); t2 += 1
	ok("Hellfire burns for %.1f s, ready again after %.1f s" % [t / 60.0, t2 / 60.0], t >= 415 and t <= 421 and t2 >= 1075 and t2 <= 1082)
	for cls in 4:
		var r := hell(cls, 0.0, 0.0); ok("Hellfire, body of %s: %d of %d left" % [sv.defs[cls].display_name, r[0], sv.defs[cls].health], (r[0] == 20) if cls == 1 else r[0] <= 0)
		r = hell(cls, 0.0, 9.0); ok("Hellfire, head of %s: %d left" % [sv.defs[cls].display_name, r[0]], r[0] <= 0)
	var q2 := hell(1, 0.0, 9.0, true); ok("head of Bob while he charges: %d left" % q2[0], q2[0] <= 0)
	for off: float in [0.6, 1.2, 2.0, 3.0, 4.2]:
		var r := hell(0, off, -1.0); ok("ground %.1f m next to Jim: %d damage, thrown %.1f m/s" % [off, 150 - r[0], r[1]], (r[0] < 150 and r[0] > 0 and r[1] > 1.5) if off < 3.1 else r[0] == 150)
	var pi := hell(0, 0.0, 0.0, false, true); ok("pistol meanwhile is just a pistol: %d damage" % (150 - pi[0]), 150 - pi[0] < 45 and 150 - pi[0] > 0)
	var fr := hell(0, 0.6, -1.0, false, false, 0); ok("teammates are safe: %d" % fr[0], fr[0] == 150)
	var se := hell(0, 20.0, -2.0); ok("your own blast at your feet: %d of 110 left, thrown %.1f m/s" % [se[2], se[3]], se[2] < 110 and se[2] > 0 and se[3] > 4.0)
	printerr("charging after a spawn")
	sv.car_fires.reset() # burning cars hurt everybody now, so one left alight would kill whoever is waiting
	for cls in 5:
		sv.players.clear(); var fresh := add(1, 0, cls, spot); sv._wait_anew(fresh); fresh.alive = false; sv._spawn(fresh); plain(fresh); fresh.state.pos = spot; var fb: Still = fresh.brain; var tries := 0; var used := -1; var before := fresh.state.ability_cd
		while used < 0 and tries < 2400:
			fb.btn = PlayerCmd.ABILITY if tries % 2 == 0 else 0; step(); tries += 1
			if fresh.state.ability_t > 0 or fresh.state.ability_cd > before: used = tries
			before = fresh.state.ability_cd
		ok("%s can use %s for the first time after %.2f s" % [sv.defs[cls].display_name, sv.defs[cls].ability_name, used / 60.0], absi(used - sv.defs[cls].first_wait_ticks()) <= 3)
	sv.players.clear(); var sw := add(1, 0, 0, spot); sw.state.pos = sv.map.get_spawns(0)[0].origin; sw.state.ability_cd = 0; sv._deploy(sw, 1); ok("switching class at home: the other class has its own wait, %d" % sw.state.ability_cd, sw.class_index == 1 and absi(sw.state.ability_cd - 1500) < 5)
	sv.players.clear(); var dj := add(1, 0, 0, spot); step(2); (dj.brain as Still).btn = PlayerCmd.ABILITY; step(1); (dj.brain as Still).btn = 0; var drove := 0; while dj.state.car_on and drove < 2000: step(); drove += 1
	ok("the RC car drives for %.1f s" % (drove / 60.0), absf(drove / 60.0 - sv.defs[0].ability_duration) < 0.1)
	printerr("mini heals"); sv.scores.assign([0, 0]); sv.phase = Protocol.Phase.PLAYING; sv.phase_end_tick = 0; sv.players.clear(); sv.drops.clear(); var ka := add(1, 0, 0, spot); var vi := add(2, 1, 1, spot + Vector3(6, 1.0, 0)); var hu := add(3, 1, 2, spot + Vector3(-9, 0, 0)); step(3)
	sv._damage(vi, 999, ka, Protocol.Kill.GUN, Vector3.ZERO, 0, Vector3.ZERO); ok("a kill leaves one on the floor: %s" % [sv.drops.map(func(q: GameServer.Drop) -> Vector3: return q.pos)], sv.drops.size() == 1 and absf(sv.drops[0].pos.y) < 0.2 and absf(sv.drops[0].pos.x - spot.x - 6) < 0.3)
	ka.state.pos = sv.drops[0].pos; step(2); ok("not hurt: it stays", sv.drops.size() == 1 and ka.health == 150); ka.health = 60; step(1); ok("hurt: %d, and it's gone" % ka.health, ka.health == 95 and sv.drops.is_empty())
	vi = add(2, 1, 1, spot + Vector3(6, 0, 0)); step(2); sv._damage(vi, 999, ka, Protocol.Kill.CAR, Vector3.ZERO, 0, Vector3.ZERO); hu.health = 100; hu.state.pos = sv.drops[0].pos; ka.state.pos = spot; step(1); ok("their own team can take it too, never above full: %d of 120" % hu.health, hu.health == 120 and sv.drops.is_empty())
	vi = add(2, 1, 1, spot + Vector3(6, 0, 0)); step(2); hu.state.pos = spot + Vector3(-9, 0, 0); sv._damage(vi, 999, ka, Protocol.Kill.GUN, Vector3.ZERO, 0, Vector3.ZERO); var lay := 0; while not sv.drops.is_empty() and lay < 900: step(); lay += 1
	ok("gone after %.2f s" % (lay / 60.0), lay >= 299 and lay <= 301); vi = add(2, 1, 1, spot + Vector3(6, 0, 0)); step(2); sv._kill(vi, null, Protocol.Kill.SWITCHED, Vector3.ZERO); ok("nothing for changing class or respawning", sv.drops.is_empty())
	sv.scores.assign([0, 0])
	printerr("grenades"); sv.scores.assign([0, 0]); sv.phase = Protocol.Phase.PLAYING; sv.phase_end_tick = 0; sv.players.clear(); sv.drops.clear(); sv.grenades.clear(); var th := add(1, 0, 0, spot); var tb: Still = th.brain; step(3)
	ok("everybody starts with one", range(4).all(func(k: int) -> bool: var q := add(5, 1, k, spot + Vector3(-9, 0, 0)); return q.state.grenades == 1)); sv.players.erase(5)
	tb.yaw = -PI / 2; tb.pitch = 0.3; tb.btn = PlayerCmd.GRENADE; var wait_ := 0; while sv.grenades.is_empty() and wait_ < 60: step(); wait_ += 1
	ok("leaves the hand after %.2f s, %d left" % [wait_ / 60.0, th.state.grenades], wait_ <= 14 and th.state.grenades == 0); tb.btn = PlayerCmd.FIRE; var am := th.state.ammo; var busy := 0; while th.state.ammo == am and busy < 90: step(); busy += 1
	ok("shooting again %.2f s after that" % (busy / 60.0), busy < 30); tb.btn = 0; var flew: Vector3 = sv.grenades[0].pos; var ticks_ := busy; while not sv.grenades.is_empty() and ticks_ < 400: flew = sv.grenades[0].pos; step(); ticks_ += 1
	ok("goes off after %.2f s, %.1f m away" % [ticks_ / 60.0, flew.distance_to(spot)], absi(ticks_ - 90) <= 2 and flew.distance_to(spot) > 8.0)
	tb.btn = PlayerCmd.GRENADE; step(20); ok("only one per life", sv.grenades.is_empty()); tb.btn = 0; step(2); sv._spawn(th); plain(th); th.protect_until = 0; ok("a new one with the next life", th.state.grenades == 1)
	for cls in 4:
		var res := []
		for far: float in [0.6, 1.2, 2.0, 3.0, 4.5, 6.0]:
			sv.scores.assign([0, 0]); sv.phase = Protocol.Phase.PLAYING; sv.phase_end_tick = 0; sv.players.erase(2); var tt := add(2, 1, cls, spot + Vector3(6, 0, 0)); step(2); var g := Grenade.new(); g.set_def(sv.defs[0].grenades[0]); g.id = 99; g.owner = 1; g.team = 0; g.pos = tt.state.pos + Vector3(0, 0.06, far); g.before = g.pos; g.fuse = 1; g.resting = true; sv.grenades.append(g); step(); res.append(sv.defs[cls].health - tt.health if tt.alive else 999); sv.drops.clear()
		print("     %-6s damage at 0.6, 1.2, 2, 3, 4.5 and 6 m: %s" % [sv.defs[cls].display_name, str(res).replace("999", "dead")]); ok("hurts less further out, nothing at 6 m", res[5] == 0 and res[4] > 0 and res[3] >= res[4])
	sv.scores.assign([0, 0]); sv.phase = Protocol.Phase.PLAYING; sv.phase_end_tick = 0; sv.players.erase(2)
	var mate := add(3, 0, 1, spot + Vector3(6, 0, 1)); step(2); th.state.pos = spot + Vector3(6, 0, -1); var g2 := Grenade.new(); g2.set_def(sv.defs[0].grenades[0]); g2.owner = 1; g2.team = 0; g2.pos = spot + Vector3(6, 0.06, 0); g2.before = g2.pos; g2.fuse = 1; g2.resting = true; sv.grenades.append(g2); step(); ok("teammates are safe, your own does half to you: %d of 150 left" % th.health, mate.health == 220 and th.health < 150 and th.health > 40)
	th.health = 150; th.state.pos = spot; sv.players.erase(3); var wall := add(2, 1, 0, Vector3(-20, 0.2, -9.2)); step(2); var g3 := Grenade.new(); g3.set_def(sv.defs[0].grenades[0]); g3.owner = 1; g3.team = 0; g3.pos = Vector3(-20, 0.2, -6.9); g3.before = g3.pos; g3.fuse = 1; g3.resting = true; for q in sv.world.panes: sv.world.set_pane(q, false)
	sv.grenades.append(g3); step(); print("     behind a shop window 2.3 m away: %d of 150 left" % wall.health)
	var hit_pane := 0; for q in sv.world.panes: if q.pos.distance_to(Vector3(-20, 1.5, -7.5)) < 2.0 and q.kind == 1: hit_pane = q.id
	for q in sv.world.panes: sv.world.set_pane(q, false)
	sv._spawn(th); plain(th); th.protect_until = 0; var wp := sv.world.get_pane(hit_pane); th.state.pos = Vector3(wp.pos.x, 0.2, -3.0); th.state.vel = Vector3.ZERO; tb.btn = 0; step(3); aim(th, wp.pos); tb.btn = PlayerCmd.GRENADE; step(16); tb.btn = 0; step(40); ok("breaks a window and lands inside: %s" % [sv.grenades[0].pos if sv.grenades else "gone"], wp.broken and not sv.grenades.is_empty() and sv.grenades[0].pos.z < -7.6); sv.grenades.clear()
	sv.scores.assign([0, 0]); for q in sv.world.panes: sv.world.set_pane(q, false)
	printerr("assists"); sv.players.clear(); sv.phase_end_tick = 0; var k1 := add(1, 0, 0, spot); var h1 := add(2, 0, 1, spot + Vector3(0, 0, 2)); var h2 := add(3, 0, 2, spot + Vector3(0, 0, 4)); var v1 := add(4, 1, 1, spot + Vector3(9, 0, 0)); step(2)
	sv._damage(v1, 20, h2, Protocol.Kill.GUN, Vector3.ZERO, 0, Vector3.ZERO); step(605); sv._damage(v1, 20, h1, Protocol.Kill.GUN, Vector3.ZERO, 0, Vector3.ZERO); step(30); sv._damage(v1, 999, k1, Protocol.Kill.GUN, Vector3.ZERO, 0, Vector3.ZERO)
	var helped: Array = v1.hurt_by.keys().filter(func(q: int) -> bool: return q != 1 and sv.tick - int(v1.hurt_by[q]) < GameConst.ASSIST_TICKS); ok("only who hurt them in the last 10 s gets one: %s" % [helped], helped == [2]); sv._spawn(v1); plain(v1); ok("nothing carries over into the next life", v1.hurt_by.is_empty()); sv.scores.assign([0, 0])
	printerr("sniper without Hellfire")
	for cls in 4:
		var rest := []
		for order: Array in [[9.0], [0.0], [9.0, 0.0], [0.0, 0.0], [0.0, 9.0]]:
			sv.scores.assign([0, 0]); sv.phase = Protocol.Phase.PLAYING; sv.phase_end_tick = 0; sv.players.clear(); var jj := add(1, 0, 3, spot); var tt := add(2, 1, cls, spot + Vector3(9, 0, 0)); var jb: Still = jj.brain; jb.btn = PlayerCmd.AIM; step(50)
			for where: float in order:
				if not tt.alive: break
				var tall := sv.defs[cls].height(0.0); aim(jj, tt.state.pos + Vector3(0, tall * 0.55 if where == 0.0 else tall - sv.defs[cls].head_radius, 0)); step(2); var had2 := jj.state.loaded(); jb.btn = PlayerCmd.AIM | PlayerCmd.FIRE; while jj.state.loaded() == had2: step()
				jb.btn = PlayerCmd.AIM; while jj.state.fire_cd > 0: step()
			rest.append(tt.health if tt.alive else 0)
		var want_: Array = [[0, 75, 0, 0, 0], [0, 145, 0, 70, 0], [0, 45, 0, 0, 0], [0, 35, 0, 0, 0]][cls]
		ok("%-6s after head %d, body %d, head+body %d, body+body %d, body+head %d" % ([sv.defs[cls].display_name] + rest), rest == want_)
	ok("Tucker: %d health, %.0f a bullet" % [sv.defs[2].health, sv.defs[2].primary.damage], sv.defs[2].health == 120 and sv.defs[2].primary.damage == 30.0)
	printerr("match"); sv.players.clear(); sv.scores.assign([0, 0]); sv.phase = Protocol.Phase.PLAYING; var x := add(1, 0, 0, spot); for i in 3: var y := add(2, 1, 0, Vector3(20, 0.05, 0.5)); sv._damage(y, 999, x, Protocol.Kill.GUN, y.state.pos, 0, Vector3.ZERO); step(2)
	ok("ends at the goal", sv.phase == Protocol.Phase.ENDED and sv.scores[0] == 3); sv.world.set_pane(pane, true); step(GameConst.MATCH_END_TICKS + 5); ok("next match starts with whole windows", sv.phase == Protocol.Phase.PLAYING and sv.world.panes.all(func(p: SimWorld.Pane) -> bool: return not p.broken) and sv.scores == [0, 0])
	printerr("default goal ", GameServer.Options.new().score_limit, " bots fill to ", GameServer.Options.new().bot_fill, ", minutes ", GameServer.Options.new().time_limit_minutes); printerr("failed: ", fails); quit()
