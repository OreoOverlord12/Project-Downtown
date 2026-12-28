extends Node
# A real match with the server inside this window, me moved around by the test. --class= --shots=spot list
var main: Node
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="): return a.substr(a.find("=") + 1)
	return d
var n := 0
func shot(t := "") -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/p%d.png" % n)
	print("shot p", n, " ", t, " at ", Time.get_ticks_msec(), " draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)); n += 1
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
var yaw := 0.0; var pitch := 0.0; var mx := 0; var my := 0; var btn := 0
func drive(c: GameClient, cmd: PlayerCmd) -> void:
	c.yaw = yaw; c.pitch = pitch; cmd.move_x = mx; cmd.move_y = my; cmd.buttons = btn
func put_me(p: Vector3) -> void:
	for pl: GameServer.Player in main.server.players.values():
		if not pl.is_bot: pl.state.pos = p; pl.state.vel = Vector3.ZERO; pl.health = 9999
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	main = load("res://main.tscn").instantiate(); add_child(main)
	Settings.values["class_index"] = int(arg("class", "0")); Settings.values["player_name"] = "Tester"; Settings.values["quality"] = int(arg("quality", "2")); Settings.values["shadows"] = int(arg("quality", "2")); Settings.values["antialiasing"] = int(arg("aa", "1")); Settings.apply()
	await wait(0.3)
	main._mode = main.Mode.PRACTICE; main._practice_port = 45555; main._token = "x"
	main.menu.show_connecting("Starting the match...")
	main.server = GameServer.new(); main.add_child(main.server)
	var o: GameServer.Options = main._options(); o.bot_skill = 0; o.bots = arg("bots", "1") == "1"; main.server.start(o)
	main._connect_to("127.0.0.1", o.port, "x")
	while main.client == null or main.client.status != GameClient.Status.PLAYING or not main.client.alive: await wait(0.2)
	while main.hud == null: await wait(0.2)
	await wait(0.5)
	if arg("picker", "0") == "1": main._open_picker(); await wait(0.5); await shot("picker")
	main._close_overlay()
	var c: GameClient = main.client; c.input_override = drive
	# "x,y,z,yaw,pitch,buttons,seconds;..."
	for q in arg("spots", "3,0.1,3,0,0,0,1.5").split(";"):
		var v := q.split(",")
		if v[0] != "": put_me(Vector3(float(v[0]), float(v[1]), float(v[2])))
		yaw = deg_to_rad(float(v[3])); pitch = deg_to_rad(float(v[4])); btn = int(v[5]); my = int(v[7]) if v.size() > 7 else 0
		await wait(float(v[6])); await shot(q)
	print("done"); main._quit()
