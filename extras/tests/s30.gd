extends Node
# Pictures of the new things, in a real match whose server runs inside this process. --acts=a,b,c
var main: Node
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="): return a.substr(a.find("=") + 1)
	return d
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/%s.png" % n); print("shot ", n, " fps ", Engine.get_frames_per_second())
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func ticks(n: int) -> void: for i in n: await get_tree().physics_frame
var want_yaw := 0.0; var want_pitch := 0.0; var mx := 0; var my := 0; var btn := 0; var free := false
func drive(c: GameClient, cmd: PlayerCmd) -> void:
	if not free: c.yaw = want_yaw; c.pitch = want_pitch
	cmd.move_x = mx; cmd.move_y = my; cmd.buttons = btn
func me() -> GameServer.Player:
	for pl: GameServer.Player in main.server.players.values(): if not pl.is_bot: return pl
	return null
func put(p: GameServer.Player, at: Vector3) -> void: p.state.pos = at; p.state.vel = Vector3.ZERO; p.health = main.server.def_of(p).health
func look_at_point(at: Vector3) -> void:
	var g := at - me().state.eye(); want_yaw = atan2(-g.x, -g.z); want_pitch = atan2(g.y, Vector2(g.x, g.z).length())
func bots(team: int) -> Array: return main.server.players.values().filter(func(p: GameServer.Player) -> bool: return p.is_bot and p.team == team and p.decoy_of == 0)
class Still extends BotBrain:
	var yaw := 0.0
	func on_spawn(_y: float) -> void: pass
	func on_hurt(_b: GameServer.Player) -> void: pass
	func think() -> PlayerCmd: var c := _cmd; c.buttons = 0; c.move_x = 0; c.move_y = 0; c.set_look(yaw, 0); return c
func freeze_bots() -> void:
	for p: GameServer.Player in main.server.players.values(): if p.is_bot and not p.brain is Still: p.brain = Still.new(main.server, p, 0)
func start(cls: int, fill := 4) -> void:
	Settings.values["class_index"] = cls
	main._practice_port = 45555 + randi() % 300; main._token = "x"; main._mode = main.Mode.PRACTICE
	main.server = GameServer.new(); main.add_child(main.server)
	var o: GameServer.Options = main._options(); o.bot_skill = 0; o.bot_fill = fill
	main.server.start(o); main._connect_to("127.0.0.1", o.port, "x")
	while main.client.status != GameClient.Status.PLAYING or main.overlay == null: await wait(0.2)
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	main = load("res://main.tscn").instantiate(); add_child(main)
	Settings.values["shadows"] = int(arg("shadows", "0")); Settings.values["quality"] = int(arg("quality", "1")); Settings.values["antialiasing"] = int(arg("aa", "0")); Settings.values["player_name"] = arg("name", "Tester"); Settings.values["show_net"] = false; Settings.values["resolution"] = int(arg("res", "0")); Settings.values["look"] = int(arg("look", "2")); Settings.apply()
	await wait(0.4)
	for act in arg("acts", "menu").split(","): await call("act_" + act)
	main._quit()
func act_menu() -> void:
	Settings.values["player_name"] = "Player"; main._open_menu(); await wait(0.6); await shot("menu")
	main.menu.quick.emit(); await wait(0.5); await shot("askname"); Settings.values["player_name"] = "Tester"
	main.menu.show_home(); await wait(0.2)
	main.menu.show_host() if main.menu.has_method("show_host") else null; await wait(0.4); await shot("host")
func act_picker() -> void:
	await start(1); await wait(1.2); Settings.values["number_on"] = false; main._open_picker(); await wait(1.0); await shot("picker_off")
	Settings.values["number_on"] = true; Settings.values["number"] = 7; main._open_picker(); await wait(1.0); main.overlay._select(3); await wait(0.6); await shot("picker_on")
	main.overlay._go(); await wait(1.5); await shot("spawned")
func act_windows() -> void:
	if main.client == null: await start(0, 1); main.overlay._go()
	while not main.client.alive: await wait(0.2)
	freeze_bots(); main.client.input_override = drive
	var w: SimWorld = main.server.world; var best: SimWorld.Pane = null
	for p in w.panes: if p.width > 1.6 and p.pos.y > 1.0 and p.pos.y < 2.4 and absf(p.pos.z) < 14.0 and (best == null or p.pos.distance_to(Vector3(4, 1.5, -10)) < best.pos.distance_to(Vector3(4, 1.5, -10))): best = p
	var out: Vector3 = best.to_local.basis.inverse().z.normalized(); if absf((best.pos + out * 3.5).z) > absf(best.pos.z): out = -out
	print("window ", best.id, " at ", best.pos, " out ", out)
	put(me(), Vector3(best.pos.x, 0.2, best.pos.z) + Vector3(out.x, 0, out.z) * 3.2); await ticks(4); look_at_point(best.pos); await wait(0.6); await shot("w0")
	for k in 3:
		btn = PlayerCmd.FIRE; await ticks(2); btn = 0; await ticks(14); look_at_point(best.pos + Vector3(0.1 * k, 0.05 * k, 0)); await shot("w%d" % (k + 1))
	await ticks(3); await shot("w4"); await wait(0.8); await shot("w5")
func act_hits() -> void:
	if main.client == null: await start(0, 2); main.overlay._go()
	while not main.client.alive: await wait(0.2)
	await wait(1.0); freeze_bots(); main.client.input_override = drive
	var foes := bots(1 - me().team); var i := 0
	for f: GameServer.Player in foes: put(f, Vector3(2 + i * 1.6, 0.1, -2.0)); f.brain.yaw = PI; i += 1
	put(me(), Vector3(2.5, 0.1, 5.0)); await ticks(6)
	for f: GameServer.Player in foes: put(f, Vector3(2 + foes.find(f) * 1.6, 0.1, -2.0)); f.protect_until = 0; f.health = 500
	look_at_point(foes[0].state.pos + Vector3(0, 1.1, 0)); await wait(0.5); btn = PlayerCmd.FIRE; await ticks(3); btn = 0; await ticks(12); await shot("body"); await ticks(20)
	look_at_point(foes[0].state.pos + Vector3(0, main.server.def_of(foes[0]).height(0) - 0.12, 0)); await ticks(20); btn = PlayerCmd.FIRE; await ticks(3); btn = 0; await ticks(5); await shot("head"); print("dmg ", me().damage); await ticks(20)
	main.client.hit.emit(76, Protocol.HIT_HEAD, foes[0].state.pos + Vector3(0, 1.6, 0), false); main.client.hit.emit(38, 0, foes[0].state.pos + Vector3(0, 1.1, 0), false); await shot("head2")
	foes[0].health = 60; btn = PlayerCmd.FIRE; await ticks(3); btn = 0; await ticks(5); await shot("kill"); await wait(2.0); await shot("kill2")
	Input.action_press("scoreboard"); await wait(0.6); await shot("board"); Input.action_release("scoreboard")
func act_heat() -> void:
	if main.client == null: await start(3, 4); main.overlay._go()
	while not main.client.alive: await wait(0.2)
	await wait(1.2); freeze_bots(); main.client.input_override = drive; var i := 0
	for f: GameServer.Player in bots(1 - me().team): put(f, Vector3(-6 + i * 1.7, 0.1, -3.0)); f.brain.yaw = 0.4 * i; i += 1
	put(me(), Vector3(-3, 0.1, 16.0)); await ticks(6); look_at_point(Vector3(-3.3, 1.2, -3)); await wait(0.5)
	btn = PlayerCmd.AIM; await wait(1.0); await shot("scope"); btn = PlayerCmd.AIM | PlayerCmd.ABILITY; await ticks(4); btn = PlayerCmd.AIM; await wait(0.7); await shot("heat"); await wait(0.5); await shot("heat2")
func act_car() -> void:
	if main.client == null: await start(0, 0); main.overlay._go()
	while not main.client.alive: await wait(0.2)
	main.client.input_override = drive; put(me(), Vector3(-44, 0.2, 0)); await ticks(5); want_yaw = -PI / 2; btn = PlayerCmd.ABILITY; await ticks(4); btn = 0; await wait(0.8)
	var n := 0
	for x: float in [-28.0, 0.0, 22.0, 34.0]:
		me().state.car_pos = Vector3(x, 0.3, 1.0); me().state.car_yaw = -PI / 2; me().state.ability_t = 900; await wait(0.8); await shot("car%d" % n); n += 1
func act_shells() -> void:
	if main.client == null: await start(1, 0); main.overlay._go()
	while not main.client.alive: await wait(0.2)
	main.client.input_override = drive; put(me(), Vector3(-10, 0.2, 2)); want_yaw = -PI / 2
	await wait(0.6); for k in 6: btn = PlayerCmd.FIRE; await ticks(4); btn = 0; await ticks(56)
	for k in 14: await ticks(12); await shot("sh%02d" % k)
func act_shade() -> void:
	if main.client == null: await start(int(arg("cls", "0")), 2); main.overlay._go()
	while not main.client.alive: await wait(0.2)
	await wait(0.8); freeze_bots(); main.client.input_override = drive
	var mates := bots(me().team); var foes := bots(1 - me().team); var i := 0
	for spot: Array in [["sun", Vector3(3, 0.1, 0.5), 0.56, -0.95], ["sun_far", Vector3(3, 0.1, 0.5), 0.56, -0.35], ["inside", Vector3(-6.0, 0.13, -11.2), 0.4, -0.6], ["upstairs", Vector3(-21.0, 3.65, -12.0), 0.4, -0.5], ["curb", Vector3(3.0, 0.13, -4.75), 0.56, -1.0], ["shade", Vector3(5, 0.13, 6.2), 0.9, -0.6]]:
		put(me(), spot[1]); want_yaw = spot[2]; want_pitch = spot[3]; await ticks(6)
		var ahead := Vector3(-sin(spot[2]), 0, -cos(spot[2])); var n := 0
		for f: GameServer.Player in mates.slice(0, 1) + foes.slice(0, 1): put(f, spot[1] + ahead * (2.6 + n * 0.8) + Vector3(cos(spot[2]), 0, -sin(spot[2])) * (0.9 - n * 1.9)); f.brain.yaw = spot[2] + 2.0 + n; n += 1
		await ticks(20); await shot("sh_%s" % spot[0]); i += 1
		if arg("dbg", "") == "2":
			var g2: GroundShade = main.client._shade; g2.position.y = 10.0; await wait(1.3); await shot("no_%s" % spot[0]); g2.position.y = 0.0; await wait(1.3); await shot("ye_%s" % spot[0])
		if arg("dbg", "") == "1":
			var g: GroundShade = main.client._shade; print(spot[0], " count ", g._count, " me ", main.client._my_body.position)
			for k in g._count: print("   ", g.multimesh.get_instance_transform(k).origin, " y ", g.multimesh.get_instance_transform(k).basis.y.y, " c ", g.multimesh.get_instance_color(k), " d ", g.multimesh.get_instance_custom_data(k))
			for r: RemotePlayer in main.client.remotes.values(): print("   remote ", r.id, " ", r.shown, " ", r.shown_pos, " ground ", r.shown_flags & 2, " sole ", r.model.sole(0) if r.model else null)
	put(me(), Vector3(3, 0.1, 0.5)); want_yaw = 0.56; want_pitch = -0.6; btn = PlayerCmd.CROUCH | PlayerCmd.AIM; await ticks(40); await shot("sh_crouch"); btn = 0; await ticks(20)
	my = 127; btn = PlayerCmd.SPRINT; await ticks(26); await shot("sh_run"); my = 0; btn = PlayerCmd.JUMP; await ticks(14); await shot("sh_jump"); btn = 0
	if me().class_index == 0: put(me(), Vector3(3, 0.1, 0.5)); want_yaw = 0.56; await ticks(10); btn = PlayerCmd.ABILITY; await ticks(4); btn = 0; await wait(0.8); me().state.car_pos = Vector3(1.2, 0.05, -2.6); me().state.car_yaw = 0.56 + PI; await wait(1.2); await shot("sh_car")
func act_end() -> void:
	if main.client == null: await start(1, 6); main.overlay._go()
	while not main.client.alive: await wait(0.2)
	await wait(1.0); Input.action_press("scoreboard"); await wait(0.5); await shot("tab"); Input.action_release("scoreboard"); await wait(0.3)
	main.server.scores.assign([39, 24]); main.server._broadcast(GameConst.CH_CONTROL, main.server._match_message()); Input.action_press("scoreboard"); await wait(0.8); await shot("tab2"); Input.action_release("scoreboard")
	main.server.scores.assign([50, 24]); await wait(2.5); await shot("end")
func act_settings() -> void:
	main._open_menu(); await wait(0.4); main.menu.show_settings() if main.menu.has_method("show_settings") else null; await wait(0.4)
	for t in [0, 3]:
		var pg: Node = main.find_children("*", "SettingsPage", true, false)[0]; pg._show_tab(t); await wait(0.3); var sc: Array = pg.find_children("*", "ScrollContainer", true, false); if t == 0 and not sc.is_empty(): sc[-1].scroll_vertical = 400
		await wait(0.3); await shot("set%d" % t)
func act_dbg() -> void:
	await start(0, 2); main.overlay._go()
	while not main.client.alive: await wait(0.2)
	await wait(1.0); var c: GameClient = main.client; var g: GroundShade = c._shade
	print("vis ", g.visible, " count ", g._count, " edges ", g._edges, " me ", c._my_body.position, " sole ", c._my_body.sole(0), c._my_body.sole(1), " ground ", c.state.on_ground)
	for i in g._count: print(i, " ", g.multimesh.get_instance_transform(i), " c ", g.multimesh.get_instance_color(i), " d ", g.multimesh.get_instance_custom_data(i))
	want_pitch = -1.3; c.input_override = drive; await wait(1.0); await shot("dbg")
	var m := ShaderMaterial.new(); var sh := Shader.new(); sh.code = (load("res://shaders/ground_shade.gdshader") as Shader).code.replace("ALPHA = dark;", "ALPHA = max(dark, 0.3);").replace("ALBEDO = vec3(0.0);", "ALBEDO = vec3(1.0, 0.0, 0.0);"); m.shader = sh; g.material_override = m; await wait(1.0); await shot("dbg2")
	print("tree ", g.is_visible_in_tree(), " mat ", g.material_override, " layers ", g.layers, " cam ", c.camera.cull_mask, " pos ", g.global_transform, " n ", g.multimesh.visible_instance_count)
	g.multimesh.custom_aabb = AABB(); await wait(1.0); await shot("dbg3")

func act_dbg2() -> void:
	await start(0, 2); main.overlay._go()
	while not main.client.alive: await wait(0.2)
	await wait(0.8); freeze_bots(); main.client.input_override = drive; var foes := bots(1 - me().team)
	put(me(), Vector3(-6.0, 0.13, -11.2)); want_yaw = 0.4; want_pitch = -0.6; await ticks(6)
	put(foes[0], Vector3(-6.18, 0.13, -13.5)); foes[0].brain.yaw = 2.4; await ticks(30); var g: GroundShade = main.client._shade
	for k in 4: await shot("a%d" % k); g.position.y = 10.0 if k % 2 == 0 else 0.0; await wait(1.5)
func act_hell() -> void:
	await start(3, 4); main.overlay._go()
	while not main.client.alive: await wait(0.2)
	await wait(1.0); freeze_bots(); main.client.input_override = drive; var i := 0; var foes := bots(1 - me().team)
	for f: GameServer.Player in foes: put(f, Vector3(-3 + i * 1.7, 0.1, -3.0)); f.brain.yaw = 0.4 * i; i += 1
	put(me(), Vector3(-2, 0.1, 12.0)); await ticks(8); for f: GameServer.Player in foes: f.protect_until = 0
	look_at_point(Vector3(-1.6, 0.1, -2.6)); btn = PlayerCmd.AIM; await wait(1.2); btn = PlayerCmd.AIM | PlayerCmd.ABILITY; await ticks(4); btn = PlayerCmd.AIM; await wait(1.0); await shot("h_scope")
	btn = PlayerCmd.AIM | PlayerCmd.FIRE; await ticks(3); btn = PlayerCmd.AIM; await shot("h_boom1"); await shot("h_boom2"); await wait(1.0); await shot("h_after"); print("left: ", foes.map(func(f: GameServer.Player) -> int: return f.health if f.alive else 0))
	btn = 0; await wait(1.4); look_at_point(foes[2].state.pos + Vector3(0, 1.0, 0)); await ticks(3); btn = PlayerCmd.FIRE; await ticks(3); btn = 0; await shot("h_hip1"); await shot("h_hip2")
