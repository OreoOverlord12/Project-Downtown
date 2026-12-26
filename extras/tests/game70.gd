extends Node
# Pictures out of a real match for 0.7.0. --only=carl,mine,daze,ping,pingdecoy,door,bat,guns
var main: Node; var keys := [0, 0]; var n := 0; var hold := Vector3(-16, 0.1, -25.6); var held := true; var hp := 100; var safe := true; var pins := {}
func wait(s: float) -> void:
	RenderingServer.render_loop_enabled = false; await get_tree().create_timer(maxf(s, 0.01)).timeout
func shot(what: String) -> void:
	RenderingServer.render_loop_enabled = true; for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("/tmp/g70/%02d_%s.png" % [n, what]); n += 1; print("shot ", what, " ", Time.get_ticks_msec()); RenderingServer.render_loop_enabled = false
func me() -> GameServer.Player: return main.server.players[main.client.my_id]
func bot() -> GameServer.Player:
	for p: GameServer.Player in main.server.players.values(): if p.is_bot and p.decoy_of == 0 and p.team != me().team: return p
	return null
func _process(_d: float) -> void:
	if main == null or main.server == null or main.client == null or not main.client.alive or not held: return
	var b := bot(); if b != null: b.state.pos = hold; b.state.vel = Vector3.ZERO; b.health = hp
	for id: int in pins: if main.server.players.has(id): main.server.players[id].state.pos = pins[id]; main.server.players[id].state.vel = Vector3.ZERO
	if safe and me() != null and me().alive: me().health = maxi(me().health, 90)
func gear(m: Array, second: int, nade: int) -> void:
	var d: Array[ClassDef] = main.client.defs; for i in 5: MyGear.pick_main(d[i], m[i])
	for i in 5: MyGear.pick_second(d[i], (second + 1 if second > 0 else 0) if i == 4 else second); MyGear.pick_nade(d[i], nade)
func spawn(cls: int, at := Vector3(-29.4, 0.1, -26), yaw := -PI / 2) -> void:
	main.client.deploy(cls); if main.client.alive: main.client.ask_respawn()
	await wait(0.3); while not main.client.alive: await wait(0.1)
	await wait(0.3); me().state.ability_cd = 0; me().state.pos = at; main.client.yaw = yaw; main.client.pitch = 0.0; me().protect_until = 0; await wait(0.4); main.client.dazed = 0.0
func press(k: int, s := 0.08) -> void: keys = [keys[0] | k, 0]; await wait(s); keys = [keys[0] & ~k, 0]
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/g70"); Settings.values["window_mode"] = 0; Settings.values["shadows"] = 0; Settings.values["quality"] = 1; Settings.values["antialiasing"] = 0; Settings.values["player_name"] = "Mason"; Settings.values["resolution"] = 0; Settings.values["news_seen"] = "99"; Settings.values["gear"] = {}
	main = load("res://main.tscn").instantiate(); add_child(main); await wait(0.4)
	main._practice_port = 45555 + randi() % 300; main._token = "x"; main._mode = main.Mode.PRACTICE; main.server = GameServer.new(); main.add_child(main.server); var o: GameServer.Options = main._options(); o.bot_fill = 1; main.server.start(o); main._connect_to("127.0.0.1", o.port, "x")
	while main.client.status != GameClient.Status.PLAYING or main.overlay == null: await wait(0.2)
	main.overlay.deployed.emit(4); while not main.client.alive: await wait(0.1)
	main.client.input_override = func(_g: GameClient, c: PlayerCmd) -> void: c.buttons = keys[0]; c.move_y = keys[1]
	var only := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--only="): only = a.trim_prefix("--only=")
	for what in ["carl", "mine", "daze", "ping", "pingdecoy", "reloads", "door", "bat", "guns"]:
		if only == "" or what in only.split(","): await call(what)
	get_tree().quit()
func carl() -> void:
	gear([0, 0, 0, 0, 0], 0, 0); await spawn(4); main.client.pitch = 0.10; await shot("carl_hip")
	hold = Vector3(-18.5, 0.1, -25.6); hp = 150; await press(PlayerCmd.ABILITY, 0.12); await wait(0.13); await shot("bottle_hand"); await wait(0.25); await shot("bottle_fly"); await wait(0.55); print("shot fires ", main.client.fires._views.size(), " ", main.client.fires._views.map(func(v): return [v.node.visible, v.middle, v.since, v.until, main.client.clock.view_tick(), v.spots.size()]), " server ", main.server.blazes.size()); await shot("fire_1"); await wait(0.5); await shot("fire_2"); held = true; await wait(1.0); hold = Vector3(-21.0, 0.1, -29.0); await wait(0.5); await shot("burning_enemy")
	if "--short" in OS.get_cmdline_user_args(): return
	me().state.pos = Vector3(-19.5, 0.1, -26); me().health = 150; await wait(0.5); await shot("me_burning"); me().state.pos = Vector3(-29.4, 0.1, -26); await wait(0.5)
	hold = Vector3(-10, 0.1, -25.6); main.client._want_pistol = false; await wait(1.0); main.client.pitch = 0.0; await shot("launcher_hip"); keys = [PlayerCmd.AIM, 0]; await wait(0.7); await shot("launcher_aim"); main.client.pitch = 0.035; await press(PlayerCmd.FIRE, 0.12); await shot("launcher_fired"); await wait(0.30); await shot("launcher_hit"); await wait(0.2); keys = [0, 0]; await wait(2.2); await shot("launcher_reload"); main.client._want_pistol = true; await wait(1.0); await shot("carl_second"); main.client._want_pistol = false
func mine() -> void:
	gear([0, 0, 0, 0, 0], 0, 1); hold = Vector3(-10, 0.1, -20); await spawn(0); main.client.pitch = -0.65; await press(PlayerCmd.GRENADE, 0.1); await wait(0.4); await shot("mine_floor"); main.client.pitch = 0.6; await wait(0.2); await shot("mine_bad"); main.client.pitch = -0.65; await wait(0.1); await press(PlayerCmd.FIRE); await wait(0.5); await shot("mine_placed"); main.client.yaw = -PI / 2 + 0.6; me().state.pos = Vector3(-29.4, 0.1, -24.4); await wait(0.9); await shot("mine_side")
	var b := bot(); var m := GameServer.Mine.new(); Claymore.find_from(Vector3(-25, 1.6, -23), 0.6, Vector3(-0.35, -0.75, -0.55).normalized(), main.server.world, main.server.tick); main.server._place_mine(b, main.server.defs[0].grenades[1], Claymore.at); await wait(0.6); await shot("mine_enemy")
	hold = main.client.state.pos + Vector3(4, 0, 0)
func daze() -> void:
	gear([0, 0, 0, 0, 0], 0, 2); hold = Vector3(-24, 0.1, -25.6); await spawn(2); main.client.pitch = 0.0; await wait(0.3); await shot("before")
	var g := Grenade.new(); g.set_def(main.server.defs[0].grenades[2]); g.pos = me().state.pos + Vector3(3.5, 0.2, 0.4); g.owner = bot().id; g.team = bot().team; g.thrown_at = main.server.tick; main.server._go_off(g, bot())
	await wait(0.05); print("shot dazed ", main.client.dazed); await shot("conc_bang"); await wait(0.25); await shot("dazed"); await wait(1.4); await shot("dazed_less"); await wait(0.6); await shot("dazed_nearly_over"); await wait(1.0); await shot("dazed_over")
func ping() -> void:
	gear([0, 0, 0, 0, 0], 0, 3); hold = Vector3(-14, 0.1, -38); await spawn(3); main.client.pitch = 0.0; await press(PlayerCmd.GRENADE, 0.1); await wait(1.62); await shot("ping_bang"); await wait(0.4); main.client.yaw = -PI / 2 + 0.55; main.client.pitch = 0.0; await wait(0.4); await shot("ping_marks"); me().marked_until = main.server.tick + 600; await wait(0.3); await shot("pinged")
func pingdecoy() -> void:
	# Red above a real enemy, yellow above Tucker's copies, seen through nothing and through a wall.
	gear([0, 0, 0, 0, 0], 0, 3); hold = Vector3(-14, 0.1, -25.6); await spawn(0); var sv: GameServer = main.server; var b := bot(); b.yaw_q = 0; sv._make_decoys(b, sv.defs[2]); await wait(0.15); var i := 0
	for q: GameServer.Player in sv.players.values():
		if q.decoy_of == b.id: pins[q.id] = hold + Vector3(2.0 * i, 0, -2.5 + 5.0 * (i % 2)); i += 1
	for q: GameServer.Player in sv.players.values(): if q.team != me().team: q.marked_until = sv.tick + 600
	await wait(0.2); await shot("ping_decoy"); print("shot marks ", main.client.remotes.values().map(func(r: RemotePlayer) -> Array: return [r.id, r.decoy_of_someone, r.shown, (r.shown_flags & Protocol.F_MARKED) != 0])); me().marked_until = sv.tick + 600; await wait(0.3); await shot("ping_decoy_me")
func reloads() -> void:
	# Casings flying out: your own, and the way others see it (a bot next to us reloads).
	for row: Array in [["double", 1, [0, 1, 0, 0, 0], 0, 0, [0.30, 0.42, 0.55, 0.9]], ["launcher", 4, [0, 0, 0, 0, 0], 0, 0, [0.30, 0.42, 0.55, 2.2]], ["revolver", 0, [0, 0, 0, 0, 0], 1, 1, [0.22, 0.32, 0.45, 1.0]]]:
		gear(row[2], row[3], 0); hold = Vector3(-14, 0.1, -25.6); await spawn(row[1]); main.client._want_pistol = row[4] == 1; await wait(1.0); main.client.pitch = -0.1
		var p := me(); p.state.set_loaded(0 if row[4] == 0 else 2); main.client.state.set_loaded(p.state.loaded()); await wait(0.05); await press(PlayerCmd.RELOAD, 0.05); var gone := 0.05
		for at: float in row[5]: await wait(at - gone); gone = at; await shot("%s_%.2f" % [row[0], at])
		var b := bot(); print("shot casings ", main.client.effects._shells.size(), " ", b != null)
func door() -> void:
	gear([0, 0, 0, 0, 0], 0, 0); await spawn(0); var d: SimWorld.Door = null
	for q: SimWorld.Door in main.server.world.doors: if q.glass and (d == null or q.pos.distance_to(Vector3(3, 0, 0)) < d.pos.distance_to(Vector3(3, 0, 0))): d = q
	var out := Vector3(sin(d.yaw), 0, cos(d.yaw)); if main.server.world.ray_world(d.pos + Vector3(0, 1, 0) + out * 0.3, d.pos + Vector3(0, 1, 0) + out * 4.5): out = -out
	me().state.pos = d.pos + out * 4.2 + Vector3(0, 0.1, 0); main.client.yaw = atan2(out.x, out.z); main.client.pitch = -0.08; hold = d.pos - out * 4.0; await wait(0.6); await shot("door_whole"); keys = [PlayerCmd.FIRE, 0]; await wait(0.36); keys = [0, 0]; await shot("door_breaks"); await wait(0.8); await shot("door_broken"); print("door glass gone ", d.glass_gone, " kills ", bot().health)
func bat() -> void:
	gear([0, 0, 0, 0, 0], 2, 0); hold = Vector3(-27.9, 0.1, -26); await spawn(1); main.client._want_pistol = true; await wait(0.8); await shot("bat"); keys = [PlayerCmd.FIRE, 0]; await wait(0.10); await shot("bat_hit"); keys = [0, 0]; await wait(0.1); await shot("bat_after"); main.client._want_pistol = false
func guns() -> void:
	gear([1, 2, 1, 2, 0], 1, 0); hold = Vector3(-16, 0.1, -25.6)
	await spawn(1); keys = [PlayerCmd.FIRE, 0]; await wait(0.12); await shot("auto_shotgun"); keys = [0, 0]; await spawn(3); keys = [PlayerCmd.AIM, 0]; Settings.values["sights"] = {"dmr": {"mark_shape": 1, "mark_color": 1}}; await wait(1.0); await shot("dmr_scope"); keys = [0, 0]
