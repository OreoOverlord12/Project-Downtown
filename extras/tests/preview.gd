extends Node
# Staged pictures of a match: other players stand where I put them.
var main: Node; var want_yaw := 0.0; var want_pitch := 0.0; var btn := 0
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func look(best: bool) -> void:
	Settings.values["quality"] = 2 if best else 0; Settings.values["shadows"] = 2 if best else 0; Settings.values["antialiasing"] = 2 if best else 0; Settings.values["resolution"] = 0 if best else 144; Settings.apply()
func shot(n: String) -> void:
	look(true)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/%s.png" % n); print("shot ", n); look(false)
func drive(c: GameClient, cmd: PlayerCmd) -> void:
	c.yaw = want_yaw; c.pitch = want_pitch; cmd.buttons = btn
class Dummy extends BotBrain:
	var yaw := 0.0
	var buttons := 0
	func think() -> PlayerCmd:
		_cmd.buttons = buttons; _cmd.set_look(yaw, 0.0); _cmd.move_x = 0; _cmd.move_y = 0; return _cmd
	func on_spawn(_y: float) -> void: pass
func _ready() -> void:
	main = load("res://main.tscn").instantiate(); add_child(main)
	Settings.values["class_index"] = 0; Settings.values["player_name"] = "Tester"; Settings.values["show_net"] = false; look(false)
	await wait(0.3)
	main._mode = main.Mode.PRACTICE; main._practice_port = 45555; main._token = "x"
	main.menu.show_connecting("Starting the match...")
	var sv := GameServer.new(); main.server = sv; main.add_child(sv)
	var o: GameServer.Options = main._options(); sv.start(o)
	main._connect_to("127.0.0.1", o.port, "x")
	while main.client == null or main.client.status != GameClient.Status.PLAYING or not main.client.alive or main.hud == null: await wait(0.2)
	main._close_overlay()
	var c: GameClient = main.client; c.input_override = drive
	var me: GameServer.Player; var foes: Array = []; var pals: Array = []
	for p: GameServer.Player in sv.players.values():
		if not p.is_bot: me = p
	for p: GameServer.Player in sv.players.values():
		if p == me: continue
		if p.team != me.team: foes.append(p)
		else: pals.append(p)
	var n := 0
	for p: GameServer.Player in foes + pals:
		p.brain = Dummy.new(sv, p, 0); p.next_class = n % 4; n += 1; sv._spawn(p); p.protect_until = 0; p.state.pos = Vector3(-40 + n * 2.0, 0.35, 29.0)
	# scenes: name, class, my place, yaw, pitch, my buttons, [who, x, z, yaw, buttons]...
	var scenes: Array = [
		["street", 0, Vector3(-11.5, 0.05, 1.6), -82.0, -3.0, PlayerCmd.FIRE, [[foes[0], -2.2, 0.2, 95.0, PlayerCmd.FIRE], [foes[1], 1.8, 3.6, 80.0, 0], [foes[2], -4.6, -3.0, 110.0, PlayerCmd.FIRE], [pals[1], -8.0, -0.9, -84.0, PlayerCmd.FIRE], [foes[3], 7.0, -1.5, 85.0, 0]]],
		["diner", 1, Vector3(-3.2, 0.15, -8.2), -62.0, -5.0, 0, [[foes[0], 2.2, -11.6, 120.0, PlayerCmd.FIRE], [foes[2], 4.2, -8.6, 100.0, 0], [pals[2], -0.6, -9.6, -70.0, PlayerCmd.FIRE]]],
		["house", 2, Vector3(-43.6, 0.35, 2.6), 62.0, -4.0, 0, [[pals[0], -47.4, 0.6, -120.0, 0], [pals[1], -48.6, -1.8, -100.0, 0], [pals[3], -46.6, 3.4, 20.0, 0]]],
	]
	for s: Array in scenes:
		me.next_class = s[1]; sv._spawn(me); me.protect_until = 0
		me.state.pos = s[2]; me.state.vel = Vector3.ZERO; me.health = me.max_health if "max_health" in me else 150
		want_yaw = deg_to_rad(s[3]); want_pitch = deg_to_rad(s[4]); btn = 0
		for q: Array in s[6]:
			var p: GameServer.Player = q[0]; p.alive = true; p.health = 9999; p.state.pos = Vector3(q[1], s[2].y + 0.02, q[2]); p.state.vel = Vector3.ZERO; p.brain.yaw = deg_to_rad(q[3]); p.brain.buttons = q[4] if q[4] != 0 else 0
		await wait(2.2); me.health = 9999; btn = s[5]; await wait(0.55); me.health = [150, 260, 135, 110][s[1]]; await wait(0.25)
		await shot("v_" + s[0]); btn = 0
		for q: Array in s[6]: q[0].state.pos = Vector3(-10 + randf() * 40, 0.35, 29.0); q[0].brain.buttons = 0
	get_tree().quit()
