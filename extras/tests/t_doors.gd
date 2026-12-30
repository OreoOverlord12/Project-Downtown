extends SceneTree
# Checks every door on the map: does it stop bullets everywhere while closed, let them through
# while open, and can people walk through it from both sides?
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
func cast(d: SimWorld.Door, x: float, y: float, z0: float, z1: float, tick: float) -> bool:
	var m := d.to_local.affine_inverse(); return w.ray(m * Vector3(x, y, z0), m * Vector3(x, y, z1), tick)
func cmd(seq: int, y: float, yaw: float, buttons := 0) -> PlayerCmd:
	var c := PlayerCmd.new(); c.seq = seq; c.move_y = roundi(y * 127); c.set_look(yaw, 0); c.buttons = buttons; return c
func walk(d: SimWorld.Door, x: float, side: float, team: int, cls: int) -> String:
	var m := d.to_local.affine_inverse(); var s := PlayerState.new(); var from := m * Vector3(x, 0.05, side * 1.1); s.reset(from, defs[cls], team); s.buttons = 0
	var dir := m.basis * Vector3(0, 0, -side); var yaw := atan2(-dir.x, -dir.z); var best := 9.0
	for i in 20: Sim.step(s, cmd(i, 0, yaw), defs[cls], w, i, ev)
	for i in 90:
		Sim.step(s, cmd(i, 1, yaw), defs[cls], w, i, ev); best = minf(best, (d.to_local * s.pos).z * side)
		if best < -0.75: return ""
	return "stops at %.2f (y %.2f)" % [best, (d.to_local * s.pos).y]
func run() -> void:
	await physics_frame; await physics_frame
	w = SimWorld.new(); w.setup(vp.find_world_3d()); map.add_doors(w); map.add_windows(w); map.add_props(w); defs = ClassDef.load_all(); var bad := 0
	for d in w.doors:
		var notes: Array[String] = []; var xs: Array[float] = []; var n := maxi(8, int(d.width / 0.08)); for i in n: xs.append(-d.width * 0.5 + d.width * (i + 0.5) / n)
		var ys: Array[float] = []; for i in 24: ys.append(d.height * (i + 0.5) / 24)
		var leak := 0; var stuck := 0; var total := 0; var where := {}; var early := 0
		for side: float in [1.0, -1.0]:
			d.open = false; d.broken = false; d.opened_at = -1; d.closed_at = 0; w.doors_changed()
			for x in xs:
				for y in ys:
					total += 1
					if not cast(d, x, y, side * 0.4, -side * 0.4, 100): leak += 1
					elif w.ray_door != d.id: early += 1
			d.open = true; d.opened_at = 50; w.doors_changed()
			for x in xs:
				for y in ys:
					if cast(d, x, y, side * 0.4, -side * 0.4, 100):
						stuck += 1; var q := d.to_local * w.ray_pos; var k := "door %d" % w.ray_door if w.ray_door else "wall kind %d" % map.surface_at(w.ray_body, w.ray_part); where[k] = where.get(k, 0) + 1
						if where[k] == 1: where[str(k) + " at"] = q.snapped(Vector3.ONE * 0.01)
		if leak: notes.append("LEAKS while closed %d of %d" % [leak, total])
		if early: notes.append("something else in front %d" % early)
		if stuck: notes.append("BLOCKED while open %d of %d %s" % [stuck, total, where])
		for side: float in [1.0, -1.0]:
			for x: float in ([0.0] if d.width < 1.15 else [0.0, -d.width * 0.5 + 0.5, d.width * 0.5 - 0.5]):
				for team in 2:
					var r := walk(d, x, side, team, 0)
					if team == d.keeps_out:
						if r == "": notes.append("team %d gets in from %+.0f" % [team, side])
					elif r != "": notes.append("team %d can't walk through from %+.0f at x %.2f: %s" % [team, side, x, r])
		var c := d.pos
		print("%2d  %-6s w %.2f h %.2f  at (%.1f, %.1f, %.1f) yaw %4.0f  %s" % [d.id, ["wood", "front", "glass", "swing", "metal"][d.style], d.width, d.height, c.x, c.y, c.z, rad_to_deg(d.yaw), "ok" if notes.is_empty() else "; ".join(notes)]); bad += int(not notes.is_empty())
	print("doors with something to look at: ", bad, " of ", w.doors.size()); w.cleanup(); quit()
