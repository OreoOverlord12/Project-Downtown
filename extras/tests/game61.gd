extends Node
# Pictures out of a real match: James's red dot during Hellfire, sliding, Bob's charge
var main: Node; var keys := [0, 0]; var n := 0
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func shot(what: String) -> void:
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("/tmp/g61/%02d_%s.png" % [n, what]); n += 1; print("shot ", what, " infrared ", main.client.infrared, " slide ", main.client.state.slide_t, " charging ", main.client.state.charging)
func me() -> GameServer.Player: return main.server.players[main.client.my_id]
func bot() -> GameServer.Player:
	for p: GameServer.Player in main.server.players.values(): if p.is_bot and p.team != me().team: return p
	return null
func _process(_d: float) -> void:
	if main == null or main.server == null or main.client == null or not main.client.alive: return
	var b := bot(); if b != null: b.state.pos = hold; b.state.vel = Vector3.ZERO; b.health = 100
var hold := Vector3(-16, 0.1, -25.6)
func spawn(cls: int) -> void:
	main.client.deploy(cls); if main.client.alive and main.client.class_index != cls: main.client.ask_respawn()
	while not main.client.alive or main.client.class_index != cls: await wait(0.1)
	await wait(0.3); me().state.ability_cd = 0; me().state.pos = Vector3(-29.4, 0.1, -26); main.client.yaw = -PI / 2; me().protect_until = 1 << 30; await wait(0.5)
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/g61"); Settings.values["window_mode"] = 0; Settings.values["shadows"] = 1; Settings.values["quality"] = 1; Settings.values["antialiasing"] = 1; Settings.values["player_name"] = "Tester"; Settings.values["resolution"] = 0; Settings.values["news_seen"] = "99"
	Settings.values["sights"] = {"sniper": {"sight": "dot", "shape": 1, "color": 1}, "rifle": {"sight": "zoom", "shape": 3, "color": 3}}
	main = load("res://main.tscn").instantiate(); add_child(main); await wait(0.4)
	main._practice_port = 45555 + randi() % 300; main._token = "x"; main._mode = main.Mode.PRACTICE; main.server = GameServer.new(); main.add_child(main.server); var o: GameServer.Options = main._options(); o.bot_fill = 1; main.server.start(o); main._connect_to("127.0.0.1", o.port, "x")
	while main.client.status != GameClient.Status.PLAYING or main.overlay == null: await wait(0.2)
	main.overlay.deployed.emit(3); while not main.client.alive: await wait(0.1)
	main.client.input_override = func(_g: GameClient, c: PlayerCmd) -> void: c.buttons = keys[0]; c.move_y = keys[1]
	if "--charge" not in OS.get_cmdline_user_args(): await rest()
	await spawn(1); keys = [PlayerCmd.ABILITY, 0]; await wait(0.2); keys = [0, 0]; await wait(0.5); await shot("charge"); await wait(0.25); await shot("charge2")
	get_tree().quit()
func rest() -> void:
	await spawn(3); keys = [PlayerCmd.ABILITY, 0]; await wait(0.25); keys = [PlayerCmd.AIM, 0]; await wait(1.2); main.client.pitch = -0.03; await wait(0.5); await shot("hellfire_dot"); keys = [PlayerCmd.AIM | PlayerCmd.FIRE, 0]; await wait(0.12); await shot("hellfire_kick"); keys = [0, 0]
	await spawn(0); keys = [PlayerCmd.AIM, 0]; await wait(0.8); await shot("rifle_zoom"); hold = Vector3(-16, 0.1, -22); keys = [PlayerCmd.SPRINT, 127]; await wait(0.6); keys = [PlayerCmd.SPRINT | PlayerCmd.CROUCH, 127]; await wait(0.35); await shot("slide"); keys = [0, 0]
