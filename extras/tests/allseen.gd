extends Node
# The whole game with everything visible, playing by itself, on a graphics driver that draws nothing (so it runs at full speed here).
# --secs= --size=   Looks for errors that only show up in the parts for the eyes.
var main: Node; var brain: BotBrain; var frames := 0; var deaths := 0; var cls := 0; var worst := 0.0; var over := 0; var spent := 0.0
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + k + "="): return a.get_slice("=", 1)
	return d
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func me() -> GameServer.Player:
	for p: GameServer.Player in main.server.players.values(): if not p.is_bot: return p
	return null
func key(action: String, down: bool) -> void: var e := InputEventAction.new(); e.action = action; e.pressed = down; Input.parse_input_event(e)
func _process(dt: float) -> void: frames += 1; spent += dt; worst = maxf(worst, dt); if dt > 0.034: over += 1
func _ready() -> void:
	Engine.max_fps = 90
	for k: String in ["quality", "shadows", "antialiasing"]: Settings.values[k] = 2
	Settings.values["window_mode"] = 0; Settings.values["resolution"] = 0; Settings.values["player_name"] = "Tester"; Settings.values["ui_scale"] = 1.0; Settings.apply()
	main = load("res://main.tscn").instantiate(); add_child(main); await wait(0.5)
	main._practice_port = 45555 + randi() % 300; main._token = "x"; main._mode = main.Mode.PRACTICE; main.server = GameServer.new(); main.add_child(main.server); var o: GameServer.Options = main._options(); o.bot_fill = int(arg("size", "6")); o.score_limit = 25; main.server.start(o); main._connect_to("127.0.0.1", o.port, "x")
	while main.client.status != GameClient.Status.PLAYING or main.overlay == null: await wait(0.1)
	print("driver ", DisplayServer.get_name(), " ", RenderingServer.get_current_rendering_driver_name(), " shade ", main.client._shade != null)
	main.overlay.deployed.emit(0); while not main.client.alive: await wait(0.05)
	brain = BotBrain.new(main.server, me(), 2); brain.on_spawn(main.client.yaw)
	main.client.spawned.connect(func() -> void: brain.on_spawn(main.client.yaw))
	main.client.died.connect(func(_a: String, _b: int, _c: int) -> void: deaths += 1; cls = (cls + 1) % 4; main.client.deploy(cls))
	main.client.input_override = func(g: GameClient, c: PlayerCmd) -> void:
		var m := me(); if m == null or not m.alive: c.buttons = 0; return
		var q := brain.think(); c.move_x = q.move_x; c.move_y = q.move_y; c.buttons = q.buttons; g.yaw = q.yaw(); g.pitch = q.pitch()
	var secs := float(arg("secs", "240")); var t := 0.0; var k := 0
	while t < secs:
		await wait(4.0); t += 4.0; k += 1
		if main.client == null or main.client.status != GameClient.Status.PLAYING: print("lost the game at ", t); break
		match k % 6:
			1: key("scoreboard", true); await wait(0.6); key("scoreboard", false)
			3:
				if Settings.values.has("name_tags"): Settings.values["name_tags"] = k % 4 != 3; Settings.changed.emit()
			5:
				Settings.values["quality"] = (k / 6) % 3; Settings.apply(); Settings.changed.emit()
	print("%d s, %d frames, %d deaths, score %s, match %d, slowest frame %.0f ms, slower than 34 ms: %d" % [int(t), frames, deaths, main.server.scores, main.client.match_no if main.client != null else 0, worst * 1000, over])
	var c: GameClient = main.client; if c != null: print("left behind: bodies %d, kits %d, remotes %d, nodes %d" % [c.effects._bodies.size(), c._drops.size(), c.remotes.size(), get_tree().get_node_count()])
	main._quit()
