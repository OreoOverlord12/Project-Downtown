extends "res://extras/tests/t_070.gd"
# RC cars in explosions, the launcher's bigger blast, bushes without hit boxes, and the longer time to begin a slide.
func car(id: int, team: int, at: Vector3) -> GameServer.Player:
	var p := add(id, team, 0, SPOT + Vector3(-9, 0, 0)); p.state.car_on = true; p.state.car_pos = at; p.state.car_vel = Vector3.ZERO; p.state.car_ground = true; p.state.ability_t = 600; p.car_hp = 1.0; return p
func lives(o: GameServer.Player) -> bool: return o.state.car_on
func run() -> void:
	sv = GameServer.new(); get_root().add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.bots = false; o.port = 24700 + randi() % 90; o.score_limit = 500; o.time_limit_minutes = 0
	await sv.start(o); sv.set_physics_process(false); for i in 5: await physics_frame
	var K := Protocol.Kill; var mid := SPOT + Vector3(0, 0.3, 0)
	printerr("RC cars in explosions")
	for row: Array in [["grenade", 5.0, K.GRENADE, false], ["concussion", 7.0, K.GRENADE, true], ["launcher", 5.0, K.LAUNCHER, false], ["Hellfire", 3.6, K.HELLFIRE, false], ["claymore", 4.0, K.CLAYMORE, false], ["another RC car", 4.0, K.CAR, false]]:
		var res := []
		for far: float in [0.5, 2.0, 2.8, 3.3]:
			clear(); var me := add(1, 0, 4, SPOT + Vector3(-8, 0, 0)); var c := car(2, 1, SPOT + Vector3(far, 0, 0)); sv._boom(me, mid, row[1], 10.0, 0.0, sv.tick, 0, row[2], [], row[3]); res.append(lives(c))
		ok("%s: still there at 0.5, 2, 2.8 and 3.3 m: %s" % [row[0], res], res == [false, false, false, true])
	clear(); var a := add(1, 0, 4, SPOT + Vector3(-8, 0, 0)); var b := car(2, 0, SPOT + Vector3(1, 0, 0)); sv._boom(a, mid, 5.0, 200.0, 7.0, sv.tick, 0, K.LAUNCHER, []); ok("a teammate's car is safe", lives(b))
	# a wall in between
	var wall := Vector3.INF; var way := Vector3.ZERO
	for x in range(-46, 47, 2): for z in range(-26, 27, 2): for dir: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		var p := Vector3(x, 0.4, z)
		if wall == Vector3.INF and not sv.world.ray_world(p + Vector3(0, 0.05, 0), p + Vector3(0, -0.6, 0)) == false and sv.world.ray_world(p, p + dir * 2.4) and sv.world.ray_world(p + dir * 2.4, p) and sv.world.ray_world(p + Vector3(0, 0.6, 0), p + dir * 2.4 + Vector3(0, 0.6, 0)): wall = p; way = dir
	clear(); a = add(1, 0, 4, SPOT + Vector3(-8, 0, 0)); b = car(2, 1, wall + way * 2.4 - Vector3(0, 0.3, 0)); sv._boom(a, wall, 5.0, 200.0, 7.0, sv.tick, 0, K.LAUNCHER, []); ok("a wall in between protects it (%s)" % wall, wall != Vector3.INF and lives(b))
	clear(); a = car(1, 0, SPOT + Vector3(1, 0, 0)); b = car(2, 1, SPOT + Vector3(2, 0, 0)); var c2 := car(3, 0, SPOT + Vector3(3.5, 0, 0)); var c3 := car(4, 1, SPOT + Vector3(5.5, 0, 0)); var foe := add(5, 1, 4, SPOT + Vector3(-9, 0, 0)); sv._hit_car(b, a, 9.0, 0); ok("cars of both teams set each other off, and it ends: %s" % [[lives(a), lives(b), lives(c2), lives(c3)]], not lives(a) and not lives(b) and not lives(c2) and not lives(c3) and foe != null)
	clear(); a = add(1, 0, 4, SPOT); b = car(2, 1, SPOT + Vector3(10.8, 0, 2.2)); step(50); br(a).btn |= PlayerCmd.AIM; aim(a, SPOT + Vector3(14, 0.0, 0)); step(30); tap(a, PlayerCmd.FIRE); var land := Vector3.ZERO
	for i in 90:
		b.state.car_vel = Vector3.ZERO
		if sv.grenades.size() > 0: land = sv.grenades[0].pos
		step()
	ok("a launcher shot that lands %.1f m from it, %.1f m from the shooter" % [land.distance_to(b.state.car_pos), land.distance_to(SPOT)], not lives(b))
	printerr("launcher"); var s: GrenadeDef = sv.defs[4].primaries[0].shell; var hurt := []
	for far: float in [0.0, 2.0, 4.0, 4.7, 5.2]:
		clear(); a = add(1, 0, 4, SPOT + Vector3(-8, 0, 0)); b = add(2, 1, 1, SPOT); sv._boom(a, SPOT + Vector3(far + (0.3 if far > 0 else 0.0), 0.9, 0), s.radius, s.damage, s.push, sv.tick, 0, K.LAUNCHER, []); hurt.append(220 - b.health)
	ok("%.0f m, damage at 0, 2, 4, 4.7 and 5.2 m: %s" % [s.radius, hurt], s.radius == 5.0 and hurt[0] >= 190 and hurt[0] <= 200 and hurt[1] > 130 and hurt[2] > 75 and hurt[4] == 0)
	printerr("bushes"); var bushes: Array[Transform3D] = sv.map.get_bushes(); ok("%d of them" % bushes.size(), bushes.size() >= 14 and sv.world.bushes.size() == bushes.size()); var stuck := []; var solid := []; var speeds := []; var slow := []
	for q in bushes:
		var center := q.origin; var side := q.basis.z.normalized(); var half := q.basis.z.length()
		if sv.world.ray_world(center + side * half * 0.95, center - side * half * 0.95): solid.append(center)
		for dir: Vector3 in [side, -side]: # walk and drive through it where there's room
			var from := Vector3(center.x, 0.0, center.z) - dir * (half + 1.6); var to := Vector3(center.x, 0.0, center.z) + dir * (half + 1.2)
			if absf(to.z) > 29.0 or absf(from.z) > 29.0: continue # the edge of the map
			if not sv.world.ray_world(from + Vector3(0, 1, 0), from + Vector3(0, -1, 0)): continue
			from.y = sv.world.ray_pos.y + 0.06
			if sv.world.ray_world(from + Vector3(0, 0.6, 0), Vector3(to.x, from.y + 0.6, to.z)) or sv.world.ray_world(from + Vector3(0, 1.5, 0), Vector3(to.x, from.y + 1.5, to.z)): continue
			clear(); a = add(1, 0, 0, from); br(a).yaw = atan2(-dir.x, -dir.z); br(a).fwd = 127; var need := (to - from).length(); var t := 0
			while (a.state.pos - from).dot(dir) < need - 0.3 and t < 120: step(); t += 1
			if t >= 120: stuck.append(center)
			clear(); a = add(1, 0, 0, from); br(a).yaw = atan2(-dir.x, -dir.z); br(a).fwd = 127; a.state.car_on = true; a.state.ability_t = 600; a.state.car_yaw = br(a).yaw; a.state.car_pos = from + dir * 0.9; a.state.car_vel = dir * 10.0; a.state.car_ground = true; var least := 99.0; t = 0
			while (a.state.car_pos - from).dot(dir) < need - 0.3 and t < 240: step(); t += 1; least = minf(least, a.state.car_vel.dot(dir))
			if t >= 240: slow.append(center)
			speeds.append(snappedf(least, 0.1))
	ok("nothing solid in them: %s" % [solid], solid.is_empty()); ok("walked through %d times, stuck: %s" % [speeds.size(), stuck], speeds.size() >= 6 and stuck.is_empty()); ok("RC car at 10 m/s, slowest on the way: %s, stuck: %s" % [speeds, slow], slow.is_empty() and speeds.max() < 7.0 and speeds.min() > 1.0)
	# The longer in leaves, the slower: one endless bush.
	sv.world.bushes.assign([Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO)] as Array[Transform3D]); clear(); a = add(1, 0, 0, SPOT); br(a).yaw = -PI / 2; br(a).fwd = 127; a.state.car_on = true; a.state.ability_t = 600; a.state.car_yaw = -PI / 2; a.state.car_pos = SPOT; a.state.car_vel = Vector3(10, 0, 0); a.state.car_ground = true; var down := []
	for i in 5: down.append(snappedf(a.state.car_vel.x, 0.1)); step(6)
	ok("speed every 0.1 s in there: %s" % [down], down[1] < 7.5 and down[2] < down[1] and down[4] > 1.0 and down[4] < 3.5)
	printerr("sliding"); sv.world.bushes.clear()
	for cls in 5:
		var line := []
		for row: Array in [[6, 127], [30, 127], [54, 127], [70, 127], [12, 0], [26, 0], [40, 0]]: # so long after letting go of sprint, still walking or not
			clear(); a = add(1, 0, cls, SPOT); br(a).yaw = -PI / 2; br(a).fwd = 127; br(a).btn = PlayerCmd.SPRINT; step(45); br(a).btn = 0; br(a).fwd = row[1]; step(row[0]); a.state.slides = sv.defs[cls].can_slide; br(a).btn = PlayerCmd.CROUCH; step(2); line.append(a.state.slide_t > 0 and Vector2(a.state.vel.x, a.state.vel.z).length() > sv.defs[cls].sprint_speed)
		var want := [true, true, true, false, true, true, false] if cls != 1 else [false, false, false, false, false, false, false]
		ok("%s: 0.1, 0.5, 0.9, 1.17 s later while walking, then 0.2, 0.43, 0.67 s after stopping: %s" % [sv.defs[cls].display_name, line], line == want)
	clear(); a = add(1, 0, 0, SPOT); a.state.slides = true; br(a).yaw = -PI / 2; br(a).fwd = 127; br(a).btn = PlayerCmd.SPRINT; step(45); br(a).btn = PlayerCmd.AIM; step(10); br(a).btn = PlayerCmd.AIM | PlayerCmd.CROUCH; step(3); ok("aiming and crouching stays a crouch", a.state.slide_t == 0 and a.state.crouch > 0)
	printerr("%d checks, %d failed" % [checks, fails]); quit(fails)
