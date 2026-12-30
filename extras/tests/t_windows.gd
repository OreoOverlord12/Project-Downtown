extends SceneTree
# Checks every window: solid while whole, see-through but not shoot-through, open once broken, and big enough to jump through from both sides.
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
func run() -> void:
	await physics_frame; await physics_frame
	w = SimWorld.new(); w.setup(vp.find_world_3d()); map.add_doors(w); map.add_windows(w); map.add_props(w); defs = ClassDef.load_all(); var bad := 0; var small := 0; var jumped := 0
	for p in w.panes:
		var m := p.to_local.affine_inverse(); var notes: Array[String] = []; var leak := 0; var blind := 0; var stuck := 0; var total := 0; var what := {}
		for side: float in [1.0, -1.0]:
			for i in 9:
				for j in 9:
					var q := Vector3(p.width * ((i + 0.5) / 9.0 - 0.5), p.height * ((j + 0.5) / 9.0 - 0.5), side * 0.22); var a := m * q; var b := m * Vector3(q.x, q.y, -q.z); total += 1
					w.set_pane(p, false)
					if not w.ray(a, b, 100): leak += 1
					if w.ray_sight(a, b, 100): blind += 1
					w.set_pane(p, true)
					if w.ray(a, b, 100): stuck += 1; what[map.surface_at(w.ray_body, w.ray_part)] = (p.to_local * w.ray_pos).snapped(Vector3.ONE * 0.01)
		if leak: notes.append("LEAKS %d of %d" % [leak, total])
		if blind > total * 0.12 or stuck > total * 0.12: notes.append("still blocked when broken: %d of %d %s" % [stuck, total, what])
		var team := 0 if p.pos.x < 0 else 1; var fits := p.height > 1.25 and p.kind != 2
		if not fits: small += 1
		else:
			for side: float in [1.0, -1.0]:
				w.set_pane(p, false); var whole := leap(p, side, 2.6, 1.3, true, 0, team); w.set_pane(p, true)
				if whole > -0.3: notes.append("walked through whole glass %.2f" % whole)
				var ok := 0; var tries := 0; var best := -9.0; var floor_here := true
				for sprint in [false, true]:
					for at: float in [0.55, 0.9, 1.3, 1.8]:
						for cls in [0, 1, 2]:
							var r := leap(p, side, 2.6, at, sprint, cls, team); tries += 1; best = maxf(best, r); ok += int(r > 0.7)
							if r == -9.0: floor_here = false
				if floor_here and ok == 0: notes.append("nobody gets through from %s (best %.2f)" % ["outside" if side > 0 else "inside", best])
				elif floor_here and ok < tries * 3 / 4: notes.append("hard to get through from %s: %d of %d" % ["outside" if side > 0 else "inside", ok, tries])
				elif floor_here: jumped += 1
		w.set_pane(p, false)
		if not notes.is_empty(): print("%3d kind %d  %.2f x %.2f  at (%.1f, %.1f, %.1f)  %s" % [p.id, p.kind, p.width, p.height, p.pos.x, p.pos.y, p.pos.z, "; ".join(notes)]); bad += 1
	print("windows ", w.panes.size(), ", too small for people ", small, ", sides you can jump through ", jumped, ", with something to look at ", bad); w.cleanup(); quit()
