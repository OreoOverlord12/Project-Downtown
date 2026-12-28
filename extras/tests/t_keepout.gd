extends SceneTree
# The houses where people start: does anybody of the other team get in, through a broken window or a door?
func _which() -> String: # --map=creekside
	for q in OS.get_cmdline_user_args(): if q.begins_with("--map="): return MapList.of(q.trim_prefix("--map=")).path
	return GameConst.CITY
var w: SimWorld
var defs: Array[ClassDef]
var ev := SimEvents.new()
var map: GameMap
var vp: SubViewport
func _initialize() -> void:
	vp = SubViewport.new(); vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; get_root().add_child(vp)
	map = load(_which()).instantiate(); vp.add_child(map); run.call_deferred()
func cmd(seq: int, y: float, yaw: float, buttons := 0) -> PlayerCmd:
	var c := PlayerCmd.new(); c.seq = seq; c.move_y = roundi(y * 127); c.set_look(yaw, 0); c.buttons = buttons; return c
# runs at the window from "from" meters away on one side and jumps "at" meters before it. Returns how far it got past the glass.
func leap(p: SimWorld.Pane, side: float, from: float, at: float, sprint: bool, cls: int, team: int) -> float:
	var m := p.to_local.affine_inverse(); var dir := m.basis * Vector3(0, 0, -side); var yaw := atan2(-dir.x, -dir.z); var spot := m * Vector3(0, 0, side * from)
	if w.ray_world(m * Vector3(0, 0.2, side * 0.3), spot + Vector3(0, 0.2, 0)): from = maxf(0.6, (m * Vector3(0, 0.2, side * 0.3)).distance_to(w.ray_pos) - 0.15); spot = m * Vector3(0, 0, side * from)
	if not w.ray_floor(spot, spot - Vector3(0, 2.3, 0)): return -9.0 # no floor on this side
	var s := PlayerState.new(); s.reset(w.ray_pos + Vector3(0, 0.02, 0), defs[cls], team); s.buttons = 0; var best := -9.0
	for i in 170:
		var z := (p.to_local * s.pos).z * side; best = maxf(best, -z)
		if best > 0.7: break
		var b := (PlayerCmd.SPRINT if sprint else 0) | (PlayerCmd.JUMP if z < at and i % 8 < 4 and s.on_ground else 0)
		Sim.step(s, cmd(i, 1, yaw, b), defs[cls], w, i, ev)
	return best
## Whose house this belongs to, or -1.
var homes: Array = []
func whose(at: Vector3) -> int:
	if _which() == GameConst.CITY: return -1 if absf(at.x) < 41.5 else (0 if at.x < 0 else 1)
	if homes.is_empty():
		var rooms := {"store": Rect2(-10, -7.5, 20, 15), "four": Rect2(-5.5, -5.5, 11, 11), "garage2": Rect2(-6, -5, 15.5, 10)}
		for h: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://extras/map/creekside.json")).houses:
			if h.team != null: homes.append([Transform3D(Basis(Vector3.UP, deg_to_rad(h.yaw)), Vector3(h.x, 0, h.z)).affine_inverse(), rooms[h.plan], 0 if h.team == "red" else 1])
	for h: Array in homes:
		var q: Vector3 = h[0] * at
		if (h[1] as Rect2).grow(0.3).has_point(Vector2(q.x, q.z)): return h[2]
	return -1
func run() -> void:
	await physics_frame; await physics_frame
	w = SimWorld.new(); w.setup(vp.find_world_3d()); map.add_doors(w); map.add_windows(w); map.add_props(w); defs = ClassDef.load_all(); var bad := 0; var n := 0
	for p in w.panes:
		if whose(p.pos) < 0: continue
		var mine := whose(p.pos); w.set_pane(p, true); n += 1
		for side: float in [1.0, -1.0]:
			for cls: int in [0, 2]:
				var got := leap(p, side, 2.6, 1.3, true, cls, 1 - mine)
				if got > 0.0: bad += 1; print("enemy gets through broken window at ", p.pos, " ", got)
	for d in w.doors:
		if whose(d.pos) < 0 or d.keeps_out < 0: continue
		var out := d.to_local.affine_inverse().basis.z; n += 1
		for sg: float in [1.0, -1.0]:
			var s := PlayerState.new(); var from := d.pos + out * sg * 2.0
			if not w.ray_floor(from + Vector3(0, 1.5, 0), from - Vector3(0, 2, 0)): continue
			s.reset(w.ray_pos + Vector3(0, 0.02, 0), defs[1], d.keeps_out); var dir := -out * sg; var yaw := atan2(-dir.x, -dir.z)
			for k in 150: Sim.step(s, cmd(k, 1, yaw, PlayerCmd.SPRINT), defs[1], w, k, ev)
			var z := (d.to_local * s.pos).z * sg
			if z < 0.0: bad += 1; print("enemy gets through door at ", d.pos, " ", z)
	print("checked ", n, " windows and doors of the houses, enemies get through: ", bad); quit()
