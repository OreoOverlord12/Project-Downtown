extends Node
# Staged fight for looking at effects. Bots are frozen in place by the test.
var main: Node; var want_yaw := 0.0; var want_pitch := 0.0; var btn := 0
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/%s.png" % n)
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func drive(c: GameClient, cmd: PlayerCmd) -> void:
	c.yaw = want_yaw; c.pitch = want_pitch; cmd.buttons = btn
func _ready() -> void:
	main = load("res://main.tscn").instantiate(); add_child(main)
	Settings.values["shadows"] = 1; Settings.values["class_index"] = 0; Settings.values["player_name"] = "Tester"; Settings.values["show_net"] = false
	await wait(0.5)
	main._practice_port = 45555; main._token = "x"; main.menu.show_connecting("Starting the match...")
	var sv := GameServer.new(); main.server = sv; main.add_child(sv)
	var o: GameServer.Options = main._options(true); sv.start(o)
	main._connect_to("127.0.0.1", o.port, "x")
	while main.client.status != GameClient.Status.PLAYING or not main.client.alive or main.hud == null: await wait(0.2)
	main._close_overlay()
	var c: GameClient = main.client; c.input_override = drive
	var me: GameServer.Player; var foes: Array = []; var pals: Array = []
	for p: GameServer.Player in sv.players.values():
		if not p.is_bot: me = p
		elif p.team != 0: foes.append(p)
		else: pals.append(p)
	for p: GameServer.Player in foes + pals: p.brain = Dummy.new(sv, p, 0); p.next_class = foes.find(p) if p in foes else pals.find(p) + 1; sv._spawn(p); p.protect_until = 0
	var place := func() -> void:
		me.state.pos = Vector3(-24, 0.05, -6); me.health = 150
		for i in foes.size(): foes[i].state.pos = Vector3(-17.0 + i * 0.4, 0.05, -4.6 + i * 1.5 - 3.0); foes[i].brain.yaw = PI / 2 + 0.3 - i * 0.2
	place.call(); want_yaw = -PI / 2 - 0.05; want_pitch = -0.06
	await wait(2.5); await shot("f1_lineup")
	want_yaw = -PI / 2 + 0.02; btn = PlayerCmd.FIRE; await wait(0.9); await shot("f2_shoot"); btn = 0
	# explosion between them
	var pr := Projectile.new(); pr.class_index = 2; pr.kind = 1; pr.owner_id = me.id; pr.pos = Vector3(-17, 0.2, -4.4); pr.id = 999; me.projectiles.append(pr)
	var tk := sv.defs[2]; tk.ability_power = 60.0
	sv._explode(me, pr, null); await get_tree().process_frame; await get_tree().process_frame; await shot("f3_boom"); await get_tree().process_frame; await shot("f3_boom2")
	await wait(0.4); foes[0].health = 1; foes[1].health = 1; btn = PlayerCmd.FIRE; await wait(1.2); await shot("f4_kill"); btn = 0
	sv._damage(me, 60, foes[2], 0, Vector3.ZERO, 0, Vector3.ZERO); await wait(0.25); await shot("f5_hurt")
	sv._damage(me, 500, foes[2], 0, Vector3.ZERO, 0, Vector3(-4, 3, 0)); await wait(1.0); await shot("f6_dead")
	get_tree().quit()
class Dummy extends BotBrain:
	var yaw := 0.0
	func think() -> PlayerCmd:
		_cmd.buttons = 0; _cmd.set_look(yaw, 0.0); return _cmd
	func on_spawn(_y: float) -> void: pass
