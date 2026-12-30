extends SceneTree
# How often does one car's explosion set another one on fire? Blows up car after car, in random order, on the real map
# with the host's own code, so that damage from earlier bangs adds up. "shot" also gives some cars bullet holes first.
#   godot --headless --path . --script res://extras/tests/t_chain.gd -- [--runs=60] [--map=creekside]
var sv: GameServer
func _initialize() -> void: run.call_deferred()
func run() -> void:
	sv = GameServer.new(); get_root().add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.bots = false; o.port = 24000 + randi() % 700; o.score_limit = 0; o.time_limit_minutes = 0
	for a in OS.get_cmdline_user_args(): if a.begins_with("--map="): o.map_path = MapList.of(a.trim_prefix("--map=")).path
	await sv.start(o); sv.set_physics_process(false)
	for i in 6: await physics_frame
	var runs := 60
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="): runs = int(a.trim_prefix("--runs="))
	var worst := 0.0
	# How many of the cars have been shot at (and lost up to that part of their health), before anything blows up.
	for row: Array in [["untouched cars", 0.0, 0.0], ["every third car shot up to half", 0.34, 0.5], ["half the cars shot up to 80%", 0.5, 0.8]]:
		var dice := RandomNumberGenerator.new(); dice.seed = 91
		var bangs := 0; var chains := 0; var first_bangs := 0; var first_chains := 0
		for r in runs:
			sv.players.clear(); sv.phase = Protocol.Phase.PLAYING
			var fires := sv.car_fires; fires.reset(); fires.tell(); sv.wreck.reset()
			for p in sv.world.panes: sv.world.set_pane(p, false)
			for i in fires.cars.size():
				if dice.randf() < float(row[1]): fires.cars[i].health = fires.full(i) * (1.0 - dice.randf() * float(row[2]))
			var order := range(fires.cars.size())
			for k in range(order.size() - 1, 0, -1):
				var j := dice.randi() % (k + 1); var t: int = order[k]; order[k] = order[j]; order[j] = t
			var queue: Array = []
			for n in 10: # ten that somebody sets on fire, and whatever those set off
				var i: int = order[n]
				if fires.cars[i].state < Protocol.CarState.BURNING: fires.hurt(i, 99999.0)
				for k in fires.cars.size():
					if fires.cars[k].state == Protocol.CarState.BURNING:
						var before := fires.set_off
						fires._blow_up(k)
						bangs += 1; chains += fires.set_off - before
						if n == 0: first_bangs += 1; first_chains += fires.set_off - before
		var share := chains * 100.0 / maxi(bangs, 1)
		worst = maxf(worst, share)
		print("%-36s %4d explosions, %4.1f%% set another car on fire (the first of a match: %.1f%%)" % [row[0], bangs, share, first_chains * 100.0 / maxi(first_bangs, 1)])
	print("chain reactions: %d failed" % (0 if worst <= 10.0 else 1)); quit(0 if worst <= 10.0 else 1)
