extends Node
# The roofs people can get onto on Creekside: walks up every way, over the ridge and down again on the other side, looks how many
# sides each roof can be shot at from, and whether the bots' map reaches it.   --map=creekside --houses=[[kind,x,z,yaw,mirror],...]
const WAYS := { # in the house's own plan: x, z, 1 = with a jump where it's needed
	"duplex14": [[3.7, 2.9, 0], [3.8, 0.7, 0], [5.6, 0.35, 0], [6.55, 0.0, 0], [6.55, 1.2, 0], [6.55, 5.1, 0], [4.3, 5.1, 0], [2.6, 0.0, 0], [2.6, -4.2, 0]],
	"duplex30": [[-3.7, 2.9, 0], [-3.8, 0.7, 0], [-5.6, 0.35, 0], [-6.55, 0.0, 0], [-6.55, 1.2, 0], [-6.55, 5.1, 0], [-4.3, 5.1, 0], [-2.6, 0.0, 0], [-2.6, -4.2, 0]],
	"garage2": [[2.6, 4.25, 0], [4.5, 4.25, 0], [4.6, 2.9, 0], [8.95, 2.9, 0], [8.95, 4.28, 0], [7.6, 4.28, 0], [2.9, 4.2, 0], [0.5, 0.0, 0], [0.5, -3.9, 0]],
	"cottage29": [[-1.0, -5.76, 0], [0.4, -5.76, 0], [3.9, -5.76, 0], [4.0, -4.1, 0], [3.75, 0.0, 0], [3.7, 3.9, 0]],
	"cottage10": [[1.9, -9.6, 0], [3.35, -10.15, 1], [4.45, -9.6, 1], [4.45, -5.6, 0], [4.3, -4.0, 0], [3.2, -3.0, 0], [2.2, 0.0, 0], [2.2, 3.9, 0]]}
const CLIMB := [10, 14, 17, 27, 29, 30]
var w: SimWorld; var map: GameMap; var ev := SimEvents.new(); var defs := ClassDef.load_all(); var bad := 0; var seq := 0
func check(ok: bool, what: String) -> void: print("  ", "ok   " if ok else "BAD  ", what); bad += int(not ok)
func step(s: PlayerState, way: Vector3, buttons := 0) -> void:
	var c := PlayerCmd.new(); seq += 1; c.seq = seq; c.buttons = buttons; way.y = 0.0; var yaw := atan2(-way.x, -way.z) if way != Vector3.ZERO else 0.0
	c.yaw_q = Wire.turn_q(yaw); c.move_y = 127 if way != Vector3.ZERO else 0; ev.clear(); Sim.step(s, c, defs[0], w, seq, ev)
func _ready() -> void:
	var which := "creekside"; var homes: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="): which = a.trim_prefix("--map=")
		if a.begins_with("--houses="): homes = JSON.parse_string(a.trim_prefix("--houses="))
	if homes.is_empty():
		var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://extras/map/creekside.json")); var i := 0
		for h: Dictionary in plan.houses:
			if i in CLIMB: homes.append([h.plan if h.plan == "garage2" else "%s%d" % [h.plan, i], h.x, h.z, h.yaw, h.mirror])
			i += 1
	var vp := SubViewport.new(); vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(vp)
	map = load("res://maps/%s.tscn" % which).instantiate(); vp.add_child(map); await get_tree().physics_frame; await get_tree().physics_frame
	w = SimWorld.new(); w.setup(vp.find_world_3d()); map.add_doors(w); map.add_windows(w); map.add_props(w)
	for d in w.doors: d.open_now(1) if d.has_method("open_now") else null
	for h: Array in homes: roof(h)
	w.cleanup(); print("roofs: ", bad, " problems"); get_tree().quit(1 if bad > 0 else 0)
func roof(h: Array) -> void:
	var t := Transform3D(Basis(Vector3.UP, deg_to_rad(h[3])), Vector3(h[1], 0.12, h[2])); var flip := -1.0 if h[4] else 1.0; var way: Array = WAYS[h[0]]
	print(" %s at %.0f %.0f" % [h[0], h[1], h[2]]); var up := 0.4 if h[0].begins_with("cottage") else 4.0
	var at := func(q: Array) -> Vector3: return t * Vector3(q[0] * flip, 0.0, q[1])
	var s := PlayerState.new(); s.reset(at.call(way[0]) + Vector3(0, up, 0), defs[0], GameConst.TEAM_BLUE); for i in 30: step(s, Vector3.ZERO)
	var ticks := 0; var top := 0.0; var ok := true
	for k in range(1, way.size()):
		var goal: Vector3 = at.call(way[k]); var n := 0
		while n < 360 and Vector2(goal.x - s.pos.x, goal.z - s.pos.z).length() > 0.3: step(s, goal - s.pos, PlayerCmd.JUMP if way[k][2] == 1 and n % 40 > 10 and n % 40 < 14 else 0); n += 1
		ticks += n; top = maxf(top, s.pos.y)
		if n >= 360: ok = false; print("       stuck at %s on the way to point %d, %s" % [t.affine_inverse() * s.pos, k, way[k]]); break
	check(ok and top > (4.6 if h[0].begins_with("cottage") else 7.8), "up and over the ridge in %.1f s, highest %.2f m" % [ticks / 60.0, top])
	if not ok: return
	# standing still on both slopes and on the ridge
	var slid := 0.0
	for q: Array in way.slice(-2): 
		var p := PlayerState.new(); var g: Vector3 = at.call(q); p.reset(Vector3(g.x, 9.5, g.z), defs[0], GameConst.TEAM_BLUE); for i in 80: step(p, Vector3.ZERO)
		var from := p.pos; for i in 90: step(p, Vector3.ZERO)
		slid = maxf(slid, p.pos.distance_to(from))
	check(slid < 0.02, "nobody slides off (%.3f m)" % slid)
	# from how many of twelve sides can somebody on the ridge be shot, from the ground or from a window upstairs within 45 m?
	var eye: Vector3 = at.call(way[-2]); eye.y = top + 1.3; var sides := 0; var low: Array[int] = []
	for k in 12:
		var seen := 0
		for a in 5:
			for far in range(8, 46, 3):
				var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * (k + (a + 0.5) / 5.0) / 12.0); var q := eye + dir * far; q.y = 0.0
				if w.ray_floor(Vector3(q.x, 2.2, q.z), Vector3(q.x, -3.0, q.z)) and w.ray_pos.y < 0.7 and not w.ray_floor(eye, w.ray_pos + Vector3(0, 1.5, 0)): seen += 1
		sides += int(seen > 0); if seen == 0: low.append(k * 30)
	check(sides >= 9, "can be shot at from the ground from %d of 12 sides%s" % [sides, "" if low.is_empty() else ", not from %s degrees" % [low]])
	# over the edge: where do people end up?
	var fell := 0; var stuck := 0
	for k in 16:
		var p := PlayerState.new(); p.reset(eye - Vector3(0, 1.2, 0), defs[0], GameConst.TEAM_BLUE); var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 16.0); var n := 0
		while n < 420 and (p.pos.y > 1.0 or not p.on_ground): step(p, dir, PlayerCmd.JUMP if n % 60 > 30 and n % 60 < 34 else 0); n += 1
		for i in 70: step(p, Vector3.ZERO)
		fell += int(p.pos.y < 1.0); stuck += int(not p.on_ground)
	print("       over the edge in 16 directions: %d on the ground afterwards, %d hang somewhere" % [fell, stuck]); bad += stuck
