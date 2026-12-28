extends Node
# Real match with a scripted player; the camera is moved to chosen spots by a cheat in this test only.
var main: Node
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="): return a.get_slice("=", 1)
	return d
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/%s.png" % n)
	print("shot ", n, " fps ", Engine.get_frames_per_second())
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
var want_yaw := 0.0; var want_pitch := 0.0; var mx := 0; var my := 0; var btn := 0
func drive(c: GameClient, cmd: PlayerCmd) -> void:
	c.yaw = want_yaw; c.pitch = want_pitch
	cmd.move_x = mx; cmd.move_y = my; cmd.buttons = btn
func put_me(p: Vector3) -> void:
	for pl: GameServer.Player in main.server.players.values():
		if not pl.is_bot: pl.state.pos = p; pl.state.vel = Vector3.ZERO; pl.health = 9999
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	var cls := int(arg("class", "0"))
	main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings.values["shadows"] = int(arg("shadows", "1")); Settings.values["class_index"] = cls; Settings.values["player_name"] = "Tester"
	await wait(0.5)
	# run the server inside this process so the test can move people around
	main._practice_port = 45555; main._token = "x"
	main.menu.show_connecting("Starting the match...")
	main.server = GameServer.new(); main.add_child(main.server)
	var o: GameServer.Options = main._options(true); o.bot_skill = 0
	main.server.start(o)
	main._connect_to("127.0.0.1", o.port, "x")
	while main.client.status != GameClient.Status.PLAYING or not main.client.alive: await wait(0.2)
	await wait(1.0); await shot("picker")
	main._close_overlay()
	var c: GameClient = main.client
	c.input_override = drive
	var spots := [["a", Vector3(-19, 0.1, 0.5), -PI / 2, 0.02], ["b", Vector3(-17, 3.3, -19), -2.2, -0.22], ["c", Vector3(4, 3.1, 3), 0.9, -0.12]]
	for s: Array in spots:
		put_me(s[1]); want_yaw = s[2]; want_pitch = s[3]
		await wait(2.0); await shot("g%d_%s" % [cls, s[0]])
	btn = PlayerCmd.FIRE; await wait(0.7); await shot("g%d_fire" % cls); await wait(0.5); await shot("g%d_fire2" % cls)
	btn = PlayerCmd.ABILITY; want_pitch = 0.2 if cls == 3 else -0.05; await wait(1.2); await shot("g%d_ability" % cls); btn = 0
	await wait(0.8); await shot("g%d_ability2" % cls)
	if cls == 3: put_me(spots[1][1]); want_yaw = -2.2; want_pitch = -0.1; btn = PlayerCmd.ALT; await wait(2.0); await shot("g3_scope"); btn = 0
	if cls == 0:
		main._open_pause(); await wait(0.8); await shot("pause"); main._close_overlay()
		main.hud._board.refresh(); Input.action_press("scoreboard"); await wait(0.6); await shot("board"); Input.action_release("scoreboard")
	main._quit()
