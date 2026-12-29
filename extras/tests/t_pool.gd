extends Node
# Pools, trampolines and piles of dirt: how deep the water is, that everybody gets in and out on every side, how high people
# bounce, and that nobody slides on a slope.   --map=creekside
var w: SimWorld; var map: GameMap; var ev := SimEvents.new(); var defs := ClassDef.load_all(); var bad := 0; var seq := 0
func check(ok: bool, what: String) -> void: print("  ", "ok   " if ok else "BAD  ", what); bad += int(not ok)
func someone(at: Vector3, cls := 0) -> PlayerState: var s := PlayerState.new(); s.reset(at, defs[cls], GameConst.TEAM_BLUE); return s
func step(s: PlayerState, way: Vector3, buttons := 0, cls := 0) -> void:
	var c := PlayerCmd.new(); seq += 1; c.seq = seq; c.buttons = buttons; var yaw := atan2(-way.x, -way.z) if way != Vector3.ZERO else 0.0
	c.yaw_q = Wire.turn_q(yaw); c.move_y = 127 if way != Vector3.ZERO else 0; ev.clear(); Sim.step(s, c, defs[cls], w, seq, ev)
func _ready() -> void:
	var vp := SubViewport.new(); vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(vp); var which := "creekside"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--map="): which = a.trim_prefix("--map=")
	map = load("res://maps/%s.tscn" % which).instantiate(); vp.add_child(map); await get_tree().physics_frame; await get_tree().physics_frame
	w = SimWorld.new(); w.setup(vp.find_world_3d()); map.add_doors(w); map.add_windows(w); map.add_props(w)
	print(w.pools.size(), " pools"); for o in w.pools: pool(o)
	print(w._bouncy.size(), " trampolines"); for p in w._bouncy: tramp(p)
	slopes(); w.cleanup(); print("pools: ", bad, " problems"); get_tree().quit(1 if bad > 0 else 0)
func pool(o: SimWorld.Pool) -> void:
	print(" %s pool at %.1f %.1f, water at %.2f, %.2f deep" % ["round" if o.round else "dug", o.middle.x, o.middle.z, o.middle.y, o.depth])
	var out := o.to_local.affine_inverse().basis
	for q: Vector2 in ([Vector2.ZERO] if o.round else [Vector2(0, -0.45), Vector2(0, 0.7)]):
		var at := o.middle + out * Vector3(0.0 if o.round else -0.9, 0.6, q.y * o.half.y); var s := someone(at); for i in 150: step(s, Vector3.ZERO)
		var deep := w.water_at(s.pos) - s.pos.y; check(w.water_at(s.pos) == o.middle.y and (deep > 0.7 and deep < 1.1 and s.on_ground if q.y <= 0.0 else Movement.swims(s, w)), "%s: feet %.2f below the water, %s" % ["shallow end" if q.y < 0.0 else ("deep end" if q.y > 0.0 else "in the middle"), deep, "swims" if Movement.swims(s, w) else "stands"])
		var got := 0; var slowest := 0; var stuck: Array[int] = []
		for k in 24:
			var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 24.0); s = someone(at); for i in 90: step(s, Vector3.ZERO)
			var n := 0
			while n < 420 and w.water_at(s.pos) == o.middle.y or (n < 420 and not s.on_ground): step(s, way, PlayerCmd.JUMP); n += 1
			if w.water_at(s.pos) != o.middle.y: got += 1; slowest = maxi(slowest, n)
			else: stuck.append(k * 15)
		check(got == 24, "out of it with jump held: %d of 24 ways, at most %.1f s%s" % [got, slowest / 60.0, "" if stuck.is_empty() else ", not towards %s" % [stuck]])
	if o.round: # from the lawn: over the steps, and with a jump on the other sides
		var into := 0
		for k in 24:
			var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 24.0); var s := someone(o.middle - dir * 4.4 - Vector3(0, 0.7, 0)); var n := 0
			for i in 30: step(s, Vector3.ZERO)
			while n < 300 and w.water_at(s.pos) != o.middle.y: step(s, dir, PlayerCmd.JUMP if n % 50 > 12 and n % 50 < 16 else 0); n += 1
			into += int(w.water_at(s.pos) == o.middle.y)
		print("       in from the lawn with jumps: %d of 24" % into)
	else:
		var s := someone(o.middle + out * Vector3(0, 0.3, -o.half.y - 0.25)); for i in 30: step(s, Vector3.ZERO)
		var n := 0; while n < 200 and not Movement.swims(s, w): step(s, out * Vector3(0, 0, 1)); n += 1
		var there := Movement.swims(s, w); while n < 700 and w.water_at(s.pos) == o.middle.y: step(s, out * Vector3(0, 0, -1)); n += 1
		check(there and w.water_at(s.pos) != o.middle.y, "down the steps, swim, and back up the steps without a jump: %.1f s" % (n / 60.0))
func tramp(p: SimWorld.Prop) -> void:
	var top := p.place * Vector3(0, p.bounds.end.y, 0); var s := someone(top + Vector3(0, 0.05, 0)); for i in 40: step(s, Vector3.ZERO)
	var rest := s.pos.y; var high := 0.0; var bounces := 0; step(s, Vector3.ZERO, PlayerCmd.JUMP)
	for i in 420: step(s, Vector3.ZERO, PlayerCmd.JUMP); high = maxf(high, s.pos.y - rest); bounces += int(ev.bounced > 0.0)
	var after := 0; while after < 900 and not s.on_ground: step(s, Vector3.ZERO); after += 1
	var low := 0; step(s, Vector3.ZERO, PlayerCmd.JUMP); while low < 200 and not s.on_ground: step(s, Vector3.ZERO, PlayerCmd.CROUCH); low += 1
	check(absf(rest - top.y) < 0.1 and high > 2.4 and high < 3.4 and bounces >= 4 and after < 420 and low < 60, "at %.1f %.1f: %d bounces, %.1f m high, at rest %.1f s after letting go, crouching stops it at once (%d)" % [top.x, top.z, bounces, high, after / 60.0, low])
func kept_off(at: Vector3) -> bool: var q := PhysicsPointQueryParameters3D.new(); q.position = at; q.collision_mask = 4; return not map.get_world_3d().direct_space_state.intersect_point(q, 1).is_empty()
func slopes() -> void:
	if map.solids == null: return
	var slid := 0; var n := 0; var some: Array[String] = []; var worst := 0.0; var where := Vector3.ZERO; var rng := RandomNumberGenerator.new(); rng.seed = 3
	for k in map.solids.piece_count():
		if map.solids.layer_of_piece(k) != 1: continue
		var c := map.solids.corners_of(k); var middle := Vector3.ZERO; for q in c: middle += q / c.size()
		for i in 8:
			var a := c[rng.randi() % c.size()].lerp(middle, rng.randf_range(0.1, 0.9))
			if not w.ray_floor(Vector3(a.x, a.y + 3.0, a.z), Vector3(a.x, a.y - 3.0, a.z)): continue
			if "--talk" in OS.get_cmdline_user_args(): print(k, " ", a, " ", w.ray_pos, " ", w.ray_normal, " layer ", map.solids.layer_of_piece(k))
			var steep := rad_to_deg(acos(clampf(w.ray_normal.y, -1.0, 1.0)))
			if steep < 12.0 or steep > 51.0 or w.water_at(w.ray_pos) > w.ray_pos.y + 0.3: continue
			var s := someone(w.ray_pos + Vector3(0, 0.02, 0)); w.use_hull(SimWorld.Hull.STAND, 1); if w.sweep(s.pos + Vector3(0, 0.5, 0), Vector3(0, 0.05, 0)): continue
			if kept_off(s.pos + Vector3(0, 0.6, 0)): continue # a roof that nobody can get onto
			for t in 12: step(s, Vector3.ZERO)
			var from := s.pos; for t in 90: step(s, Vector3.ZERO)
			var gone := s.pos.distance_to(from); n += 1; if gone > 0.03: slid += 1; if some.size() < 14: some.append("%.1f %.1f %.1f: %.2f m, %.0f degrees" % [from.x, from.y, from.z, gone, steep])
			if gone > worst: worst = gone; where = from
	check(slid <= n / 200, "standing on %d places on slopes of 12 to 51 degrees: %d slid away, the furthest %.2f m at %s" % [n, slid, worst, where]); for q in some: print("         ", q)
