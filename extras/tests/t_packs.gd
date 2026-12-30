extends "res://extras/tests/t_cars.gd"
# Health packs: one in every house, in a random room, back after a minute in another one. [--map=creekside]
func run() -> void:
	sv = Ears.new(); get_root().add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.bots = false; o.port = 24000 + randi() % 700; o.score_limit = 0; o.time_limit_minutes = 0
	for a in OS.get_cmdline_user_args(): if a.begins_with("--map="): o.map_path = MapList.of(a.trim_prefix("--map=")).path
	await sv.start(o); sv.set_physics_process(false)
	for i in 6: await physics_frame
	step(30); clear(); var many := 40 if "creekside" in o.map_path else 12; ok("%d packs" % many, sv.packs.size() == many, sv.packs.size()); var good := 0; var other := 0; var early := 0; var rooms := 0
	for i in sv.packs.size():
		var k := sv.packs[i]; clear(); var p := add(1, k.only if k.only >= 0 else 0, 1, k.pos + Vector3(0, 0.05, 0)); p.health = 40; var was := k.pos; step(6)
		if p.health == 40 + ceili(sv.defs[1].health * 0.5) and k.ready_at > 0: good += 1
		else: print("   not taken: ", k.pos, " health ", p.health, " at ", p.state.pos)
		sv.players.clear(); step(GameConst.HEALTH_PACK_TICKS - 12 if i < 6 else 0); if i < 6 and k.ready_at == 0: early += 1
		if i >= 6: k.ready_at = sv.tick + 1
		step(14); if k.ready_at == 0 and (k.pos != was) == (k.spots.size() > 1): other += 1
		rooms += k.spots.size()
	ok("each heals half of the full health and is gone then", good == many, good); ok("not back before the minute is over", early == 0); ok("then back, in another room", other == many, other); ok("spots to be at: %d" % rooms, rooms > many * 4)
	var b := Wire.reader(sv._pack_message(3).data_array); b.get_u8(); ok("players hear which one, that it's there, and where", b.get_u8() == 3 and b.get_u8() == 1 and Wire.get_place(b).distance_to(sv.packs[3].pos) < 0.02)
	print("%d checks, %d failed" % [checks, fails]); quit(fails)
