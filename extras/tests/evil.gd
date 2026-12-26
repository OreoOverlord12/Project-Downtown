extends SceneTree
## Sits between a player and a real server and damages some of the messages.
func _initialize() -> void: go.call_deferred()
func go() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 37
	for a in OS.get_cmdline_user_args(): if a.begins_with("--seed="): rng.seed = int(a.trim_prefix("--seed="))
	var chance := 0.05
	var front := ENetConnection.new(); front.create_host_bound("127.0.0.1", 25260, 4, 5)
	var back := ENetConnection.new(); back.create_host(1, 5)
	var player: ENetPacketPeer; var server: ENetPacketPeer; var wait: Array = []; var bent := 0; var all := 0
	var up := false
	var until := Time.get_ticks_msec() + 50000
	while Time.get_ticks_msec() < until:
		for k in 60:
			var e := front.service(0)
			if e[0] == ENetConnection.EVENT_NONE: break
			if e[0] == ENetConnection.EVENT_CONNECT:
				player = e[1]; server = back.connect_to_host("127.0.0.1", 25200, 5, 1)
			elif e[0] == ENetConnection.EVENT_RECEIVE:
				var d := player.get_packet(); wait.append([int(e[3]), d])
			elif e[0] == ENetConnection.EVENT_DISCONNECT:
				print("player went away"); until = 0
		if up:
			for w in wait: server.send(w[0], w[1], 1)
			wait.clear()
		for k in 60:
			var e := back.service(0)
			if e[0] == ENetConnection.EVENT_NONE: break
			if e[0] == ENetConnection.EVENT_CONNECT: up = true
			elif e[0] == ENetConnection.EVENT_RECEIVE:
				var d := server.get_packet(); all += 1
				if rng.randf() < chance and d.size() > 1 and d[0] != 2 and d[0] != 17 and (d[0] != 1 or rng.randf() < 0.5):
					bent += 1
					if rng.randf() < 0.3: d = d.slice(0, rng.randi_range(1, d.size()))
					for j in rng.randi_range(1, 6): d[rng.randi_range(mini(1, d.size() - 1), d.size() - 1)] = rng.randi() & 255
				player.send(int(e[3]), d, 1 if int(e[3]) == 0 else 0)
		await create_timer(0.004).timeout
	print("passed on ", all, " messages, damaged ", bent, "; player state ", player.get_state() if player != null else -1)
	quit()
