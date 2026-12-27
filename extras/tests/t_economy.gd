extends SceneTree
# What do matches pay? Bots play whole matches as fast as the PC can, and every one of them is paid by the game's own rules.
# One line per player and match, for economy.py.
#   --matches=20 --skill=1 --size=6 --goal=50 --minutes=15 --out=/tmp/eco/a.jsonl --port=24811 --seed=1
class Watch extends GameServer:
	var file: FileAccess; var written := {}; var done := 0
	func _broadcast(ch: int, b: StreamPeerBuffer) -> void:
		if phase == Protocol.Phase.ENDED and not written.has(match_no): written[match_no] = true; note(match_no, tick - match_began, winner, scores.duplicate()) # right away: the next match starts from zero
		super(ch, b)
	func note(no: int, ticks: int, win: int, end: Array) -> void:
		done += 1
		for p: Player in players.values():
			if p.decoy_of != 0: continue
			var f := MatchPay.Facts.new(); f.kills = p.kills; f.assists = p.assists; f.damage = p.damage; f.played = p.played; f.finished = true; f.won = win == p.team; var pay := MatchPay.work_out(f)
			file.store_line(JSON.stringify({"skill": opts.bot_skill, "size": opts.bot_fill, "match": no, "seconds": ticks / 60.0, "score": end, "class": defs[p.class_index].display_name, "team": p.team, "won": f.won, "tie": win < 0, "kills": p.kills, "assists": p.assists, "deaths": p.deaths, "damage": p.damage, "played": p.played, "pay": pay.total(), "finished": pay.finished, "from_damage": pay.damage, "from_kills": pay.kills, "from_assists": pay.assists, "win": pay.win, "trimmed": pay.trimmed}))
		file.flush()
var args := {}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	run.call_deferred()
func run() -> void:
	seed(int(args.get("seed", "1"))); var sv := Watch.new(); get_root().add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.port = int(args.get("port", "24811")); o.bot_skill = int(args.get("skill", "1")); o.bot_fill = int(args.get("size", "6")); o.score_limit = int(args.get("goal", "50")); o.time_limit_minutes = int(args.get("minutes", "15"))
	var out := String(args.get("out", "/tmp/eco/x.jsonl")); DirAccess.make_dir_recursive_absolute(out.get_base_dir()); sv.file = FileAccess.open(out, FileAccess.WRITE); await sv.start(o); sv.set_physics_process(false)
	for i in 5: await physics_frame
	var t0 := Time.get_ticks_usec(); var many := int(args.get("matches", "10")); var ticks := 0
	while sv.done < many and Time.get_ticks_usec() - t0 < int(args.get("most", "560")) * 1000000:
		for i in 60: sv._physics_process(1.0 / 60)
		ticks += 60; if ticks % 3600 == 0: await process_frame
	print("%d matches, %d s of play in %.0f s" % [sv.done, ticks / 60, (Time.get_ticks_usec() - t0) / 1e6]); sv.file.close(); sv.stop(); sv.queue_free(); await process_frame; quit()
