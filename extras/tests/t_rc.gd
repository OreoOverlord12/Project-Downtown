extends "res://extras/tests/t_cars.gd"
# Jim's RC car gets shot, all over the map, from near and far, with every weapon: it has to blow up each time. --map=creekside
func run() -> void:
	sv = Ears.new(); get_root().add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.bots = false; o.port = 24000 + randi() % 700; o.score_limit = 0; o.time_limit_minutes = 0
	for a in OS.get_cmdline_user_args(): if a.begins_with("--map="): o.map_path = MapList.of(a.trim_prefix("--map=")).path
	await sv.start(o); sv.set_physics_process(false)
	for i in 6: await physics_frame
	step(30); clear(); seed(5)
	var area := MapPlan.of(o.map_path).area; var tried := 0; var hidden := 0; var hit := 0; var by := {}; var misses: Array[String] = []; var t0 := Time.get_ticks_msec()
	while tried < 600 and Time.get_ticks_msec() - t0 < 250000:
		var at := Vector3(randf_range(area.position.x, area.end.x), 9.0 if randf() < 0.3 else 2.0, randf_range(area.position.y, area.end.y))
		if not sv.world.ray_floor(at, at - Vector3(0, 12, 0)): continue
		at = sv.world.ray_pos + Vector3(0, 0.1, 0)
		if sv.world.water_at(at) > at.y - 0.1 or sv.world.ray_fixed(at + Vector3(0, 0.05, 0), at + Vector3(0, 0.6, 0)): continue
		var far: float = [3.0, 10.0, 25.0, 60.0, 100.0].pick_random(); var a := randf() * TAU; var feet := at + Vector3(sin(a), 0, cos(a)) * far
		if not sv.world.ray_floor(feet + Vector3(0, 6, 0), feet - Vector3(0, 6, 0)): continue
		feet = sv.world.ray_pos + Vector3(0, 0.05, 0)
		var aim_at := RcCar.middle(at)
		if sv.world.ray_sight(feet + Vector3(0, 1.62, 0), aim_at, sv.tick) or sv.world.ray_sight(aim_at, feet + Vector3(0, 1.62, 0), sv.tick) or sv.world.ray_fixed(feet + Vector3(0, 0.3, 0), feet + Vector3(0, 1.8, 0)): continue
		clear(); var jim := add(1, 0, 0, at + Vector3(0, 0.1, 0)); var cls := randi() % 5; var foe := add(2, 1, cls, feet); var slot := randi() % 2
		step(3); jim.state.ability_cd = 0; tap(jim, PlayerCmd.ABILITY, 2); step(20)
		if not jim.state.car_on or not foe.alive: continue
		jim.state.car_pos = at + Vector3(0, 0.05, 0); jim.state.car_vel = Vector3.ZERO; br(foe).slot = slot; step(75)
		if not jim.state.car_on or not foe.alive: continue
		var g := foe.kit.weapon(slot); if g == null or far > g.max_range * 0.95: continue
		if OS.get_cmdline_user_args().has("--blast=1"): # a grenade close by instead of a shot
			var c := jim.state.car_pos + Vector3(sin(a), 0, cos(a)) * randf_range(0.8, 2.6) + Vector3(0, 0.12, 0)
			if sv.world.ray_fixed(c, RcCar.middle(jim.state.car_pos)) or sv.world.ray_sight(c, RcCar.middle(jim.state.car_pos), sv.tick): continue
			tried += 1; sv._boom(foe, c, 5.0, 100.0, 5.0, sv.tick, 0, Protocol.Kill.GRENADE, []); by["blast"] = [hit, tried]
			if not jim.state.car_on: hit += 1
			else: misses.append("blast at %s" % c)
			continue
		tried += 1; br(foe).btn = PlayerCmd.AIM; aim(foe, RcCar.middle(jim.state.car_pos)); step(40)
		var name_ := g.display_name; if not by.has(name_): by[name_] = [0, 0]
		by[name_][1] += 1
		for k in 14:
			aim(foe, RcCar.middle(jim.state.car_pos)); tap(foe, F, 2); step(12 if g.max_range < 900 else 12)
			if not jim.state.car_on: break
		if not jim.state.car_on: hit += 1; by[name_][0] += 1
		elif sv.world.ray_fixed(foe.state.eye(), RcCar.middle(jim.state.car_pos)) or Vector2(jim.state.car_pos.x - at.x, jim.state.car_pos.z - at.z).length() > 0.6: tried -= 1; by[name_][1] -= 1; hidden += 1
		else: misses.append("%s from %.0f m, car %s, shooter %s, alive %s" % [name_, far, jim.state.car_pos.snapped(Vector3.ONE * 0.1), foe.state.pos.snapped(Vector3.ONE * 0.1), foe.alive] + "  stopped by body %s prop %d door %d" % [sv.world.ray(foe.state.eye(), RcCar.middle(jim.state.car_pos), sv.tick), sv.world.ray_prop, sv.world.ray_door])
	print("%s: %d of %d cars blown up, %d were hidden or rolled away" % [o.map_path, hit, tried, hidden]); for n: String in by: print("   ", n, " ", by[n])
	for m in misses.slice(0, 25): print("   miss: ", m)
	quit()
