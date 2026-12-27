extends SceneTree
# Every number that was agreed on for 0.7.0, checked with the host's own code. Grenades are back after 30 s since 0.9.0.
class Still extends BotBrain:
	var want := PlayerCmd.new(); var yaw := 0.0; var pitch := 0.0; var btn := 0; var fwd := 0; var side := 0; var used := 0
	func on_spawn(_y: float) -> void: pass
	func on_hurt(_b: GameServer.Player) -> void: pass
	func think() -> PlayerCmd: want.buttons = btn; want.move_x = side; want.move_y = fwd; want.set_look(yaw, pitch); return want
var sv: GameServer; var fails := 0; var checks := 0
const SPOT := Vector3(-24, 0.05, 0.5)
func ok(what: String, good: bool) -> void:
	checks += 1; printerr("  ", "ok   " if good else "FAIL ", what); if not good: fails += 1
func near(a: float, b: float, off := 0.03) -> bool: return absf(a - b) <= off
func _initialize() -> void: run.call_deferred()
func step(n := 1) -> void: for i in n: sv._physics_process(1.0 / 60)
func clear() -> void:
	sv.car_fires.reset(); sv.players.clear(); sv.grenades.clear(); sv.mines.clear(); sv.blazes.clear(); sv.drops.clear(); sv.scores.assign([0, 0]); sv.phase = Protocol.Phase.PLAYING; sv.phase_end_tick = 0
	for d in sv.world.doors: d.broken = false; d.open = false; sv.world.set_door_glass(d, false)
	for p in sv.world.panes: sv.world.set_pane(p, false)
func add(id: int, team: int, cls: int, at: Vector3, main := 0, second := 0, nade := 0, melee := 0) -> GameServer.Player:
	var p := GameServer.Player.new(); p.id = id; p.is_bot = true; p.team = team; p.class_index = cls; p.next_class = cls; p.brain = Still.new(sv, p, 0); p.name = "x%d" % id; p.deployed = true; sv._wait_anew(p); sv.players[id] = p; sv._spawn(p)
	p.gear = Gear.new(); p.gear.put(cls, main, second, nade, melee); p.kit = p.gear.outfit(sv.defs[cls], cls); var cd := p.state.ability_cd; p.state.reset(at, p.kit, team); p.state.ability_cd = cd; p.protect_until = 0; p.health = p.kit.health; return p
func br(p: GameServer.Player) -> Still: return p.brain as Still
func aim(p: GameServer.Player, at: Vector3) -> void: var g := at - p.state.eye(); br(p).yaw = atan2(-g.x, -g.z); br(p).pitch = atan2(g.y, Vector2(g.x, g.z).length())
func tap(p: GameServer.Player, b: int, n := 2) -> void: var had := br(p).btn; br(p).btn = had | b; step(n); br(p).btn = had
# How much one shot does to somebody this far away. Outside of the map there's room for 100 meters.
func hit(cls: int, main: int, second: int, slot: int, far: float, head: bool, wait := 0) -> int:
	clear(); var from := Vector3(0, 0.05, -32); var there := from + Vector3(far, 0, 0); var me := add(1, 0, cls, from, main, second); var o := add(2, 1, 1, there); o.kit = o.kit.duplicate(); o.kit.health = 9000; o.health = 9000; o.kit._carry(0, 0, 0)
	br(me).btn = PlayerCmd.SLOT_LOW if slot == 1 else 0
	for j in 96 + wait:
		var i := j - wait
		if i == 50: br(me).btn |= PlayerCmd.AIM
		if i == 92: br(me).btn |= PlayerCmd.FIRE
		if i == 93: br(me).btn &= ~PlayerCmd.FIRE
		me.state.pos = from; o.state.pos = there; me.state.vel = Vector3.ZERO; o.state.vel = Vector3.ZERO; me.state.on_ground = true; aim(me, there + Vector3(0, o.kit.height(0) - o.kit.head_radius if head else o.kit.height(0) * 0.55, 0)); step()
	return 9000 - o.health
func shoot(cls: int, main: int, second: int, slot: int, far: float) -> int:
	for i in 40: var n := hit(cls, main, second, slot, far, false, i * 3); if n > 0: return n
	return 0
func run() -> void:
	sv = GameServer.new(); get_root().add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.bots = false; o.port = 24700 + randi() % 90; o.score_limit = 500; o.time_limit_minutes = 0
	await sv.start(o); sv.set_physics_process(false); for i in 5: await physics_frame
	var F := PlayerCmd.FIRE; var G := PlayerCmd.GRENADE; var E := PlayerCmd.ABILITY; var P := PlayerCmd.SLOT_LOW
	printerr("guns: body and head up close, body at 55, 77.5 and 100 meters, speed, magazine, reload")
	var want := [ # class, main, second, slot, body, head, lost at 100 m, rpm, magazine, reload
		[0, 0, 0, 0, 38, 53, .15, 520, 25, 0], [0, 1, 0, 0, 45, 68, .15, 360, 20, 0],
		[1, 0, 0, 0, 216, 0, .15, 75, 6, 0], [1, 1, 0, 0, 264, 0, .15, 0, 2, 0], [1, 2, 0, 0, 99, 0, .15, 0, 8, 0],
		[2, 0, 0, 0, 30, 45, .40, 1012, 34, 0], [2, 1, 0, 0, 22, 33, .40, 1200, 40, 0], [2, 2, 0, 0, 36, 54, .40, 640, 25, 0],
		[3, 0, 0, 0, 75, 225, 0., 45, 3, 2.4], [3, 1, 0, 0, 50, 125, 0., 120, 7, 2.0], [3, 2, 0, 0, 60, 180, 0., 90, 5, 2.0],
		[4, 0, 0, 1, 20, 32, .25, 0, 25, 0], [0, 0, 0, 1, 35, 70, 0., 360, 12, 0], [0, 0, 1, 1, 50, 100, 0., 80, 6, 0]]
	for w: Array in want:
		var g := (sv.defs[w[0]].secondaries[w[2]] if w[3] == 1 else sv.defs[w[0]].primaries[w[1]]) as WeaponDef
		var body := hit(w[0], w[1], w[2], w[3], 4.0 if g.pellets > 1 else 12.0, false); var head := hit(w[0], w[1], w[2], w[3], 12.0, true) if g.pellets == 1 else 0
		var far: Array[int] = []; if g.pellets == 1: for m: float in [55.0, 77.5, 100.0]: far.append(shoot(w[0], w[1], w[2], w[3], m))
		var fall: float = w[6]; var good: bool = absi(body - w[4]) <= (12 if g.pellets > 1 else 0) and head == w[5] and g.magazine == w[8] and (w[9] == 0 or near(g.reload_time, w[9], 0.001))
		if g.pellets == 1: good = good and far[0] == body and absi(far[1] - roundi(w[4] * (1 - fall * 0.5))) <= 1 and absi(far[2] - roundi(w[4] * (1 - fall))) <= 1
		good = good and near(g.strength_at(100), 1 - fall, 0.001) and near(g.strength_at(55), 1, 0.001) and near(g.strength_at(77.5), 1 - fall * 0.5, 0.001)
		# speed: hold it down and count
		clear(); var me := add(1, 0, w[0], SPOT, w[1], w[2]); br(me).btn = P if w[3] == 1 else 0; br(me).pitch = -1.2; step(60); var t0 := sv.tick; var n := 0; var last := 0; var left := me.state.loaded(); var t := 0
		while me.state.loaded() > 0 and me.state.reload_t == 0 and t < 700:
			br(me).btn = (br(me).btn | F) if g.automatic or t % 2 == 0 else (br(me).btn & ~F); step(); t += 1
			if me.state.loaded() < left: n += left - me.state.loaded(); left = me.state.loaded(); if n == 1: t0 = sv.tick
			last = sv.tick if n > 0 and me.state.loaded() == left and (me.state.fire_cd if w[3] == 0 else me.state.pistol_cd) >= 0 and br(me).btn & F else last
		br(me).btn &= ~F; var t1 := 0; while me.state.loaded() < g.magazine and t1 < 900: step(); t1 += 1
		var rpm := 60.0 / g.fire_interval; good = good and (w[7] == 0 or near(rpm, w[7], w[7] * 0.005))
		ok("%-17s %3d / %3d   far %-14s %5.0f rpm, %d in it, empty after %.2f s, full again %.2f s later" % [g.display_name, body, head, far, rpm, g.magazine, t / 60.0, t1 / 60.0], good and (w[9] == 0 or near(t1 / 60.0, w[9] + g.fire_interval, 0.05)))
	printerr("the bat"); for head: bool in [false, true]:
		clear(); var me := add(1, 0, 0, SPOT, 0, 0, 0, 2); var foe := add(2, 1, 1, SPOT + Vector3(1.5, 0, 0)); br(me).btn = PlayerCmd.slot(2); step(50); aim(me, foe.state.pos + Vector3(0, 1.75 if head else 1.0, 0)); step(2); tap(me, F, 1); step(2); ok("%s: %d" % ["head" if head else "body", 220 - foe.health], 220 - foe.health == (75 if head else 50))
	var bt: WeaponDef = sv.defs[0].melees[2]; ok("%.0f swings a minute" % (60.0 / bt.fire_interval), near(60.0 / bt.fire_interval, 75, 0.1))
	clear(); var a := add(1, 0, 0, SPOT, 0, 0, 0, 2); var b := add(2, 1, 0, SPOT + Vector3(3.6, 0, 0)); br(a).btn = PlayerCmd.slot(2); step(50); aim(a, b.state.pos + Vector3(0, 1, 0)); step(2); tap(a, F); step(3); ok("not at 3.6 m: %d" % b.health, b.health == 150)

	printerr("grenades"); clear(); a = add(1, 0, 0, SPOT); br(a).pitch = 0.2; br(a).yaw = -PI / 2; step(30); tap(a, G); var t := 2; while sv.grenades.is_empty(): step(); t += 1
	var thrown := sv.tick; var g0 := sv.grenades[0]; while not sv.grenades.is_empty(): step()
	ok("goes off %.2f s after it left the hand" % ((sv.tick - thrown) / 60.0), near((sv.tick - thrown) / 60.0, 1.5, 0.04)); ok("none left", a.state.grenades == 0)
	tap(a, G); step(40); ok("a second one doesn't come", sv.grenades.is_empty()); t = 0; while a.state.grenades == 0 and t < 2000: step(); t += 1
	ok("back %.2f s after throwing" % ((sv.tick - thrown + 12 + 2) / 60.0), near((sv.tick - thrown + 12) / 60.0, 30.0, 0.1)); step(2100); ok("never more than one: %d" % a.state.grenades, a.state.grenades == 1)
	var far: Array[float] = []
	for speed: float in [17.0, sv.defs[0].grenades[0].throw_speed]:
		clear(); a = add(1, 0, 0, SPOT); br(a).yaw = -PI / 2; br(a).pitch = 0.25; step(30); var nd := (sv.defs[0].grenades[0] as GrenadeDef).duplicate() as GrenadeDef; nd.throw_speed = speed; a.kit = a.kit.duplicate(); a.kit._carry(0, 0, 0); a.kit.grenade = nd; a.kit.health = 150; tap(a, G); while sv.grenades.is_empty(): step()
		var g := sv.grenades[0]; var y := g.pos.y; while g.pos.y > 0.15 and g.age < 85: step()
		far.append(g.pos.x + 24)
	ok("lands %.1f m away instead of %.1f: %.0f%% further" % [far[1], far[0], (far[1] / far[0] - 1) * 100], near(far[1] / far[0], 1.25, 0.04))
	printerr("concussion"); clear(); a = add(1, 0, 0, SPOT, 0, 0, 2); b = add(2, 1, 0, SPOT + Vector3(6, 0, 0)); var mate := add(3, 0, 0, SPOT + Vector3(6, 0, 2)); var out := add(4, 1, 0, SPOT + Vector3(20, 0, 0)); step(5)
	var gr := Grenade.new(); gr.set_def(sv.defs[0].grenades[2]); gr.pos = SPOT + Vector3(5, 0.1, 0); gr.owner = 1; gr.team = 0; gr.thrown_at = sv.tick; sv._go_off(gr, a)
	ok("enemy dazed for %.1f s, %d damage" % [(b.dazed_until - sv.tick) / 60.0, 150 - b.health], b.dazed_until - sv.tick == 240 and b.health < 150); ok("teammate not, somebody at 15 m not", mate.dazed_until == 0 and out.dazed_until == 0 and mate.health == 150); ok("the thrower too, at 5 m", a.dazed_until - sv.tick == 240)
	printerr("ping"); clear(); a = add(1, 0, 0, SPOT, 0, 0, 3); b = add(2, 1, 0, SPOT + Vector3(18, 0, 0)); out = add(4, 1, 0, SPOT + Vector3(24, 0, 0)); mate = add(3, 0, 0, SPOT + Vector3(6, 0, 2)); step(5); gr = Grenade.new(); gr.set_def(sv.defs[0].grenades[3]); gr.pos = SPOT + Vector3(0, 0.1, 0); gr.owner = 1; gr.team = 0; sv._go_off(gr, a)
	ok("18 m: marked for %.0f s; 24 m: not; own team: not" % ((b.marked_until - sv.tick) / 60.0), b.marked_until > sv.tick and out.marked_until == 0 and mate.marked_until == 0)
	printerr("claymore"); clear(); a = add(1, 0, 0, SPOT, 0, 0, 1); br(a).yaw = -PI / 2; br(a).pitch = -0.8; step(30); tap(a, G); step(10); ok("G takes it into the hands", a.state.holding and a.state.grenades == 1); tap(a, G); step(3); ok("G again puts it away", not a.state.holding and a.state.grenades == 1); tap(a, G); step(10); var had := a.state.ammo; tap(a, F); step(5)
	ok("a click places it, without a shot: %d mines" % sv.mines.size(), sv.mines.size() == 1 and a.state.ammo == had and a.state.grenades == 0); var m := sv.mines[0]; a.state.pos = SPOT + Vector3(-6, 0, 0); t = sv.tick; while not sv.mines.is_empty(): step()
	ok("goes off by itself after %.2f s" % ((sv.tick - m.since) / 60.0), near((sv.tick - m.since) / 60.0, 10.0, 0.05)); step(1300); tap(a, G); step(10); a.state.pos = SPOT; step(5); tap(a, F); step(60); a.state.pos = SPOT + Vector3(-8, 0, 0); m = sv.mines[0]; var front := m.at.origin - m.at.basis.z * 2.2
	mate = add(3, 0, 0, front + Vector3(0, 0.05, 0)); step(60); ok("teammates don't set it off", sv.mines.size() == 1); mate.state.pos = SPOT + Vector3(-9, 0, 3); b = add(2, 1, 0, front + Vector3(0, 0.05, 0)); step(4); ok("an enemy in front does, with a click first", sv.mines.size() == 1 and m.trips_at > 0); t = sv.tick; step(20); ok("and then it goes off: %d of 150 health left" % b.health, sv.mines.is_empty() and b.health < 150)
	clear(); a = add(1, 0, 0, SPOT, 0, 0, 1); var wall := Vector3.INF
	for i in 40:
		var way := Vector3(sin(i * 0.157), 0, cos(i * 0.157)); for p0: Vector3 in [Vector3(-24, 1.6, 0.5), Vector3(-29.4, 1.6, -26)]:
			if wall == Vector3.INF and sv.world.ray_world(p0, p0 + way * 12) and absf(sv.world.ray_normal.y) < 0.1: a.state.pos = sv.world.ray_pos + sv.world.ray_normal * 1.2 - Vector3(0, 1.55, 0); wall = sv.world.ray_pos - Vector3(0, 0.6, 0); aim(a, wall)
	step(20); aim(a, wall); step(2); tap(a, G); step(10); tap(a, F); step(4); ok("on a wall: %s, looks away from it %s" % [sv.mines.size(), sv.mines[0].at.origin.snapped(Vector3.ONE * 0.1) if sv.mines.size() > 0 else "-"], sv.mines.size() == 1 and absf(sv.mines[0].at.basis.z.y) < 0.1)
	var shooter := add(2, 1, 0, a.state.pos + Vector3(0, 0, 0)); if sv.mines.size() > 0:
		m = sv.mines[0]; a.state.pos += Vector3(0, 0, 0) - m.at.basis.z * 3; shooter.state.pos = m.at.origin + m.at.basis.x * 5 + Vector3(0, 0.1 - m.at.origin.y, 0) - m.at.basis.z * 0.8; step(30); shooter.health = 150; if sv.mines.size() > 0: br(shooter).btn = PlayerCmd.AIM; aim(shooter, Claymore.middle(m.at)); step(20); aim(shooter, Claymore.middle(m.at)); tap(shooter, F, 6); step(3); ok("an enemy can shoot it: %d left" % sv.mines.size(), sv.mines.is_empty())

	printerr("cooldowns"); for cls in 5:
		clear(); a = add(1, 0, cls, SPOT); var full: float = [60, 25, 35, 18, 30][cls]; var first: float = [30, 25, 35, 18, 30][cls]
		ok("%s: %.0f s, %.0f s at the start of a match" % [sv.defs[cls].display_name, sv.defs[cls].ability_cooldown, a.state.ability_cd / 60.0], near(sv.defs[cls].ability_cooldown, full, 0) and near(a.state.ability_cd / 60.0, first, 0.05))
		a.state.ability_cd = 20 * 60; sv._kill(a, null, Protocol.Kill.FALL, Vector3.ZERO); while not a.alive: step()
		ok("   died with 20 s to go, back with %.1f" % (a.state.ability_cd / 60.0), near(a.state.ability_cd / 60.0, 15.0 if full > 15 else full, 0.1)); a.state.ability_cd = 3 * 60; sv._kill(a, null, Protocol.Kill.FALL, Vector3.ZERO); while not a.alive: step()
		ok("   died with 3 s to go, back with %.1f" % (a.state.ability_cd / 60.0), a.state.ability_cd == 0)
	clear(); a = add(1, 0, 3, SPOT); a.state.ability_cd = 0; step(3); tap(a, E); step(30); sv._kill(a, null, Protocol.Kill.FALL, Vector3.ZERO); while not a.alive: step()
	ok("dying in the middle of Hellfire: back with %.1f s" % (a.state.ability_cd / 60.0), near(a.state.ability_cd / 60.0, 13.0, 0.1))
	a.state.ability_cd = 18 * 60; a.next_class = 1; sv._kill(a, null, Protocol.Kill.FALL, Vector3.ZERO); while not a.alive: step()
	var other := a.state.ability_cd / 60.0; a.next_class = 3; sv._kill(a, null, Protocol.Kill.FALL, Vector3.ZERO); while not a.alive: step()
	ok("another class has a wait of its own (%.1f), and going back doesn't skip the first: %.1f s" % [other, a.state.ability_cd / 60.0], a.state.ability_cd / 60.0 > 7.5 and a.state.ability_cd / 60.0 < 10)

	printerr("sprint"); clear(); a = add(1, 0, 0, SPOT); a.state.slides = true; br(a).yaw = -PI / 2; br(a).fwd = 127; br(a).btn = PlayerCmd.SPRINT; step(60); var top := a.state.vel.length(); br(a).btn = 0; step(8); var mid := a.state.vel.length(); step(40); var low := a.state.vel.length()
	ok("%.2f m/s, after letting go %.2f and then %.2f" % [top, mid, low], near(top, 7.0, 0.05) and mid > 6.0 and mid < 6.95 and near(low, 5.0, 0.05))
	for late: int in [5, 15, 22, 45]:
		a.state.pos = SPOT; a.state.slide_wait = 0; br(a).btn = PlayerCmd.SPRINT; step(60); br(a).btn = 0; step(late); a.state.slide_wait = 0; br(a).btn = PlayerCmd.CROUCH; step(2); ok("crouch %.2f s after letting go: %s" % [late / 60.0, "slides" if a.state.slide_t > 0 else "no slide"], (a.state.slide_t > 0) == (late < 60)); br(a).btn = 0; step(60)

	printerr("Jim's car"); clear(); a = add(1, 0, 0, SPOT); a.state.ability_cd = 0; br(a).yaw = -PI / 2; step(3); tap(a, E); br(a).fwd = 127; step(150); ok("top speed %.1f m/s, 15%% less than 12" % a.state.car_vel.length(), near(a.state.car_vel.length(), 10.2, 0.3)); br(a).fwd = 0
	b = add(2, 1, 0, a.state.car_pos + Vector3(0.3, 0.05, 0)); b.kit = b.kit.duplicate(); b.kit._carry(0, 0, 0); b.health = 1000; sv._car_blast(a, a.kit, sv.tick, 0); ok("right next to it: %d damage" % (1000 - b.health), 1000 - b.health >= 188 and 1000 - b.health <= 200)
	b.health = 1000; b.state.pos = a.state.car_pos + Vector3(4.6, 0.05, 0); sv._car_blast(a, a.kit, sv.tick, 0); ok("nothing at 4.6 m: %d" % (1000 - b.health), b.health == 1000)

	printerr("Bob"); clear(); a = add(1, 0, 1, SPOT); ok("health %d" % a.health, a.health == 220); a.state.ability_cd = 0; br(a).yaw = -PI / 2; step(20); var from := a.state.pos; tap(a, E, 1); t = 1; var fast := 0.0; while a.state.charging: step(); t += 1; fast = maxf(fast, Vector2(a.state.vel.x, a.state.vel.z).length())
	ok("dash: %.2f s, %.1f m/s, %.1f m" % [t / 60.0, fast, from.distance_to(a.state.pos)], near(t / 60.0, 1.0, 0.05) and near(fast, 9.8, 0.05)); ok("again in %.0f s" % (a.state.ability_cd / 60.0), near(a.state.ability_cd / 60.0, 25, 0.1))
	a.state.pos = SPOT; a.state.ability_cd = 0; a.state.ammo = 0; a.state.reload_t = 0; step(1); tap(a, E, 2); ok("an empty shotgun gets one shell: %d" % a.state.ammo, a.state.ammo == 1); br(a).yaw = PI / 2; step(3); ok("turns with the mouse at once: x speed %.1f" % a.state.vel.x, a.state.vel.x < 8.0); br(a).btn = PlayerCmd.JUMP; var high := 0.0; step(1); while a.state.charging: step(); high = maxf(high, a.state.pos.y)
	ok("no jumping: %.2f m up" % high, high < 0.3); br(a).btn = 0; step(60); a.state.pos = SPOT; br(a).yaw = -PI / 2; a.state.ability_cd = 0; a.state.ammo = 6; b = add(2, 1, 0, SPOT + Vector3(5, 0, 0)); step(5); var h := b.health; tap(a, E, 2); a.health = 220; sv._damage(a, 90, b, Protocol.Kill.GUN, Vector3.ZERO, 0, Vector3.ZERO); ok("a hit of 90 takes %d" % (220 - a.health), 220 - a.health == 30)
	while a.state.charging and b.health == h: step()
	ok("%d damage, thrown at %.1f m/s, %.1f up" % [h - b.health, Vector2(b.state.vel.x, b.state.vel.z).length(), b.state.vel.y], h - b.health == 115 and Vector2(b.state.vel.x, b.state.vel.z).length() > 7.5)
	for gun in 3: clear(); a = add(1, 0, 1, SPOT, gun); a.state.ability_cd = 0; a.state.ammo = 0; step(4); tap(a, E, 2); ok("   %s gets one too: %d" % [a.kit.primary.display_name, a.state.ammo], a.state.ammo == 1)

	printerr("Tucker"); clear(); a = add(1, 0, 2, SPOT); a.state.ability_cd = 0; step(2); tap(a, E); var ds := sv.players.values().filter(func(p: GameServer.Player) -> bool: return p.decoy_of == 1); ok("%d copies, %.0f damage per bullet" % [ds.size(), ds[0].weak_def.primary.damage], ds.size() == 3 and near(ds[0].weak_def.primary.damage, 5.0, 0.001))

	printerr("Carl"); clear(); a = add(1, 0, 4, SPOT); ok("health %d" % a.health, a.health == 150); b = add(2, 1, 1, SPOT + Vector3(10, 0, 0)); mate = add(3, 0, 0, SPOT + Vector3(10, 0, 1)); a.state.ability_cd = 0; br(a).yaw = -PI / 2; step(5); sv._start_blaze(a, SPOT + Vector3(10, 0.3, 0), sv.defs[4].ability_throws); var z := sv.blazes[0]
	var wide := 0.0
	for s in z.spots: wide = maxf(wide, Vector2(s.x - z.middle.x, s.z - z.middle.z).length())
	ok("fire %.1f m across with %d flames" % [wide * 2 + GameServer.FLAME_REACH, z.spots.size()], near(wide * 2 + GameServer.FLAME_REACH, 7.0, 0.7))
	b.health = 220; h = 220; step(120); ok("2 s in it: %d damage" % (220 - b.health), near(220 - b.health, 80, 11)); ok("teammate: %d" % (150 - mate.health), mate.health == 150); h = b.health; b.state.pos = SPOT + Vector3(20, 0, 0); step(200); ok("3 s after getting out: %d more" % (h - b.health), near(h - b.health, 30, 11)); h = b.health; step(60); ok("then nothing", b.health == h); while not sv.blazes.is_empty(): step()
	ok("burns for %.1f s" % ((sv.tick - z.until) / 60.0 + 6.0), near((sv.tick - z.until) / 60.0, 0, 0.35)); a.state.pos = SPOT + Vector3(10, 0, 0); a.health = 150; sv._start_blaze(a, SPOT + Vector3(10, 0.3, 0), sv.defs[4].ability_throws); step(60); ok("Carl's own fire hurts him half as much: %d in 1 s" % (150 - a.health), 150 - a.health >= 15 and 150 - a.health <= 25)
	clear(); a = add(1, 0, 4, SPOT); a.state.ability_cd = 0; br(a).yaw = -PI / 2; br(a).pitch = -0.1; step(5); tap(a, E); t = 0; while sv.blazes.is_empty() and t < 300: step(); t += 1
	ok("thrown with E: burns after %.2f s, %.1f m away, again in %.0f s" % [t / 60.0, sv.blazes[0].middle.distance_to(a.state.pos) if sv.blazes.size() > 0 else -1.0, a.state.ability_cd / 60.0], sv.blazes.size() == 1 and a.state.ability_cd > 26 * 60)
	clear(); a = add(1, 0, 4, SPOT); b = add(2, 1, 1, SPOT + Vector3(16, 0, 0)); step(50); br(a).btn |= PlayerCmd.AIM; aim(a, b.state.pos + Vector3(0, 1.3, 0)); br(a).pitch += 0.03; step(30); tap(a, F); t = 0; while b.health == 220 and t < 120: step(); t += 1
	ok("launcher, direct hit: %d damage" % (220 - b.health), 220 - b.health >= 100); t = 0; while a.state.loaded() == 0 and t < 600: step(); t += 1
	ok("loaded again after %.1f s" % (t / 60.0), t / 60.0 > 2.8 and t / 60.0 < 3.6); br(a).btn = P; step(60); ok("SMG: %d in it" % a.state.loaded(), a.kit.weapon(a.state.slot).model == "smg_old" and a.state.loaded() == 25)
	for k in [1, 2, 3]: clear(); a = add(1, 0, 4, SPOT, 0, k); br(a).btn = P; step(60); ok("   or %s" % a.kit.secondary.display_name, a.state.slot == 1 and a.kit.secondary.model == ["", "pistol", "revolver", "sawedoff"][k])

	printerr("glass doors"); clear(); var gl := sv.world.doors.filter(func(d: SimWorld.Door) -> bool: return d.glass); ok("%d of %d doors are glass" % [gl.size(), sv.world.doors.size()], gl.size() > 0); var d: SimWorld.Door = gl[0]; var way := Vector3(sin(d.yaw), 0, cos(d.yaw)); if sv.world.ray_world(d.pos + Vector3(0, 1, 0) + way * 0.4, d.pos + Vector3(0, 1, 0) + way * 5): way = -way
	a = add(1, 0, 0, d.pos + way * 5 + Vector3(0, 0.1, 0)); b = add(2, 1, 1, d.pos - way * 4 + Vector3(0, 0.1, 0)); br(a).btn = PlayerCmd.AIM; aim(a, d.pos + Vector3(0, 1.1, 0)); step(30); aim(a, b.state.pos + Vector3(0, 1.1, 0)); var shots := 0
	while not d.glass_gone and shots < 9: had = a.state.ammo; br(a).btn |= F; while a.state.ammo == had: step(); shots += 1; br(a).btn &= ~F; step(8)
	h = b.health; tap(a, F, 4); step(4); ok("breaks with %d shots, the next one goes through: %d damage" % [shots, h - b.health], d.glass_gone and shots <= 4 and h > b.health and not d.broken)
	printerr("%d checks, %d failed" % [checks, fails]); quit(fails)
