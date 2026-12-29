extends SceneTree
# Stand-in dedicated server for tests: --port= --bots= --size= --secs= --skill= --places= (people vote on them)
var sv: GameServer
var o := GameServer.Options.new()
var secs := 60.0
var cd := -1.0
func _initialize() -> void:
	Engine.max_fps = 240
	for a in OS.get_cmdline_user_args():
		var k := a.get_slice("=", 0); var v := a.get_slice("=", 1)
		match k:
			"--port": o.port = int(v)
			"--bots": o.bots = v == "1"
			"--size": o.team_size = int(v); o.bot_fill = int(v)
			"--secs": secs = float(v)
			"--skill": o.bot_skill = int(v)
			"--score": o.score_limit = int(v)
			"--map": o.map_path = v
			"--cd": cd = float(v)
			"--places": for t in v.split(","): o.places.append(GameServer.Place.read(t)) # city:8:4:1,creekside:16:8:1
	o.use_internet = false
	sv = GameServer.new()
	get_root().add_child(sv)
	go.call_deferred()
func go() -> void:
	await sv.start(o)
	if cd >= 0:
		for d in sv.defs: d.ability_cooldown = cd
	await create_timer(secs).timeout
	print("[server] tick avg %.0f us worst %d us, out %.0f kbit/s in %.0f kbit/s, scores %s" % [sv.stat_tick_usec, sv.stat_tick_worst, sv.stat_bytes_out * 8 / 1000, sv.stat_bytes_in * 8 / 1000, sv.scores])
	for p: GameServer.Player in sv.players.values():
		if not p.is_bot: print("[server]  %s K%d D%d dmg %d ping %d queue %d" % [p.name, p.kills, p.deaths, p.damage, p.ping_ms, p.cmds.size()])
	sv.stop("test over")
	await create_timer(0.3).timeout
	quit()
