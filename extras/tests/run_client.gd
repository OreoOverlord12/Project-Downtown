extends Node
# Automatic player using the real client: --addr= --name= --class= --secs= --mode=fight|walk
var cl: GameClient
var addr := "127.0.0.1:24800"; var pname := "Auto"; var cls := 0; var secs := 40.0; var mode := "fight"; var seed_v := 1; var map := GameConst.CITY
var nav: BotNav
var rng := RandomNumberGenerator.new()
var path := PackedVector3Array(); var pi := 0
var strafe := 1.0; var next_strafe := 0; var see := 0; var err := Vector2.ZERO
var joined_at := 0.0
var jerk_n := 0; var jerk_bad := 0; var worst_jerk := 0.0; var last_pos := {}; var last_vel := {}
var cam_last := Vector3.ZERO; var cam_vlast := Vector3.ZERO; var cam_bad := 0; var cam_n := 0; var cam_worst := 0.0
var result := "no result"; var deaths := 0; var spawns := 0; var hits := 0; var dmg := 0; var kills := 0
func _ready() -> void:
	InputSetup.apply()
	Engine.max_fps = 120
	for a in OS.get_cmdline_user_args():
		var k := a.get_slice("=", 0); var v := a.get_slice("=", 1)
		match k:
			"--addr": addr = v
			"--name": pname = v
			"--class": cls = int(v)
			"--secs": secs = float(v)
			"--mode": mode = v
			"--seed": seed_v = int(v)
			"--map": map = v
			"--freeze": freeze = float(v)
	rng.seed = seed_v
	cl = GameClient.new()
	cl.map_path = map
	add_child(cl)
	cl.joined.connect(func() -> void: joined_at = ViewClock.now(); print("[%s] joined after %d ms" % [pname, Time.get_ticks_msec()]); cl.deploy(cls))
	cl.closed.connect(func(r: String) -> void: result = "closed: " + r; finish())
	cl.died.connect(func(_a: String, _b: int, _c: int) -> void: deaths += 1)
	cl.spawned.connect(func() -> void: spawns += 1; path.clear(); last_pos.clear(); cam_last = Vector3.ZERO)
	cl.hit.connect(func(a: int, f: int, _s: Vector3, early: bool) -> void:
		if not early: hits += 1; dmg += a
		if f & Protocol.HIT_KILL: kills += 1)
	go.call_deferred()
func go() -> void:
	var ap := GameClient.split_address(addr)
	cl.join(ap[0], ap[1], pname, cls)
	cl.input_override = drive
	await get_tree().physics_frame
	nav = BotNav.new(); nav.build(cl.map)
	if freeze > 0.0:
		await get_tree().create_timer(6.0).timeout
		print("[%s] freezing for %.0f s" % [pname, freeze]); OS.delay_msec(int(freeze * 1000)); print("[%s] back, status %d" % [pname, cl.status])
	await get_tree().create_timer(secs).timeout
	result = "ok"
	finish()
var done := false
var freeze := 0.0
var fixes_seen := 0; var uses := 0; var was := false; var top_speed := 0.0; var cars := 0; var decoys := 0; var slams := 0; var doors := 0; var doors_now := 0; var fix_kinds := {}
func _physics_process(_d: float) -> void:
	if cl == null or cl.status != GameClient.Status.PLAYING: return
	if cl.stat_corrections != fixes_seen:
		fixes_seen = cl.stat_corrections
		if fixes_seen < 12: print("[%s] fix at %d: %s" % [pname, cl.seq, cl.stat_last_fix])
	var on := cl.state.ability_t > 0
	if on and not was: uses += 1
	was = on
	if cl.alive and not cl.state.car_on: top_speed = maxf(top_speed, Vector2(cl.state.vel.x, cl.state.vel.z).length())
	decoys = maxi(decoys, cl._decoys.size())
	for r in cl.remotes.values(): if r.car_shown(): cars += 1
	var n := 0
	for d in cl.world.doors: if d.open or d.broken: n += 1
	if n > doors_now: doors += n - doors_now
	doors_now = n
func finish() -> void:
	if done: return
	done = true
	var t := maxf(ViewClock.now() - joined_at, 0.1)
	print("[%s] %s | uses %d top speed %.1f, saw car %d ticks, decoys %d, doors %d | ping %.0f loss %.1f%% view-delay %.0f ms jitter %.0f | fixes %.1f/min worst %.2f m | early hits %d confirmed %d | hits %d dmg %d K%d D%d spawns %d | others: rough %d/%d worst %.2f | own view: rough %d/%d worst %.3f" % [pname, result, uses, top_speed, cars, decoys, doors, cl.ping_ms, cl.loss_percent, cl.clock.delay * 1000, cl.clock.jitter * 1000, cl.stat_corrections * 60.0 / t, cl.stat_correction_size, cl.stat_early_hits, cl.stat_confirmed_hits, hits, dmg, kills, deaths, spawns, jerk_bad, jerk_n, worst_jerk, cam_bad, cam_n, cam_worst])
	cl.leave()
	if nav: nav.cleanup()
	await get_tree().create_timer(0.1).timeout
	get_tree().quit()
var car_until := 0
func drive(c: GameClient, cmd: PlayerCmd) -> void:
	if not c.alive or nav == null: return
	var s := c.state
	var d := c.defs[c.class_index]
	var g := d.weapon(s.slot)
	if s.car_on:
		if car_until == 0: car_until = c.seq + rng.randi_range(60, 600)
		if path.is_empty() or c.seq % 90 == 0: path = nav.path(c.my_team(), s.car_pos, nav.random_point(c.my_team())); pi = 0
		while pi < path.size():
			var w := path[pi] - s.car_pos
			if w.x * w.x + w.z * w.z < 0.3: pi += 1; continue
			c.yaw = lerp_angle(c.yaw, atan2(-w.x, -w.z), 0.2); break
		cmd.move_y = 127
		if c.seq >= car_until: cmd.buttons |= PlayerCmd.FIRE
		if rng.randf() < 0.01: cmd.buttons |= PlayerCmd.JUMP
		return
	car_until = 0
	var eye := s.eye()
	var target: RemotePlayer = null; var best := 60.0
	if mode == "fight":
		for r: RemotePlayer in c.remotes.values():
			if not r.shown or r.team == c.my_team(): continue
			var dist := eye.distance_to(r.shown_pos)
			if dist < best and not c.world.ray(eye, r.shown_pos + Vector3(0, 0.9, 0), 1e9): best = dist; target = r
	var move := Vector3.ZERO
	if target:
		see += 1
		var gap := target.shown_pos + Vector3(0, 0.95 - 0.25 * target.shown_crouch, 0) - eye
		if c.seq % 15 == 0: err = Vector2(rng.randfn(0, 0.02), rng.randfn(0, 0.015))
		c.yaw = lerp_angle(c.yaw, atan2(-gap.x, -gap.z) + err.x - c._kick.x, 0.35)
		c.pitch = lerpf(c.pitch, atan2(gap.y, Vector2(gap.x, gap.z).length()) + err.y - c._kick.y, 0.35)
		if see > 10 and (g.automatic or c.seq % 6 < 3): cmd.buttons |= PlayerCmd.FIRE
		if best > 6.0 or g.scope: cmd.buttons |= PlayerCmd.AIM
		if c.seq > next_strafe:
			next_strafe = c.seq + rng.randi_range(20, 70); strafe = [-1.0, 1.0][rng.randi() % 2]; low = rng.randf() < 0.3
			c._want = [0, 0, 0, 0, 0, 0, 1, 1, 2, 3][rng.randi() % 10]
		move = Vector3(gap.x, 0, gap.z).normalized().cross(Vector3.UP) * strafe
		if low: cmd.buttons |= PlayerCmd.CROUCH
	else:
		see = 0
		if pi >= path.size(): path = nav.path(c.my_team(), s.pos, nav.random_point(c.my_team())); pi = 0
		while pi < path.size():
			var w := path[pi] - s.pos
			if w.x * w.x + w.z * w.z < 0.4: pi += 1; continue
			w.y = 0; move = w.normalized(); break
		if move != Vector3.ZERO: c.yaw = lerp_angle(c.yaw, atan2(-move.x, -move.z), 0.2)
		c.pitch *= 0.9
		if c.seq % 400 == 0: path.clear()
		if c.seq % 240 < 170: cmd.buttons |= PlayerCmd.SPRINT
	if rng.randf() < 0.01: cmd.buttons |= PlayerCmd.JUMP
	if rng.randf() < 0.006: cmd.buttons |= PlayerCmd.GRENADE
	if c.seq % 500 == 60: cl.say_chat("hello %d from %s" % [c.seq, pname], c.seq % 1000 == 60)
	if rng.randf() < (0.008 if cl.defs[0].ability_cooldown > 3.0 else 0.05): cmd.buttons |= PlayerCmd.ABILITY
	var l := move.rotated(Vector3.UP, -c.yaw)
	cmd.move_x = clampi(roundi(l.x * 127), -127, 127); cmd.move_y = clampi(roundi(-l.z * 127), -127, 127)
var low := false
func _process(dt: float) -> void:
	if cl == null or done or cl.status != GameClient.Status.PLAYING or ViewClock.now() - joined_at < 4.0: return
	# How evenly do things move on screen? "rough" = speed changed by more than 6 m/s between frames
	for r: RemotePlayer in cl.remotes.values():
		if not r.shown: last_pos.erase(r.id); last_vel.erase(r.id); continue
		if last_pos.has(r.id):
			var v: Vector3 = (r.shown_pos - last_pos[r.id]) / maxf(dt, 0.004)
			if last_vel.has(r.id):
				var j: float = (v - last_vel[r.id]).length()
				jerk_n += 1; worst_jerk = maxf(worst_jerk, j)
				if j > 6.0: jerk_bad += 1
			last_vel[r.id] = v
		last_pos[r.id] = r.shown_pos
	if cl.alive and not cl.state.car_on:
		var p := cl.camera.position
		if cam_last != Vector3.ZERO:
			var v := (p - cam_last) / maxf(dt, 0.004)
			var j := (v - cam_vlast).length()
			cam_n += 1; cam_worst = maxf(cam_worst, j)
			if j > 6.0: cam_bad += 1
			cam_vlast = v
		cam_last = p
