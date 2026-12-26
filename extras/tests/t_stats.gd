extends SceneTree
# Prints what LogStats says about all pages in the logbook, as JSON, for comparing with t_stats.py
func _initialize() -> void:
	var names := PackedStringArray(); for d in ClassDef.load_all(): names.append(d.display_name)
	var s := LogStats.new(names); var t0 := Time.get_ticks_usec(); var pages: Array[LogPage] = []
	for f in LogBook.files(): pages.append(LogBook.read(f))
	var t1 := Time.get_ticks_usec(); for p in pages: s.add(p)
	var t2 := Time.get_ticks_usec(); var out := {}
	var codes := [""] + s.people.keys(); codes.sort()
	for who in 2:
		for code: String in (codes if who == 0 else [""]):
			for ag in 3:
				for c in range(-1, 5):
					var r := s.row(s.chosen(who, code), ag, c)
					out["%d|%s|%d|%d" % [who, code, ag, c]] = [r.players, r.kd_people, r.kd_bots, r.per_minute, r.life, r.spawns, r.picked, r.heads, r.wins, r.distance, r.reach[0], r.reach[1], r.reach[2], r.use_every, r.per_use] + Array(r.what)
				for a in 5:
					for b in 5: var d := s.duel(s.chosen(who, code), ag, a, b); out["d|%d|%s|%d|%d|%d" % [who, code, ag, a, b]] = [d.x, d.y]
	for who in 2:
		for c in 5:
			for k in 8: var g := s.gun(s.chosen(who, ""), c, k); out["g|%d|%d|%d" % [who, c, k]] = [g.ticks, g.spawns, g.kills[0], g.kills[1], g.heads[0], g.heads[1], g.meters[0], g.meters[1]]
	var t3 := Time.get_ticks_usec(); var plan := MapPlan.of(GameConst.CITY); var h := HeatMap.new(plan, 5); for p in pages: h.add(p, s, 1, "", 0)
	var t4 := Time.get_ticks_usec(); var g := h.grid(0, -1, 0); var t5 := Time.get_ticks_usec(); h.image(g, 0.55); var t6 := Time.get_ticks_usec()
	for what in 4: for c in range(-1, 5): for f in 2: out["h|%d|%d|%d" % [what, c, f]] = [h.sum(what, c, f)]
	for i in 6: out["spot|%d" % i] = [h.around(h.grid(0, -1, 0), [-20.0, 0.0, 10.0, 40.0, -45.0, 22.0][i], [0.0, 2.0, -15.0, 1.0, 0.0, 15.0][i], 2.0)]
	printerr("%d pages: read %.1f ms, add up %.1f ms, heat %.1f ms, one floor %.1f ms, picture %.1f ms" % [pages.size(), (t1 - t0) / 1e3, (t2 - t1) / 1e3, (t4 - t3) / 1e3, (t5 - t4) / 1e3, (t6 - t5) / 1e3])
	var f := FileAccess.open("/tmp/stats_gd.json", FileAccess.WRITE); f.store_string(JSON.stringify(out).replace("nan", "null")); f.close(); quit()
