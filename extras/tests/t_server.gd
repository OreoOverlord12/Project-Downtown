extends SceneTree
# Bots-only match as fast as possible: --map= --secs= --skill= --size=
var sv: GameServer
var args := {}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	sv = GameServer.new()
	get_root().add_child(sv)
	run.call_deferred()
func run() -> void:
	var o := GameServer.Options.new()
	o.local_only = true; o.bot_skill = int(args.get("skill", "1")); o.port = 24799; o.score_limit = 0; o.time_limit_minutes = 0
	o.map_path = args.get("map", "res://maps/test_yard.tscn"); o.team_size = 8; o.bot_fill = int(args.get("size", "4"))
	var tb := Time.get_ticks_msec()
	await sv.start(o)
	print("start took %d ms, nav polys %d, players %d, doors %d" % [Time.get_ticks_msec() - tb, sv.nav.polygon_count(), sv.players.size(), sv.world.doors.size()])
	sv.set_physics_process(false)
	for i in 10: await physics_frame
	var secs := int(args.get("secs", "180"))
	var t0 := Time.get_ticks_usec(); var worst := 0; var over := 0
	var still := {}; var lastp := {}; var by_cause := {}; var by_class := {}; var died := {}; var cars := 0; var decoys := 0; var charges := 0; var sprint := 0; var crouch := 0; var aim := 0; var alive_n := 0; var ir := 0
	var was_car := {}; var was_charge := {}; var spots := {}; var dmg_class := {}; var pistol := 0; var opens := 0; var broken := 0; var was_open := {}; var alive_time := {}
	var was_alive := {}; var stuck_where := {}; var where := {"street": 0, "inside": 0, "upstairs": 0, "back": 0, "side": 0, "home": 0}; var heat := {}; var fights: Array[int] = []; var shots := {}; var lives: Array[int] = []; var born := {}; var ways := {}
	var dec := {}; var dec_most := 0; var dec_stuck: Array[Vector3] = []; var dec_lives: Array[int] = []
	for i in secs * 60:
		var a := Time.get_ticks_usec()
		var kd := {}
		if args.has("log") and i % 60 == 0: printerr("t ", i / 60)
		for p in sv.players.values(): kd[p.id] = [p.kills, p.alive]
		a = Time.get_ticks_usec()
		sv._physics_process(1.0 / 60)
		var took := Time.get_ticks_usec() - a
		worst = maxi(worst, took); if took > 8000: over += 1
		for p in sv.players.values():
			if p.decoy_of != 0:
				if not p.alive: continue
				if not dec.has(p.id): dec[p.id] = [i, p.state.pos, i]; decoys += 1; spots["d%d" % p.id] = 1
				dec_most = maxi(dec_most, sv.players.values().filter(func(z) -> bool: return z.decoy_of != 0 and z.alive).size())
				if p.state.pos.distance_to(dec[p.id][1]) > 0.8: dec[p.id][1] = p.state.pos; dec[p.id][2] = i
				if i - dec[p.id][2] == 300: dec_stuck.append(p.state.pos.snapped(Vector3.ONE * 0.1))
				continue
			if not p.alive: continue
			alive_n += 1
			if not was_alive.get(p.id, false): born[p.id] = i
			if i % 15 == 0:
				var q: Vector3 = p.state.pos; var roof := sv.world.ray_world(q + Vector3(0, 1.0, 0), q + Vector3(0, 12, 0)); var k := "home" if absf(q.x) > 41.0 else ("upstairs" if q.y > 2.5 else ("inside" if roof else ("street" if absf(q.z) < 7.5 else ("back" if absf(q.z) > 23.0 else "side")))); where[k] += 1
				var cell := Vector2i(floori(q.x), floori(q.z)); heat[cell] = heat.get(cell, 0) + 1
			if p.is_bot and not p.state.car_on: ways[p.brain._way] = ways.get(p.brain._way, 0) + 1
			alive_time[p.class_index] = alive_time.get(p.class_index, 0) + 1
			if p.state.sprinting: sprint += 1
			if p.state.crouch > 0: crouch += 1
			if p.state.aim_t > 0: aim += 1
			if p.state.slot == 1: pistol += 1
			if p.state.car_on and not was_car.get(p.id, false): cars += 1
			was_car[p.id] = p.state.car_on
			if p.state.charging and not was_charge.get(p.id, false): charges += 1
			was_charge[p.id] = p.state.charging
			if sv.def_of(p).ability_type == 3 and p.state.ability_t > 0: ir += 1
			if kd.has(p.id) and p.kills > kd[p.id][0]: by_class[p.class_index] = by_class.get(p.class_index, 0) + p.kills - kd[p.id][0]
		for p in sv.players.values():
			if p.decoy_of == 0:
				if was_alive.get(p.id, false) and not p.alive: lives.append(i - int(born.get(p.id, i)))
				was_alive[p.id] = p.alive
		for q: int in dec.keys():
			if not sv.players.has(q) or not sv.players[q].alive: dec_lives.append((i - dec[q][0]) / 60); dec.erase(q)
		for d in sv.world.doors:
			if d.open and was_open.get(d.id, 0) == 0: opens += 1
			if d.broken and was_open.get(d.id, 0) != 2: broken += 1
			was_open[d.id] = 2 if d.broken else (1 if d.open else 0)
		for c in sv.kill_log: by_cause[c] = by_cause.get(c, 0) + 1
		sv.kill_log.clear()
		if i % 300 == 0:
			for p in sv.players.values():
				if lastp.has(p.id) and p.alive and lastp[p.id].distance_to(p.state.pos) < 0.6: still[p.id] = still.get(p.id, 0) + 1; stuck_where["%s %s" % [sv.defs[p.class_index].display_name, p.state.pos.snapped(Vector3.ONE * 0.5)]] = stuck_where.get("%s %s" % [sv.defs[p.class_index].display_name, p.state.pos.snapped(Vector3.ONE * 0.5)], 0) + 1
				lastp[p.id] = p.state.pos
	print("sim %d s in %.2f s real; avg %.0f us/tick, worst %d us, over 8 ms: %d" % [secs, (Time.get_ticks_usec() - t0) / 1e6, (Time.get_ticks_usec() - t0) / float(secs * 60), worst, over])
	print("scores %s = %.1f kills/min for the leading team" % [sv.scores, maxi(sv.scores[0], sv.scores[1]) / (secs / 60.0)])
	dec_lives.sort(); print("decoys: made %d, most at once %d, life median %s s longest %s s, still for 5 s: %d %s" % [decoys, dec_most, dec_lives[dec_lives.size() / 2] if dec_lives else 0, dec_lives[-1] if dec_lives else 0, dec_stuck.size(), dec_stuck.slice(0, 12)])
	print("grenades thrown ", sv._next_grenade - 1)
	var names := ["gun", "pistol", "headshot", "car", "charge", "fall", "switched", "hellfire", "grenade"]
	var txt := ""
	for c in by_cause: txt += "%s %d  " % [names[c], by_cause[c]]
	print("kills by cause: ", txt)
	txt = ""
	for c in 4: txt += "%s %d (%.2f/min alive)  " % [sv.defs[c].display_name, by_class.get(c, 0), by_class.get(c, 0) / maxf(alive_time.get(c, 1) / 3600.0, 0.01)]
	print("kills by class: ", txt)
	print("cars %d, charges %d, decoys %d, infrared %.0f s, doors opened %d broken %d" % [cars, charges, decoys, ir / 60.0, opens, broken])
	var whole := 0; for w in where.values(): whole += w
	var t2 := ""; for k in where: t2 += "%s %.0f%%  " % [k, 100.0 * where[k] / maxf(whole, 1)]
	lives.sort(); print("where they are: ", t2, "| ways ", ways); print("windows broken %d of %d, spots %d, checked in the last minute %d; half of all lives last longer than %.0f s" % [sv.world.panes.filter(func(q: SimWorld.Pane) -> bool: return q.broken).size(), sv.world.panes.size(), sv.bot_map.spots.size(), sv.bot_map.spots.filter(func(q: BotMap.Spot) -> bool: return sv.tick - maxi(q.checked[0], q.checked[1]) < 3600).size(), (lives[lives.size() / 2] / 60.0) if not lives.is_empty() else 0.0])
	if args.has("heat"):
		var img := Image.create(120 * 8, 64 * 8, false, Image.FORMAT_RGB8); img.fill(Color(0.1, 0.11, 0.13)); var most := 1.0; for v in heat.values(): most = maxf(most, v)
		for s in sv.bot_map.spots: img.fill_rect(Rect2i(int((s.pos.x + 60) * 8), int((s.pos.z + 32) * 8), 4, 4), Color(0.2, 0.5, 0.9) if s.inside else Color(0.2, 0.7, 0.3))
		for c in heat: var h := pow(heat[c] / minf(most, 60.0), 0.5); img.fill_rect(Rect2i((c.x + 60) * 8, (c.y + 32) * 8, 7, 7), Color(minf(h * 1.6, 1), h * 0.8, 0.15).clamp())
		img.save_png(args.heat)
	print("time sprinting %.0f%% crouching %.0f%% aiming %.0f%% pistol %.0f%%" % [100.0 * sprint / alive_n, 100.0 * crouch / alive_n, 100.0 * aim / alive_n, 100.0 * pistol / alive_n])
	if args.has("table"):
		for p in sv.players.values():
			print("  %-18s team %d %-7s K %d D %d dmg %d  still-samples %d" % [p.name, p.team, sv.defs[p.class_index].display_name, p.kills, p.deaths, p.damage, still.get(p.id, 0)])
	else: print("standing still samples: ", still.values())
	for k in stuck_where: if stuck_where[k] > 1: print("  stood still at %s x%d" % [k, stuck_where[k]])
	sv.stop()
	sv.queue_free()
	await process_frame
	quit()
