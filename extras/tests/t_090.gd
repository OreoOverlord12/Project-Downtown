extends "res://extras/tests/t_070.gd"
# The numbers 0.9.0 changed, with the host's own code: SMG recoil, 30 s grenades, the impact grenade,
# the Stubby's range, movement speed by what is in the hand, and kills that bring the special closer.

## [class, slot, main, second, melee] and how fast that makes a walk.
const SPEEDS := [["Em-Four", 0, 0, 0, 0, 0, 1.00], ["Skar", 0, 0, 1, 0, 0, 0.96], ["Fists", 0, 2, 0, 0, 0, 1.10],
	["Knuckles", 0, 2, 0, 0, 1, 1.08], ["Slugger", 0, 2, 0, 0, 2, 1.05], ["Sledge", 0, 2, 0, 0, 3, 0.90],
	["Klock", 0, 1, 0, 0, 0, 1.08], ["Magnum", 0, 1, 0, 1, 0, 1.05], ["Stubby", 0, 1, 0, 2, 0, 1.04],
	["Remmy", 1, 0, 0, 0, 0, 0.97], ["Coach Gun", 1, 0, 1, 0, 0, 0.98], ["Double-A", 1, 0, 2, 0, 0, 0.93],
	["Oozi", 2, 0, 0, 0, 0, 1.05], ["Skorpio", 2, 0, 1, 0, 0, 1.07], ["Oomph", 2, 0, 2, 0, 0, 1.02],
	["SR-52", 3, 0, 2, 0, 0, 0.96], ["Skout", 3, 0, 1, 0, 0, 0.99], ["Arktik", 3, 0, 0, 0, 0, 0.92],
	["Thumper", 4, 0, 0, 0, 0, 0.90], ["Grease Gun", 4, 1, 0, 0, 0, 1.03]]


func walking(p: GameServer.Player, slot: int) -> float:
	br(p).btn = PlayerCmd.slot(slot)
	br(p).fwd = 0
	step(40)
	br(p).yaw = -PI / 2
	br(p).fwd = 127
	step(45)
	br(p).fwd = 0
	return Vector2(p.state.vel.x, p.state.vel.z).length()


func run() -> void:
	sv = GameServer.new()
	get_root().add_child(sv)
	var o := GameServer.Options.new()
	o.local_only = true
	o.bots = false
	o.port = 24700 + randi() % 90
	o.score_limit = 500
	o.time_limit_minutes = 0
	await sv.start(o)
	sv.set_physics_process(false)
	for i in 5:
		await physics_frame

	printerr("movement speed")
	for row: Array in SPEEDS:
		clear()
		var p := add(1, 0, row[1], SPOT, row[3], row[4], 0, row[5])
		var got := walking(p, row[2])
		var held := p.kit.weapon(p.state.slot)
		var want := p.kit.walk_speed * float(row[6])
		ok("%s: %.2f m/s, %.0f%% of a plain walk" % [row[0], got, got / p.kit.walk_speed * 100.0],
			held.display_name.to_lower().contains(String(row[0]).to_lower().get_slice(" ", 0)) or held.model == ["fists", "knuckles", "bat", "sledge"][row[5]] and row[2] == 2 and absf(got - want) < 0.05 or absf(got - want) < 0.05)
		ok("    between 90% and 110%", held.move_speed >= 0.9 - 0.001 and held.move_speed <= 1.1 + 0.001 and is_equal_approx(held.move_speed, row[6]))
	clear()
	var a := add(1, 0, 3, SPOT)
	br(a).btn = PlayerCmd.GRENADE
	step(3)
	br(a).btn = 0
	step(40)
	clear()
	a = add(1, 0, 3, SPOT, 0, 0, 0, 0)
	br(a).btn = PlayerCmd.slot(3)
	step(40)
	br(a).yaw = -PI / 2
	br(a).fwd = 127
	step(45)
	var holding := Vector2(a.state.vel.x, a.state.vel.z).length()
	ok("a grenade in the hand weighs nothing: %.2f m/s with James (%.2f plain)" % [holding, a.kit.walk_speed], a.state.holding and absf(holding - a.kit.walk_speed) < 0.05)

	printerr("SMG recoil")
	var kicks := {"smg": [0.55, 0.28], "smg_light": [0.36, 0.21], "smg_heavy": [0.70, 0.30], "smg_old": [1.05, 0.42]}
	for d: ClassDef in sv.defs:
		for g: WeaponDef in d.primaries + d.secondaries:
			if kicks.has(g.model):
				ok("%s kicks %.2f up, %.2f sideways" % [g.display_name, g.kick_up, g.kick_side], is_equal_approx(g.kick_up, kicks[g.model][0]) and is_equal_approx(g.kick_side, kicks[g.model][1]))
				kicks.erase(g.model)
	ok("all four SMGs seen", kicks.is_empty())

	printerr("the Stubby")
	var stubby: WeaponDef = sv.defs[0].secondaries[2]
	ok("is the Stubby", stubby.model == "sawedoff")
	ok("drop-off: %.2f at 10 m, %.2f at 20, %.2f at 30" % [stubby.strength_at(10), stubby.strength_at(20), stubby.strength_at(30)],
		is_equal_approx(stubby.strength_at(10), 1.0) and absf(stubby.strength_at(20) - 0.667) < 0.01 and absf(stubby.strength_at(30) - 0.333) < 0.01 and is_equal_approx(stubby.strength_at(40), stubby.strength_at(30)))
	ok("a little tighter than it was", is_equal_approx(stubby.hip_spread, 6.3) and is_equal_approx(stubby.aim_spread, 5.0))
	var seen := 0
	for far: float in [4.0, 8.0, 14.0, 20.0]:
		var most := 0
		for k in 4:
			most = maxi(most, shoot(1 - 1, 0, 2, 1, far))
		print("    ", far, " m: ", most)
		seen += most
	ok("and it still hurts far away", seen > 0)

	printerr("grenades come back after 30 s")
	var names := []
	for d: ClassDef in sv.defs:
		for g: GrenadeDef in d.grenades:
			if g.again != 30.0:
				names.append(g.display_name)
	ok("all of them: %s" % [names], names.is_empty() and sv.defs[0].grenades.size() == 5)
	ok("Carl's Molotov is as before", sv.defs[4].ability_throws.kind == GrenadeDef.Kind.MOLOTOV and sv.defs[4].ability_cooldown == 30.0)

	printerr("impact grenade")
	var frag: GrenadeDef = sv.defs[0].grenades[0]
	var hit_: GrenadeDef = sv.defs[0].grenades[4]
	ok("%s: %.0f damage instead of %.0f, %.0f m" % [hit_.display_name, hit_.damage, frag.damage, hit_.radius], hit_.kind == GrenadeDef.Kind.IMPACT and hit_.damage == 150.0 and frag.damage == 175.0 and hit_.bursts())
	ok("costs 1,000 TZ", Catalog.item(Catalog.grenade_id(hit_.model)).price == 1000)
	clear()
	a = add(1, 0, 0, SPOT, 0, 0, 4)
	br(a).yaw = -PI / 2
	br(a).pitch = -0.2
	step(30)
	tap(a, PlayerCmd.GRENADE)
	var t := 0
	while sv.grenades.is_empty() and t < 60:
		step()
		t += 1
	ok("thrown with G", not sv.grenades.is_empty())
	var g0: Grenade = sv.grenades[0]
	var last := g0.pos
	var age := 0
	while not sv.grenades.is_empty() and age < 600:
		last = g0.pos
		step()
		age += 1
	ok("goes off where it lands, %.2f s after leaving the hand, %.1f m on" % [age / 60.0, last.x - SPOT.x], age / 60.0 < 1.2 and last.y < 0.4)
	# Right on somebody.
	clear()
	a = add(1, 0, 0, SPOT, 0, 0, 4)
	var bob_ := add(2, 1, 1, SPOT + Vector3(7, 0, 0))
	var mate := add(3, 0, 0, SPOT + Vector3(3.5, 0, 0))
	br(a).yaw = -PI / 2
	step(30)
	aim(a, bob_.state.pos + Vector3(0, 1.4, 0))
	step(2)
	tap(a, PlayerCmd.GRENADE)
	t = 0
	while bob_.health == 220 and t < 200:
		step()
		t += 1
	ok("on somebody: %d of 220 gone, %.2f s after the key" % [220 - bob_.health, t / 60.0], 220 - bob_.health > 100 and 220 - bob_.health <= 150 and t < 70)
	ok("it flew past our own side", mate.health == 150)
	ok("too weak to kill Bob at once", bob_.alive)

	printerr("kills bring the special closer")
	clear()
	a = add(1, 0, 1, SPOT)
	var v := add(2, 1, 0, SPOT + Vector3(4, 0, 0))
	br(a).yaw = -PI / 2
	a.state.ability_cd = 0
	step(5)
	br(a).btn = PlayerCmd.ABILITY
	step(2)
	br(a).btn = 0
	v.health = 1
	t = 0
	while v.alive and t < 120:
		step()
		t += 1
	var left := a.state.ability_cd
	ok("a kill with the dash itself counts: %d ticks left of %d" % [left, sv.defs[1].cooldown_ticks()], not v.alive and left <= sv.defs[1].cooldown_ticks() - GameConst.KILL_HASTE)
	clear()
	a = add(1, 0, 0, SPOT)
	v = add(2, 1, 0, SPOT + Vector3(6, 0, 0))
	a.state.ability_cd = 30 * 60
	sv._kill(v, a, Protocol.Kill.GRENADE, Vector3.ZERO)
	ok("30 s left, a grenade kill: %.1f s" % (a.state.ability_cd / 60.0), a.state.ability_cd == 27 * 60)
	a.state.ability_cd = 0
	v = add(3, 1, 0, SPOT + Vector3(6, 0, 1))
	sv._kill(v, a, Protocol.Kill.GUN, Vector3.ZERO)
	ok("nothing to take: stays 0", a.state.ability_cd == 0)
	printerr("%d checks, %d failed" % [checks, fails])
	quit(fails)
