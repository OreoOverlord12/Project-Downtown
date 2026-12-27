extends SceneTree
# Runs people into every railing, from both sides and at different angles, and off the sides of every staircase.
var w: SimWorld; var defs: Array[ClassDef]; var ev := SimEvents.new(); var map: GameMap; var vp: SubViewport
func _initialize() -> void:
	vp = SubViewport.new(); vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; get_root().add_child(vp)
	map = load(GameConst.CITY).instantiate(); vp.add_child(map); run.call_deferred()
func go(from: Vector3, dir: Vector3, cls: int, each: Callable, jump := false) -> void:
	var s := PlayerState.new(); s.reset(from, defs[cls], 0); s.buttons = 0; var yaw := atan2(-dir.x, -dir.z)
	for i in 100:
		var c := PlayerCmd.new(); c.seq = i; c.move_y = 127; c.set_look(yaw, 0); c.buttons = PlayerCmd.SPRINT | (PlayerCmd.JUMP if jump and i % 20 == 10 else 0); Sim.step(s, c, defs[cls], w, i, ev)
		if each.call(s.pos): return
func run() -> void:
	await physics_frame; await physics_frame
	w = SimWorld.new(); w.setup(vp.find_world_3d()); map.add_doors(w); map.add_windows(w); map.add_props(w); defs = ClassDef.load_all()
	var rails: Array = JSON.parse_string(FileAccess.get_file_as_string("/home/claude/art/out/city.json")).rails; var all := 0; var bad_all := 0
	for r: Array in rails:
		var a := Vector3(r[1], r[2], r[3]); var b := Vector3(r[4], r[5], r[6]); var flat := Vector3(b.x - a.x, 0, b.z - a.z); var L := flat.length(); var e := flat / L; var n := e.cross(Vector3.UP); var tries := 0; var bad := 0; var worst := ""
		if r[0] == "rail":
			for t: float in [0.12, 0.3, 0.5, 0.7, 0.88]:
				for side: float in [1.0, -1.0]:
					var from := a + e * L * t + n * side * 1.0
					if not w.ray_floor(from + Vector3(0, 0.6, 0), from - Vector3(0, 0.5, 0)) or w.ray_world(from + Vector3(0, 1.0, 0), a + e * L * t + Vector3(0, 1.0, 0) + n * side * 0.1): continue
					var start := w.ray_pos if false else Vector3(from.x, a.y + 0.03, from.z)
					for ang: float in [-55.0, 0.0, 55.0]:
						for cls: int in [0, 1, 2]:
							tries += 1; var dir := (-n * side).rotated(Vector3.UP, deg_to_rad(ang)); var got := {"x": false, "p": Vector3.ZERO}
							go(start, dir, cls, func(p: Vector3) -> bool:
								var q := p - a; var al := q.dot(e)
								if al > 0.0 and al < L and q.dot(n) * side < -0.05 and p.y < a.y + 0.7: got.x = true; got.p = p
								return got.x)
							if got.x: bad += 1; worst = "from %s to %s" % [start.snapped(Vector3.ONE * 0.1), (got.p as Vector3).snapped(Vector3.ONE * 0.1)]
		else:
			var rise := b.y - a.y; var width: float = r[7]; var sg: float = r[8]; var side := n * sg # local +x of the stairs
			for t: float in [0.08, 0.2, 0.35, 0.5, 0.65, 0.8, 0.93]:
				var start := a + e * L * t + Vector3(0, rise * t + 0.06, 0)
				for ang: float in [-60.0, 0.0, 60.0]:
					for cls: int in [0, 1, 2]:
						tries += 1; var dir := side.rotated(Vector3.UP, deg_to_rad(ang)); var got := {"x": false, "p": Vector3.ZERO}
						go(start, dir, cls, func(p: Vector3) -> bool:
							var q := p - a; var al := q.dot(e) / L; var off := q.dot(side)
							if al > 0.02 and al < 0.98 and off > width * 0.5 + 0.1 and p.y < a.y + rise * al + 0.6: got.x = true; got.p = p
							return got.x)
						if got.x: bad += 1; worst = "from %s to %s" % [start.snapped(Vector3.ONE * 0.1), (got.p as Vector3).snapped(Vector3.ONE * 0.1)]
		all += tries; bad_all += bad
		print("%-6s %s .. %s  %s: %d tries, got through %d %s" % [r[0], a.snapped(Vector3.ONE * 0.1), b.snapped(Vector3.ONE * 0.1), ("side %d" % int(r[8])) if r[0] == "stairs" else "", tries, bad, worst])
	print("railings: %d tries, got through %d" % [all, bad_all]); quit()
