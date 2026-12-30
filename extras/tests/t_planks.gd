extends Node
# Every plank between two balconies on Creekside, both ways, and both spiral stairs: from the ground over the landing onto the
# balcony, and down again. With all classes, walking and running, also a little off the middle.
var w: SimWorld; var ev := SimEvents.new(); var defs := ClassDef.load_all(); var bad := 0; var seq := 0
func check(ok: bool, what: String) -> void: print("  ", "ok   " if ok else "BAD  ", what); bad += int(not ok)
func step(s: PlayerState, way: Vector3, d: ClassDef, buttons := 0) -> void:
	var c := PlayerCmd.new(); seq += 1; c.seq = seq; c.buttons = buttons; way.y = 0.0; var yaw := atan2(-way.x, -way.z) if way != Vector3.ZERO else 0.0
	c.yaw_q = Wire.turn_q(yaw); c.move_y = 127 if way != Vector3.ZERO else 0; ev.clear(); Sim.step(s, c, d, w, seq, ev)
func ground(p: Vector3, from: float) -> float: return w.ray_pos.y if w.ray_floor(Vector3(p.x, from, p.z), Vector3(p.x, -3.0, p.z)) else -99.0
## Walks along the points. Says how long it took, how low and how high it went, or where it got stuck.
func walk(way: Array, from: float, d: ClassDef, close := 0.28) -> Dictionary:
	var s := PlayerState.new(); var a: Vector3 = way[0]; s.reset(Vector3(a.x, ground(a, from) + 0.05, a.z), d, GameConst.TEAM_BLUE); for i in 20: step(s, Vector3.ZERO, d)
	var low := s.pos.y; var high := s.pos.y; var ticks := 0
	for k in range(1, way.size()):
		var goal: Vector3 = way[k]; var n := 0
		while n < 420 and Vector2(goal.x - s.pos.x, goal.z - s.pos.z).length() > close: step(s, goal - s.pos, d); n += 1; low = minf(low, s.pos.y); high = maxf(high, s.pos.y)
		ticks += n
		if n >= 420: return {"ok": false, "at": s.pos, "k": k, "low": low, "high": high, "end": s.pos.y}
	return {"ok": true, "secs": ticks / 60.0, "low": low, "high": high, "end": s.pos.y}
func _ready() -> void:
	var vp := SubViewport.new(); vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(vp)
	var map: GameMap = load("res://maps/creekside.tscn").instantiate(); vp.add_child(map); await get_tree().physics_frame; await get_tree().physics_frame
	w = SimWorld.new(); w.setup(vp.find_world_3d()); map.add_doors(w); map.add_windows(w); map.add_props(w)
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://extras/map/creekside.json"))
	for q: Array in plan.planks:
		var a := Vector3(q[0][0], 0, q[0][1]); var b := Vector3(q[1][0], 0, q[1][1]); var along := (b - a).normalized(); var side := along.cross(Vector3.UP); print(" plank %.0f %.0f to %.0f %.0f, %.1f m" % [a.x, a.z, b.x, b.z, a.distance_to(b)])
		for d in defs:
			var worst := ""; var fine := 0; var n := 0
			for off: float in [-0.3, 0.0, 0.3]:
				for back in 2:
					var way := [a, a.lerp(b, 0.15) + side * off, a.lerp(b, 0.85) + side * off, b - along * 0.6]; if back == 1: way.reverse()
					var r := walk(way, 5.2, d); n += 1
					if r.ok and r.low > 2.9 and r.high < 3.9: fine += 1
					else: worst += " | off %.1f %s: %s" % [off, "back" if back == 1 else "there", r]
			check(fine == n, "%s: %d of %d ways across%s" % [d.display_name, fine, n, worst])
	for i in plan.houses.size():
		var h: Dictionary = plan.houses[i]; if i != 9 and i != 22: continue
		var t := Transform3D(Basis(Vector3.UP, deg_to_rad(h.yaw)), Vector3(h.x, 0.12, h.z)); var flip := -1.0 if h.mirror else 1.0; var x := -0.25 * flip; var sg := 1.0 if x < 0.0 else -1.0
		var pole := Vector3(x, 0, -8.0); var top := PI if sg > 0.0 else 0.0; var begin := top - deg_to_rad(430.0) * sg
		var on := func(ang: float, r: float) -> Vector3: return t * (pole + Vector3(r * cos(ang), 0, -r * sin(ang)))
		print(" spiral of house %d" % i)
		for d in defs:
			for r: float in [0.62, 0.80, 0.95]:
				var way: Array = [on.call(begin - sg * 0.9, r + 0.35), on.call(begin - sg * 0.15, r)]
				for k in range(1, 25): way.append(on.call(begin + deg_to_rad(430.0) * sg * k / 24.0, r))
				way.append_array([t * (pole + Vector3(-sg * 1.05, 0, 0.68)), t * (pole + Vector3(-sg * 2.6, 0, 0.7)), t * (pole + Vector3(-sg * 5.0, 0, 0.7))])
				var up := walk(way, 1.6, d, 0.22); var down_way := way.duplicate(); down_way.reverse(); var down := walk(down_way, 5.2, d, 0.22)
				check(up.ok and up.end > 3.1 and down.ok and down.end < 0.7, "%s, %.2f m from the pole: up %s, down %s" % [d.display_name, r, "%.1f s" % up.secs if up.ok else str(up), "%.1f s" % down.secs if down.ok else str(down)])
	w.cleanup(); print("planks: ", bad, " problems"); get_tree().quit(1 if bad > 0 else 0)
