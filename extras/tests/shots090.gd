extends "res://extras/tests/game81.gd"
# Pictures out of a real match for 0.9.0: camos and skins in the map's light, the special bar under the
# health and its flash, and the impact grenade in the hand. --only=camos,others,hud,impact --out=/tmp/g90


func _ready() -> void:
	var only := ""
	out = "/tmp/g90"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	for pair: Array in [["window_mode", 0], ["shadows", 1], ["quality", 1], ["antialiasing", 1], ["player_name", "Tester"], ["resolution", 0], ["news_seen", "99"], ["gear", {}], ["cosmetics", {}], ["sights", {}], ["volume", 0]]:
		Settings.values[pair[0]] = pair[1]
	ProgressLab.somebody_new()
	ProgressLab.everything()
	RenderingServer.render_loop_enabled = false
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await wait(0.4)
	MyCosmetics.pick_camo("jim", 3)
	MyCosmetics.pick_skin("rifle", 3)
	MyCosmetics.pick_skin("knuckles", 4)
	main._practice_port = 45555 + randi() % 300
	main._token = "x"
	main._mode = main.Mode.PRACTICE
	main.server = GameServer.new()
	main.add_child(main.server)
	var o: GameServer.Options = main._options()
	o.bot_fill = 2
	main.server.start(o)
	main._connect_to("127.0.0.1", o.port, "x")
	while main.client.status != GameClient.Status.PLAYING or main.overlay == null:
		await wait(0.2)
	main.overlay.deployed.emit(0)
	while not main.client.alive:
		await wait(0.1)
	main.client.input_override = func(_g: GameClient, c: PlayerCmd) -> void: c.buttons = keys[0]; c.move_y = keys[1]
	for what in ["camos", "others", "hud", "impact"]:
		if only == "" or what in only.split(","):
			await call(what)
	print("ok ", n)
	get_tree().quit()


func camos() -> void:
	gear(0, 0, 0, 0)
	hold = Vector3(-18, 0.1, -25.6)
	await spawn(0)
	await wait(0.6)
	await shot("arms_flames_rifle_neon")
	gear(0, 0, 0, 1)
	await spawn(0)
	main.client._want = 2
	await wait(0.8)
	await shot("knuckles_gold")


## Somebody of the other team and somebody of our own, each with a camo and a skinned gun.
func others() -> void:
	gear(0, 0, 0, 0)
	await spawn(0)
	var them := bot()
	var mate: GameServer.Player
	for p: GameServer.Player in main.server.players.values():
		if p.is_bot and p.team == me().team:
			mate = p
	mate.brain = Doll.new(main.server, mate, 1)
	(mate.brain as Doll).yaw = PI / 2
	for row: Array in [[1, 1], [3, 4], [4, 2]]:
		for who: Array in [[them, Vector3(-25.6, 0.1, -26.9)], [mate, Vector3(-25.6, 0.1, -25.1)]]:
			var p: GameServer.Player = who[0]
			var worn := Cosmetics.plain()
			worn[p.class_index] = row[0]
			var gun := String(main.server.def_of(p).primary.model)
			if gun in Cosmetics.GUNS:
				worn[Cosmetics.CLASSES + Cosmetics.GUNS.find(gun)] = row[1]
			p.worn = worn
			p.state.pos = who[1]
			p.state.vel = Vector3.ZERO
		main.server._roster_dirty = true
		hold = Vector3(-25.6, 0.1, -26.9)
		me().state.pos = Vector3(-29.4, 0.1, -26)
		main.client.yaw = -PI / 2
		main.client.pitch = -0.05
		await wait(1.0)
		mate.state.pos = Vector3(-25.6, 0.1, -25.1)
		await wait(0.3)
		await shot("others_camo%d_skin%d" % row)
	mate.state.pos = Vector3(30, 0.1, 30)


func hud() -> void:
	gear(0, 0, 0, 0)
	hold = Vector3(-18, 0.1, -25.6)
	await spawn(0)
	for p: GameServer.Player in main.server.players.values():
		if p.is_bot and not p.brain is Doll:
			p.brain = Doll.new(main.server, p, 1)
	await wait(0.3)
	safe = false
	me().health = 60
	me().state.ability_cd = 700
	await wait(0.6)
	await shot("bar_charging")
	me().state.ability_cd = 30
	var hud_: Hud = main.hud
	var before := hud_._chimed_at
	for i in 200:
		await wait(0.02)
		if hud_._chimed_at != before:
			break
	await wait(0.2)
	await shot("bar_flash")
	await wait(1.5)
	await shot("bar_full")
	safe = true


func impact() -> void:
	gear(0, 0, 4, 0)
	hold = Vector3(-14, 0.1, -25.6)
	await spawn(0)
	main.client._want = 3
	await wait(0.8)
	await shot("impact_in_hand")
	keys = [PlayerCmd.FIRE, 0]
	await wait(1.2)
	await shot("impact_pulled")
	keys = [0, 0]
	await wait(0.12)
	await shot("impact_leaves")
