extends SceneTree
var w: SimWorld
var defs: Array[ClassDef]
var ev := SimEvents.new()
var map: GameMap
var vp: SubViewport

func _initialize() -> void:
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	get_root().add_child(vp)
	map = load(GameConst.CITY).instantiate()
	vp.add_child(map)
	run.call_deferred()

func run() -> void:
	await physics_frame
	await physics_frame
	w = SimWorld.new()
	w.setup(vp.find_world_3d())
	map.add_doors(w); map.add_windows(w); map.add_props(w)
	defs = ClassDef.load_all()
	print("fingerprint ", map.fingerprint(), " spawns ", map.get_spawns(0).size(), map.get_spawns(1).size(), " packs ", map.get_health_packs().size())
	test_drop(); test_run(); test_ramp(); test_stairs(); test_jump(); test_wall(); test_new(); test_fuzz(); test_replay(); perf()
	w.cleanup()
	quit()

func mk(pos: Vector3, cls := 0) -> PlayerState:
	var s := PlayerState.new(); s.reset(pos, defs[cls], 0 if pos.x < 0 else 1); s.buttons = 0
	return s

func cmd(seq: int, x: float, y: float, yaw: float, buttons := 0, pitch := 0.0) -> PlayerCmd:
	var c := PlayerCmd.new(); c.seq = seq; c.move_x = roundi(x * 127); c.move_y = roundi(y * 127); c.set_look(yaw, pitch); c.buttons = buttons
	return c

func go(s: PlayerState, n: int, x: float, y: float, yaw: float, buttons := 0, cls := 0) -> void:
	for i in n: Sim.step(s, cmd(i, x, y, yaw, buttons), defs[cls], w, i, ev)

func test_drop() -> void:
	var s := mk(Vector3(-24, 3, -8)); go(s, 90, 0, 0, 0)
	print("drop: y=%.4f ground=%s" % [s.pos.y, s.on_ground])

func test_run() -> void:
	var s := mk(Vector3(-24, 0.05, -9)); go(s, 20, 0, 0, 0)
	var t := 0
	for i in 60:
		Sim.step(s, cmd(i, 0, 1, -PI/2), defs[0], w, i, ev)
		if t == 0 and s.vel.length() > 4.9: t = i
	print("run: speed=%.3f after %d ticks, y=%.4f ground=%s x=%.2f" % [s.vel.length(), t, s.pos.y, s.on_ground, s.pos.x])
	var stop := 0
	while s.vel.length() > 0.01 and stop < 200: Sim.step(s, cmd(stop, 0, 0, -PI/2), defs[0], w, stop, ev); stop += 1
	print("stop: ", stop, " ticks")

func test_ramp() -> void:
	var s := mk(Vector3(-16, 0.05, 3)); go(s, 10, 0, 0, 0)
	var air := 0; var maxy := 0.0; var log := []
	for i in 110:
		Sim.step(s, cmd(i, 0, 1, -PI/2), defs[0], w, i, ev)
		if not s.on_ground: air += 1
		maxy = maxf(maxy, s.pos.y)
		if i % 10 == 0: log.append("%.2f/%.2f" % [s.pos.x, s.pos.y])
	print("ramp up: air=%d maxy=%.3f end=%s %s" % [air, maxy, s.pos, log])
	s = mk(Vector3(-7, 3.05, 3)); go(s, 20, 0, 0, 0); air = 0
	for i in 80:
		Sim.step(s, cmd(i, 0, 1, PI/2), defs[0], w, i, ev)
		if not s.on_ground: air += 1
	print("ramp down: air=%d end=%s" % [air, s.pos])
	s = mk(Vector3(-10, 1.8, 3)); go(s, 60, 0, 0, 0); var a := s.pos; go(s, 300, 0, 0, 0)
	print("stand on ramp: drift=%.5f ground=%s" % [a.distance_to(s.pos), s.on_ground])

func test_stairs() -> void:
	for cls in [0, 1, 3]:
		var s := mk(Vector3(-3, 0.05, -10.5)); go(s, 10, 0, 0, 0)
		var air := 0; var minv := 99.0; var ys := []
		for i in 100:
			Sim.step(s, cmd(i, 0, 1, PI), defs[cls], w, i, ev)
			if not s.on_ground: air += 1
			if i > 12 and i < 50: minv = minf(minv, Vector2(s.vel.x, s.vel.z).length())
			if i % 8 == 0: ys.append("%.2f" % s.pos.y)
		print("stairs up cls%d: air=%d minspeed=%.2f end=%s %s" % [cls, air, minv, s.pos, ys])
	var s2 := mk(Vector3(-3, 3.05, -4.2)); go(s2, 10, 0, 0, 0); var air2 := 0
	for i in 80:
		Sim.step(s2, cmd(i, 0, 1, 0), defs[0], w, i, ev)
		if not s2.on_ground: air2 += 1
	print("stairs down: air=%d end=%s" % [air2, s2.pos])

func test_jump() -> void:
	var s := mk(Vector3(-24, 0.05, -9)); go(s, 20, 0, 0, 0)
	var top := 0.0; var t := 0
	Sim.step(s, cmd(0, 0, 0, 0, PlayerCmd.JUMP), defs[0], w, 0, ev)
	while not s.on_ground and t < 200: Sim.step(s, cmd(t, 0, 0, 0), defs[0], w, t, ev); top = maxf(top, s.pos.y); t += 1
	print("jump: height=%.3f airtime=%.2fs" % [top, t / 60.0])
	# onto a 1.2 m crate
	s = mk(Vector3(-20, 0.05, -7)); go(s, 10, 0, 0, 0)
	for i in 60: Sim.step(s, cmd(i, 0, 1, -PI/2, PlayerCmd.JUMP if i > 5 and i < 8 else 0), defs[0], w, i, ev)
	print("jump at crate: ", s.pos, " ", s.on_ground)

func test_wall() -> void:
	var s := mk(Vector3(-24, 0.05, -9)); go(s, 20, 0, 0, 0)
	# run diagonally into the base wall, should slide
	for i in 60: Sim.step(s, cmd(i, 0, 1, PI/2 + 0.7), defs[0], w, i, ev)
	print("slide along wall: ", s.pos, " v=%.2f" % s.vel.length())
	s = mk(Vector3(-35, 0.05, -21)); go(s, 120, 0, 1, PI/4)
	print("corner: ", s.pos, " v=%.3f" % s.vel.length())

func test_fuzz() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var high := {}; var cars := 0; var held := 0; var bad := 0; var stuck := 0; var total := 0; var fell := 0
	for run_i in 160:
		var cls := run_i % 4
		var s := mk(map.get_spawns(run_i % 2)[run_i % 8].origin, cls)
		var yaw := rng.randf() * TAU; var x := 0.0; var y := 1.0; var b := 0; var pitch := 0.0
		var last := s.pos; var still := 0
		for i in 1800:
			if i % 25 == 0:
				yaw += rng.randf_range(-1.6, 1.6); x = rng.randf_range(-1, 1); y = rng.randf_range(-0.3, 1); pitch = rng.randf_range(-0.3, 1.0)
			b = (PlayerCmd.JUMP if rng.randf() < 0.06 else 0) | (PlayerCmd.ABILITY if rng.randf() < 0.03 else 0) | (held & 0xE4)
			if i % 31 == 0: held = rng.randi()
			if rng.randf() < 0.2: b |= PlayerCmd.FIRE
			if s.car_on and rng.randf() < 0.997: b &= ~(PlayerCmd.FIRE | PlayerCmd.ABILITY)
			Sim.step(s, cmd(i, x, y, yaw, b, pitch), defs[cls], w, i, ev)
			total += 1
			if rng.randf() < 0.002: s.vel += Vector3(rng.randf_range(-14, 14), rng.randf_range(0, 14), rng.randf_range(-14, 14))
			if not is_finite(s.pos.x) or absf(s.pos.x) > 58.0 or absf(s.pos.z) > 30.2 or s.pos.y > 19: bad += 1
			if s.pos.y < -0.05: fell += 1
			if s.on_ground and s.pos.y > 4.4: high[Vector3i(s.pos)] = high.get(Vector3i(s.pos), 0) + 1
			# embedded in the world?
			if i % 10 == 0:
				var c := s.pos + Vector3(0, 0.6, 0)
				if w.ray_world(c + Vector3(0, 0.02, 0), c): stuck += 1
				if s.car_on:
					cars += 1
					if w.ray_world(s.car_pos + Vector3(0, 0.22, 0), s.car_pos + Vector3(0, 0.2, 0)): stuck += 1
					if absf(s.car_pos.x) > 58.0 or absf(s.car_pos.z) > 30.2 or s.car_pos.y < -0.05: bad += 1
			if i % 60 == 0:
				if s.pos.distance_to(last) < 0.05 and not s.on_ground: still += 1; if still > 2: print("  hanging? run ", run_i, " tick ", i, " ", s.pos, " v ", s.vel)
				last = s.pos
	print("standing higher than the second floor: ", high.size(), " spots ", high.keys().slice(0, 12))
	print("fuzz: %d ticks, out of bounds %d, below floor %d, inside walls %d, car checks %d" % [total, bad, fell, stuck, cars])

func test_replay() -> void:
	# Same inputs from a copied state must give the same answer (this is what prediction relies on)
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	var held := 0; var worst := 0.0; var mism := 0
	for run_i in 40:
		var cls := run_i % 4
		var a := mk(map.get_spawns(0)[run_i % 8].origin, cls); var cmds: Array[PlayerCmd] = []; var states: Array[PlayerState] = []
		var yaw := rng.randf() * TAU; var x := 0.0; var y := 1.0
		for i in 600:
			if i % 20 == 0: yaw += rng.randf_range(-1.5, 1.5); x = rng.randf_range(-1, 1); y = rng.randf_range(-0.4, 1)
			var c := cmd(i, x, y, yaw, (PlayerCmd.JUMP if rng.randf() < 0.08 else 0) | (PlayerCmd.ABILITY if rng.randf() < 0.04 else 0) | (held & 0xF6), 0.3)
			if i % 17 == 0: held = rng.randi()
			if a.car_on and rng.randf() < 0.995: c.buttons &= ~(PlayerCmd.FIRE | PlayerCmd.ABILITY)
			Sim.step(a, c, defs[cls], w, i, ev)
			cmds.append(c); var st := PlayerState.new(); st.copy_from(a); states.append(st)
		for start in range(0, 560, 40):
			var r := PlayerState.new(); r.copy_from(states[start])
			for k in 30:
				Sim.step(r, cmds[start + 1 + k], defs[cls], w, start + 1 + k, ev)
			var err := r.pos.distance_to(states[start + 30].pos); worst = maxf(worst, err)
			if not r.matches(states[start + 30]): mism += 1
	print("replay: worst error %.6f m, mismatches %d" % [worst, mism])

func perf() -> void:
	var s := mk(Vector3(-16, 0.05, 3)); go(s, 10, 0, 0, 0)
	var t := Time.get_ticks_usec()
	for i in 6000: Sim.step(s, cmd(i, sin(i * 0.05), 1, i * 0.02), defs[0], w, i, ev)
	print("perf: %.1f us per player tick" % ((Time.get_ticks_usec() - t) / 6000.0))

func test_new() -> void:
	for cls in 4:
		var s := mk(Vector3(-27, 0.05, -4), cls); go(s, 20, 0, 0, 0, 0, cls)
		go(s, 60, 0, 1, -PI/2, 0, cls); var walk := s.vel.length()
		s.pos.x = -27; go(s, 50, 0, 1, -PI/2, PlayerCmd.SPRINT, cls); var run_ := s.vel.length(); var sp := s.sprinting
		s.pos.x = -27; go(s, 50, 0, 1, -PI/2, PlayerCmd.SPRINT | PlayerCmd.AIM, cls); var aim := s.vel.length(); var ad := s.aim_amount(defs[cls].primary)
		s.pos.x = -27; go(s, 50, 0, 1, -PI/2, PlayerCmd.CROUCH, cls); var cr := s.vel.length()
		print("%s: walk %.2f sprint %.2f (%s) aim %.2f (%.1f) crouch %.2f eye %.2f" % [defs[cls].display_name, walk, run_, sp, aim, ad, cr, s.eye().y - s.pos.y])
	# crawl through the gap (1.3 m high), refuse to stand up inside
	var s := mk(Vector3(-20.8, 0.05, 12.6)); go(s, 10, 0, 0, 0)
	go(s, 80, 0, 1, PI/2); print("standing at the low gap: x=%.2f (should stay right of -22.6)" % s.pos.x)
	go(s, 46, 0, 1, PI/2, PlayerCmd.CROUCH); print("crouched: x=%.2f" % s.pos.x)
	s.pos.x = -22.7; go(s, 30, 0, 0, 0, 0); print("let go of crouch under the wall: crouch=%d (should stay %d)" % [s.crouch, GameConst.CROUCH_TICKS])
	go(s, 60, 0, 1, PI/2, 0); print("walk on without crouch: x=%.2f crouch=%d" % [s.pos.x, s.crouch])
	# weapon switching and firing
	for cls in 4:
		var d := defs[cls]
		s = mk(Vector3(-24, 0.05, -4), cls); go(s, 40, 0, 0, 0, 0, cls)
		var n := 0; var first := -1
		for i in 180:
			Sim.step(s, cmd(i, 0, 0, 0, PlayerCmd.FIRE), d, w, i, ev)
			if ev.fired: n += 1; if first < 0: first = i
		var left := s.ammo; var slot := s.slot
		Sim.step(s, cmd(0, 0, 0, 0, PlayerCmd.SLOT_LOW), d, w, 0, ev); var pd := s.draw_t
		var pn := 0
		for i in 120:
			Sim.step(s, cmd(i, 0, 0, 0, PlayerCmd.SLOT_LOW | (PlayerCmd.FIRE if i % 4 < 2 else 0)), d, w, i, ev)
			if ev.fired: pn += 1
		var held_n := 0
		for i in 60:
			Sim.step(s, cmd(i, 0, 0, 0, PlayerCmd.SLOT_LOW | PlayerCmd.FIRE), d, w, i, ev)
			if ev.fired: held_n += 1
		print("%s: %d shots in 3 s (ammo %d), pistol ready in %d ticks, %d pistol shots in 2 s clicking, %d when holding" % [d.display_name, n, left, pd, pn, held_n])
	# spread
	for cls in 4:
		var d := defs[cls]; var g := d.primary; s = mk(Vector3(-24, 0.05, -4), cls); go(s, 40, 0, 0, 0, 0, cls)
		var hip := Loadout.spread_degrees(s, g); go(s, 30, 0, 1, -PI/2, PlayerCmd.SPRINT, cls); var spr := Loadout.spread_degrees(s, g)
		go(s, 60, 0, 0, 0, PlayerCmd.AIM, cls); var ads := Loadout.spread_degrees(s, g); go(s, 30, 0, 0, 0, PlayerCmd.AIM | PlayerCmd.CROUCH, cls); var low := Loadout.spread_degrees(s, g)
		print("%s spread: hip %.2f sprinting %.2f aiming %.2f aiming+crouch %.2f" % [d.display_name, hip, spr, ads, low])
	# charge: distance in the open, steering, into a wall
	var bob := defs[1]
	s = mk(Vector3(-27, 0.05, 0), 1); go(s, 20, 0, 0, 0, 0, 1); var at := s.pos
	Sim.step(s, cmd(0, 0, 0, -PI/2, PlayerCmd.ABILITY), bob, w, 0, ev); var n2 := 1; var top := 0.0
	while s.charging and n2 < 200: Sim.step(s, cmd(n2, 0, 0, -PI/2 + n2 * 0.004), bob, w, n2, ev); n2 += 1; top = maxf(top, s.vel.length())
	print("charge: %d ticks, %.1f m, top speed %.1f, crashed %s, cooldown %d" % [n2, at.distance_to(s.pos), top, ev.charge_crashed, s.ability_cd])
	s = mk(Vector3(-24, 0.05, -4), 1); go(s, 20, 0, 0, 0, 0, 1); n2 = 0
	Sim.step(s, cmd(0, 0, 0, PI/2, PlayerCmd.ABILITY), bob, w, 0, ev)
	while s.charging and n2 < 200: Sim.step(s, cmd(n2, 0, 0, PI/2), bob, w, n2, ev); n2 += 1
	print("charge into a wall: ended after %d ticks, crashed %s, x=%.2f" % [n2, ev.charge_crashed, s.pos.x])
	# rc car
	var jim := defs[0]
	s = mk(Vector3(-27, 0.05, 0), 0); go(s, 20, 0, 0, 0)
	Sim.step(s, cmd(0, 0, 0, -PI/2, PlayerCmd.ABILITY), jim, w, 0, ev); var body := s.pos; var log := []
	for i in 200:
		Sim.step(s, cmd(i, 0, 1, -PI/2 + (0.8 if i > 60 else 0.0)), jim, w, i, ev)
		if i % 25 == 0: log.append("(%.1f %.2f %.1f v%.1f)" % [s.car_pos.x, s.car_pos.y, s.car_pos.z, s.car_vel.length()])
	print("car: ", log, " body moved %.3f" % body.distance_to(s.pos))
	go(s, 30, 0, -1, -PI/2 + 0.8); print("car reversing: v=%.2f heading %.2f" % [s.car_vel.dot(Vector3(-sin(s.car_yaw), 0, -cos(s.car_yaw))), s.car_yaw])
	Sim.step(s, cmd(0, 0, 0, 0, PlayerCmd.FIRE), jim, w, 0, ev); print("fire sets it off: %s car_on=%s stow=%d cd=%d fired=%s" % [ev.car_boom, s.car_on, s.stow_t, s.ability_cd, ev.fired])
	var t := 0
	while s.draw_t > 0 or s.stow_t > 0: Sim.step(s, cmd(t, 0, 1, 0), jim, w, t, ev); t += 1
	print("gun back after %d ticks" % t)
	# car up the stairs
	s = mk(Vector3(-3, 0.05, -12.0), 0); go(s, 20, 0, 0, 0); Sim.step(s, cmd(0, 0, 0, PI, PlayerCmd.ABILITY), jim, w, 0, ev); go(s, 120, 0, 1, PI); print("car at stairs (0.375 steps, too high): y=%.2f z=%.2f" % [s.car_pos.y, s.car_pos.z])
	s = mk(Vector3(-15.5, 0.05, 3), 0); go(s, 20, 0, 0, 0); Sim.step(s, cmd(0, 0, 0, -PI/2, PlayerCmd.ABILITY), jim, w, 0, ev); go(s, 80, 0, 1, -PI/2); print("car up the ramp: y=%.2f x=%.2f" % [s.car_pos.y, s.car_pos.x])
	# doors
	var door := w.get_door(1)
	var hit := w.ray(Vector3(-24.6, 1.2, 9), Vector3(-24.6, 1.2, 13), 10); print("closed door stops a bullet: ", hit, " door ", w.ray_door)
	door.open = true; door.opened_at = 50; w.doors_changed()
	print("open door: tick 40 blocked %s, tick 60 blocked %s" % [w.ray(Vector3(-24.6, 1.2, 9), Vector3(-24.6, 1.2, 13), 40), w.ray(Vector3(-24.6, 1.2, 9), Vector3(-24.6, 1.2, 13), 60)])
	door.open = false; door.closed_at = 100; w.doors_changed()
	print("closed again: tick 40 %s, tick 60 %s, tick 101 %s" % [w.ray(Vector3(-24.6, 1.2, 9), Vector3(-24.6, 1.2, 13), 40), w.ray(Vector3(-24.6, 1.2, 9), Vector3(-24.6, 1.2, 13), 60), w.ray(Vector3(-24.6, 1.2, 9), Vector3(-24.6, 1.2, 13), 101)])
	s = mk(Vector3(-24.6, 0.05, 9.2), 0); go(s, 10, 0, 0, 0); go(s, 60, 0, 1, PI); print("walk through a closed door: z=%.2f" % s.pos.z)
