extends SceneTree
# Shotguns: the pattern of the pellets always stays the same size. Moving, jumping, crouching and shooting fast only change where
# its middle goes. Also prints how many pellets hit somebody at different distances, compared with how it was before 0.9.92.
const BEFORE := {"shotgun": [1.75, 1.25], "double": [2.3, 1.7], "autoshot": [2.0, 1.45], "sawedoff": [6.3, 5.0]}
var fails := 0
func ok(w: String, c: bool) -> void: fails += int(not c); print(("ok   " if c else "FAIL ") + w)
func hits(eye: Vector3, dirs: PackedVector3Array, d: ClassDef, away: float) -> float:
	var n := 0
	for v in dirs: if Ballistics.ray_player(eye, v, Vector3(0, 0, -away), d, 0.0) < INF: n += 1
	return float(n) / dirs.size()
func _initialize() -> void:
	var defs := ClassDef.load_all(); var guns: Array[WeaponDef] = []
	for d in defs: for g: WeaponDef in d.primaries + d.secondaries: if g.pellets > 1 and g not in guns: guns.append(g)
	ok("shotguns: %s" % ", ".join(guns.map(func(g: WeaponDef) -> String: return g.display_name)), guns.size() == 4)
	var states := {}
	for n: String in ["standing", "moving", "sprinting", "in the air", "crouching", "aiming", "aiming in the air", "shooting fast"]:
		var s := PlayerState.new(); s.on_ground = not "air" in n; if n == "moving": s.vel = Vector3(5, 0, 0)
		if n == "sprinting": s.sprinting = true
		if n == "crouching": s.crouch = GameConst.CROUCH_TICKS
		if "aiming" in n: s.aim_t = 1000
		if n == "shooting fast": s.heat = 80
		states[n] = s
	for g in guns:
		ok("%s has a pattern: %.2f, and its middle goes up to %.2f off from the hip" % [g.display_name, g.pattern, g.hip_spread], g.pattern > 0.5 and g.aim_spread == 0.0 and g.hip_spread > 0.0)
		var line: Array[String] = []; var same := true; var inside := true; var first := -1.0
		for n: String in states:
			var spread := Loadout.spread_degrees(states[n], g); var widest := 0.0; var furthest := 0.0
			for shot in 400:
				var dirs := Ballistics.directions(0.0, 0.0, Ballistics.shot_seed(3, shot), spread, g.pellets, g.pattern); var mid := Vector2.ZERO; var flat: Array[Vector2] = []
				for v in dirs: flat.append(Vector2(v.x, v.y) / -v.z)
				var turn := Ballistics._hash01(Ballistics.shot_seed(3, shot) * 31 + 7) * TAU; mid = Vector2.from_angle(turn) * sqrt(Ballistics._hash01(Ballistics.shot_seed(3, shot) * 31 + 11)) * tan(deg_to_rad(spread))
				for q in flat: widest = maxf(widest, (q - mid).length())
				var sum := Vector2.ZERO; for q in flat: sum += q / flat.size()
				furthest = maxf(furthest, sum.length())
			var wide := rad_to_deg(atan(widest)); var off := rad_to_deg(atan(furthest)); if first < 0.0: first = wide
			same = same and absf(wide - first) < 0.01 and wide <= g.pattern + 0.001; inside = inside and off <= spread + 0.35 * g.pattern
			line.append("%s %.2f" % [n, spread])
		ok("%s: the pattern is %.2f in every case" % [g.display_name, first], same); ok("     how far its middle goes: " + ", ".join(line), inside)
		for q: Array in [["standing", 0], ["moving", 0], ["in the air", 0], ["aiming", 1]]:
			var s: PlayerState = states[q[0]]; var out := ""
			for away: float in [4.0, 8.0, 12.0, 16.0, 22.0]:
				var sums := [0.0, 0.0]; var none := [0, 0]
				for shot in 300:
					var seed_ := Ballistics.shot_seed(5, shot); var eye := Vector3(0, 1.2, 0); var old: float = BEFORE[g.model][q[1]]; if q[0] == "moving": old *= GameConst.SPREAD_MOVE
					if q[0] == "in the air": old *= GameConst.SPREAD_AIR
					var a := hits(eye, Ballistics.directions(0.0, 0.0, seed_, 0.0, g.pellets, old), defs[0], away); var b := hits(eye, Ballistics.directions(0.0, 0.0, seed_, Loadout.spread_degrees(s, g), g.pellets, g.pattern), defs[0], away)
					sums[0] += a / 3.0; sums[1] += b / 3.0; none[0] += int(a == 0.0); none[1] += int(b == 0.0)
				out += "   %d m: %d%% > %d%%" % [away, roundi(sums[0]), roundi(sums[1])]
			print("       %-11s pellets that hit, before > now: %s" % [q[0], out])
	print("failed: ", fails); quit()
