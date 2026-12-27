extends SceneTree
# Bot matches as fast as the PC can, written down with the game's own logbook code.
#   --secs=1500 --skill=1 --size=6 --out=/tmp/bal/a --port=24811 --people=0 (this many bots pretend to be real players) --set=james.ability_cooldown=18,tucker.primary.kick_up=0.3
class Watch extends GameServer:
	var log: MatchLog; var out := ""; var pages := 0; var people := 0; var codes := {}; var fixed: Array[String] = []
	var tally := {} ## "time/1/2" = ticks alive as class 1 with main gun 2, "hand/1/2/3" = with its third melee weapon in the hands, "kill/class/main/second/cause/how/melee", 9 = not with that
	func _count(key: String, n := 1.0) -> void: tally[key] = tally.get(key, 0.0) + n
	func _fresh() -> void:
		log = MatchLog.new(); log.key = "%s-%d" % [game_id, match_no]; log.match_no = match_no; log.map_path = opts.map_path; log.plan = MapPlan.of(opts.map_path); log.began = match_began; log.goal = opts.score_limit; log.mode = "test"; log.bot_skill = opts.bot_skill; log.numbers = ClassDef.numbers_code(defs)
		for d in defs: log.class_names.append(d.display_name)
	func save() -> void:
		if log == null or log.seconds() < 20.0: return
		var page := log.page(); MatchLog.add_places(page, log.places); pages += 1
		var f := FileAccess.open("%s_%03d.json" % [out, pages], FileAccess.WRITE); f.store_string(JSON.stringify(page)); f.close()
	func _broadcast(ch: int, b: StreamPeerBuffer) -> void:
		var r := Wire.reader(b.data_array)
		match r.get_u8():
			Protocol.S.MATCH:
				if log != null and log.match_no != match_no: save(); log = null
				if log == null and phase == Protocol.Phase.PLAYING: _fresh(); _people()
				elif phase == Protocol.Phase.ENDED and not log.over: log.finish(winner)
			Protocol.S.SPECIAL:
				if log != null: var who := r.get_u8(); log.special(who, r.get_u8())
			Protocol.S.DEATH:
				if log != null: var v := r.get_u8(); var k := r.get_u8(); var c := r.get_u8(); var kc := r.get_u16(); var at := Wire.get_vec3(r); Wire.get_vel(r); var how := r.get_u8(); var vc := r.get_u8(); var where := Wire.get_place(r); log.death(v, vc, k, Gear.class_of(kc), c, how, where, at); if c != Protocol.Kill.SWITCHED: _count("death/%d" % vc); if k != 0 and k != v: _count("kill/%d/%d/%d/%d/%d/%d" % [kc & 7, (kc >> 3) & 3, (kc >> 5) & 3 if how & Protocol.HOW_PISTOL else 9, c, how & 24, (kc >> 7) & 3 if how & Protocol.HOW_MELEE else 9])
			Protocol.S.MINE: _count("mine")
			Protocol.S.FIRE: _count("fire")
			Protocol.S.GRENADE: r.get_u16(); r.get_u8(); _count("thrown/%d" % r.get_u8())
		super(ch, b)
	func _people() -> void:
		var ids := []
		for p: Player in players.values():
			if p.decoy_of != 0: continue
			ids.append(p.id)
			if not codes.has(p.id): codes[p.id] = fixed[codes.size()] if codes.size() < people else ""
			log.player(p.id, codes[p.id], codes[p.id] == "", p.team)
		log.only(ids)
	func _send_roster() -> void: if log != null: _people(); super()
	func _send_snapshots() -> void:
		if log != null:
			for p: Player in players.values():
				if p.decoy_of != 0: continue
				if p.alive: log.saw(tick, p.id, p.spawn_count, p.class_index, p.state.pos, p.state.on_ground, Gear.guns_of(Gear.pack_def(p.class_index, def_of(p)))); _count("time/%d/%d" % [p.class_index, def_of(p).main_pick], 2.0); var kd := def_of(p); _count("hand/%d/%d/%d" % [p.class_index, p.state.slot if not p.state.holding else 3, [kd.main_pick, kd.second_pick, kd.melee_pick, kd.nade_pick][p.state.slot if not p.state.holding else 3]], 2.0); _count("dazed", 2.0 if tick < p.dazed_until else 0.0)
				else: log.saw_dead(tick, p.id)
		super()
var args := {}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	run.call_deferred()
func run() -> void:
	var sv := Watch.new(); get_root().add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.port = int(args.get("port", "24811")); o.bot_skill = int(args.get("skill", "1")); o.bot_fill = int(args.get("size", "6")); o.score_limit = int(args.get("goal", "50")); o.time_limit_minutes = 15
	sv.out = args.get("out", "/tmp/bal/x"); sv.people = int(args.get("people", "0")); DirAccess.make_dir_recursive_absolute(sv.out.get_base_dir())
	var rng := RandomNumberGenerator.new(); rng.seed = 77
	for i in 16:
		var t := ""
		for k in 8: t += PlayerCode.SIGNS[rng.randi() % 32]
		sv.fixed.append(t)
	await sv.start(o); sv.set_physics_process(false); var names := ["jim", "bob", "tucker", "james", "carl"]
	for q: String in String(args.get("set", "")).split(",", false):
		var path := q.get_slice("=", 0).split("."); var r: Variant = sv.defs[names.find(path[0])]
		for i in range(1, path.size() - 1): r = r.get(path[i]) if not path[i].is_valid_int() else r[int(path[i])]
		var was: Variant = r.get(path[-1]); r.set(path[-1], type_convert(q.get_slice("=", 1).to_float(), typeof(was))); print("set ", path, " ", was, " -> ", r.get(path[-1]))
	for i in 5: await physics_frame
	var t0 := Time.get_ticks_usec(); var secs := int(args.get("secs", "600")); for i in secs * 60: sv._physics_process(1.0 / 60)
	sv.save(); var f := FileAccess.open(sv.out + "_tally.json", FileAccess.WRITE); f.store_string(JSON.stringify(sv.tally)); f.close(); print("sim %d s in %.0f s, %d pages, last scores %s" % [secs, (Time.get_ticks_usec() - t0) / 1e6, sv.pages, sv.scores]); sv.stop(); sv.queue_free(); await process_frame; quit()
