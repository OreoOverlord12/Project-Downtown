extends SceneTree
# godot --headless --path . --script extras/tests/t_slide.gd
# Sliding, and Bob's charge: how far, how fast, how quickly it turns, and that prediction agrees.
var w: SimWorld
var defs: Array[ClassDef]
var ev := SimEvents.new()
var bad := 0
const J := PlayerCmd.JUMP; const S := PlayerCmd.SPRINT; const C := PlayerCmd.CROUCH; const A := PlayerCmd.ABILITY
func _initialize() -> void:
	var vp := SubViewport.new(); vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; get_root().add_child(vp)
	var map: GameMap = load(GameConst.CITY).instantiate(); vp.add_child(map); go.call_deferred(vp, map)
func check(what: String, ok: bool, more := "") -> void:
	if not ok: bad += 1
	print("%s %s  %s" % ["ok " if ok else "BAD", what, more])
var free := Vector3.ZERO # a place with 30 clear meters towards +x
func find_free() -> void:
	for z in range(-26, 27, 2):
		for x in range(-46, 20, 4):
			var s := mk(1, Vector3(x, 0.05, z)); var from := s.pos; var level := s.on_ground and absf(from.y) < 0.2
			for i in 330: run(s, 1, S)
			if level and s.pos.x - from.x > 31.0 and absf(s.pos.z - from.z) < 0.1 and absf(s.pos.y - from.y) < 0.02: free = from; print("clear lane from ", from); return
func mk(cls: int, pos := free) -> PlayerState:
	var s := PlayerState.new(); s.reset(pos, defs[cls], 0); s.buttons = 0; s.ability_cd = 0
	for i in 10: run(s, cls, 0)
	return s
func run(s: PlayerState, cls: int, buttons: int, y := 1.0, yaw := -PI / 2) -> void:
	var c := PlayerCmd.new(); c.move_y = roundi(y * 127) if buttons >= 0 else 0; c.buttons = maxi(buttons, 0); c.set_look(yaw, 0.0); Sim.step(s, c, defs[cls], w, 0, ev)
func flat(s: PlayerState) -> float: return Vector2(s.vel.x, s.vel.z).length()
func go(vp: SubViewport, map: GameMap) -> void:
	await physics_frame; await physics_frame
	w = SimWorld.new(); w.setup(vp.find_world_3d()); map.add_doors(w); map.add_windows(w); map.add_props(w); defs = ClassDef.load_all()
	find_free()
	for cls in 4:
		var s := mk(cls); for i in 40: run(s, cls, S)
		var top := flat(s); var from := s.pos; run(s, cls, S | C); var began := ev.slid; var first := flat(s); var n := 1
		while s.slide_t > 0 and n < 200: run(s, cls, S | C); n += 1
		var far := s.pos.distance_to(from); var end := flat(s); for i in 20: run(s, cls, S | C)
		var who := defs[cls].display_name
		if cls == 1: check(who + " just crouches", not began and s.crouch == 10 and n == 1)
		else: check(who + " slides", began and first > top * 1.1 and n > 55 and n < 65 and end < 3.4 and s.crouch == 10 and not s.sprinting, "%.1f -> %.1f -> %.1f m/s in %d ticks, %.1f m" % [top, first, end, n, far])
	# again only after a pause
	var s := mk(0); for i in 40: run(s, 0, S)
	run(s, 0, S | C); for i in 20: run(s, 0, S | C)
	run(s, 0, S | J); check("jumping ends it and keeps the speed", s.slide_t == 0 and not s.on_ground and flat(s) > 5.5, "%.1f m/s" % flat(s))
	while not s.on_ground: run(s, 0, S)
	for i in 6: run(s, 0, S)
	run(s, 0, S | C); check("not right after the last one", not ev.slid)
	for i in 80: run(s, 0, S)
	run(s, 0, S | C); check("but a moment later", ev.slid)
	# letting go early
	s = mk(2); for i in 40: run(s, 2, S)
	var n := 0; run(s, 2, S | C)
	while s.slide_t > 0 and n < 99: run(s, 2, S); n += 1
	for i in 15: run(s, 2, S)
	check("a tap is a short slide, then running on", n > 10 and n < 18 and s.crouch == 0 and s.sprinting, "%d ticks" % n)
	# out of a jump
	s = mk(0); for i in 40: run(s, 0, S)
	run(s, 0, S | J); for i in 10: run(s, 0, S)
	var slid := false
	for i in 60:
		run(s, 0, S | C); slid = slid or ev.slid
	check("landing with crouch held slides", slid)
	s = mk(0); for i in 40: run(s, 0, 0)
	run(s, 0, C); check("walking and crouching doesn't slide", not ev.slid)
	s = mk(0); s.slides = false; for i in 40: run(s, 0, S)
	run(s, 0, S | C); check("bots don't slide", not ev.slid)
	# into a wall
	var stuck := 0
	for k in 12:
		s = mk(0); for i in 30: run(s, 0, S, 1.0, k * 0.5)
		run(s, 0, S | C, 1.0, k * 0.5); for i in 70: run(s, 0, S | C, 1.0, k * 0.5)
		if s.slide_t > 0: stuck += 1
	check("always ends", stuck == 0)
	# --- Bob
	s = mk(1); var from := s.pos; run(s, 1, A); check("the charge starts", s.charging); var t := 1; var fast := 0.0
	while s.charging and t < 400: run(s, 1, 0); fast = maxf(fast, flat(s)); t += 1
	check("speed and length", absf(fast - 9.8) < 0.1 and t >= 59 and t <= 62, "%.2f m/s for %d ticks, %.1f m" % [fast, t, s.pos.distance_to(from)])
	s = mk(1); run(s, 1, A); for i in 5: run(s, 1, 0)
	var y0 := s.charge_yaw; for i in 30: run(s, 1, 0, 1.0, PI / 2 + 0.01)
	var turned := absf(wrapi(s.charge_yaw - y0, -32768, 32768)) * 360.0 / 65536.0; check("turns as fast as the mouse", turned > 90.0, "%.1f degrees in half a second" % turned)
	s = mk(1); run(s, 1, A); var jumped := false
	for i in 60:
		run(s, 1, J if i % 6 < 3 else 0); jumped = jumped or ev.jumped or s.vel.y > 1.0
	check("no jumping while charging", not jumped)
	while s.charging: run(s, 1, 0)
	for i in 3: run(s, 1, 0)
	run(s, 1, J); check("jumps again afterwards", ev.jumped)
	s = mk(1); run(s, 1, J); for i in 4: run(s, 1, 0)
	run(s, 1, A); check("no charge out of a jump", not s.charging and ev.ability_denied and s.ability_cd == 0)
	# --- what the network carries is everything there is
	var rng := RandomNumberGenerator.new(); rng.seed = 5; var off := 0; var slides := 0
	for round_ in 60:
		var cls := round_ % 5; var a := mk(cls); var b := PlayerState.new(); b.slides = a.slides; var keys := 0; var yaw := rng.randf() * TAU
		for i in 300:
			if rng.randf() < 0.08: keys = [S, S | C, S | J, C, S | A, 0, S][rng.randi() % 7]
			yaw += rng.randf_range(-0.05, 0.05)
			if i % 50 == 0:
				var wire := StreamPeerBuffer.new(); a.write(wire); wire.seek(0); b.reset(a.pos, defs[cls], a.team); b.read(wire)
			run(a, cls, keys, 1.0, yaw); slides += int(ev.slid); run(b, cls, keys, 1.0, yaw)
			if not a.matches(b): off += 1
	check("the server and the player's own game agree", off == 0, "%d slides, %d differences" % [slides, off])
	print("t_slide failed ", bad); w.cleanup(); quit()
