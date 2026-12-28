extends "res://extras/tests/game81.gd"
# Pictures out of a real match on Creekside: swimming, wading, splashes, a grenade in the water. --only=swim,wade,other,boom,spawns --out=/tmp/creek
class Swimmer extends Doll:
	var forward := 0
	func think() -> PlayerCmd:
		cmd.move_x = 0; cmd.move_y = forward; cmd.buttons = btn | PlayerCmd.slot(want); cmd.set_look(yaw, 0.0); return cmd


func _ready() -> void:
	var only := ""
	out = "/tmp/creek"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	for pair: Array in [["window_mode", 0], ["shadows", 0], ["quality", 1], ["antialiasing", 1], ["player_name", "Tester"], ["resolution", 0], ["news_seen", "99"], ["gear", {}], ["cosmetics", {}], ["sights", {}], ["volume", 0], ["host_map", "res://maps/creekside.tscn"]]:
		Settings.values[pair[0]] = pair[1]
	ProgressLab.somebody_new()
	ProgressLab.everything()
	RenderingServer.render_loop_enabled = false
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await wait(0.4)
	main._practice_port = 45555 + randi() % 300
	main._token = "x"
	main._mode = main.Mode.PRACTICE
	main.server = GameServer.new()
	main.add_child(main.server)
	var o: GameServer.Options = main._options()
	o.bot_fill = 1
	print("map ", o.map_path)
	main.server.start(o)
	main._connect_to("127.0.0.1", o.port, "x")
	while main.client.status != GameClient.Status.PLAYING or main.overlay == null:
		await wait(0.2)
	main.overlay.deployed.emit(0)
	while not main.client.alive:
		await wait(0.1)
	held = false
	main.client.input_override = func(_g: GameClient, c: PlayerCmd) -> void:
		c.buttons = keys[0]
		c.move_y = keys[1]
	for what in ["swim", "wade", "other", "boom", "spawns"]:
		if only == "" or what in only.split(","):
			await call(what)
	print("ok ", n)
	get_tree().quit()


## Puts the bot somewhere and lets it swim, wade or walk that way.
func doll(at: Vector3, yaw: float, forward := 127) -> GameServer.Player:
	var b := bot()
	if not b.brain is Swimmer:
		b.brain = Swimmer.new(main.server, b, 1)
	(b.brain as Swimmer).yaw = yaw
	(b.brain as Swimmer).forward = forward
	b.state.pos = at
	b.state.vel = Vector3.ZERO
	b.health = 100
	return b


func swim() -> void:
	gear(0, 0, 0, 0)
	await spawn(0, Vector3(1.5, -1.9, 6.5), PI + 0.95)
	main.client.pitch = -0.10
	keys = [0, 127]
	await wait(0.35)
	for i in 5:
		await shot("swim_%d" % i)
		await wait(0.22)
	keys = [0, 0]


func wade() -> void:
	gear(0, 0, 0, 0)
	await spawn(0, Vector3(23.5, -1.3, 25.5), PI * 0.5)
	main.client.pitch = -0.22
	keys = [0, 127]
	await wait(0.5)
	await shot("wade")
	keys = [PlayerCmd.FIRE, 0]
	main.client.pitch = -0.30
	await wait(0.35)
	await shot("wade_fire")
	keys = [0, 0]


func other() -> void:
	gear(0, 0, 0, 0)
	await spawn(0, Vector3(11.5, 0.15, 5.0), PI + 0.75)
	for row: Array in [["near", Vector3(4.0, -2.2, 9.0), PI + 1.1, Vector3(11.5, 0.15, 5.0), PI + 0.75, -0.35], ["far", Vector3(9.0, -2.2, 14.5), PI + 0.9, Vector3(3.0, 0.15, 1.5), PI + 0.45, -0.12]]:
		me().state.pos = row[3]
		main.client.yaw = row[4]
		main.client.pitch = row[5]
		doll(row[1], row[2])
		await wait(0.5)
		var eye: Vector3 = main.client.state.eye()
		for i in 4:
			var to: Vector3 = bot().state.pos + Vector3(0, 1.4, 0) - eye
			main.client.yaw = atan2(-to.x, -to.z)
			main.client.pitch = atan2(to.y, Vector2(to.x, to.z).length())
			await wait(0.05)
			await shot("other_%s%d" % [row[0], i])
			await wait(0.24)
	# wading through the shallow spot
	me().state.pos = Vector3(-14.5, 0.15, -23)
	doll(Vector3(-24.0, -1.4, -22.5), PI * 0.5)
	await wait(0.3)
	var eye: Vector3 = main.client.state.eye()
	for i in 2:
		var to: Vector3 = bot().state.pos + Vector3(0, 1.1, 0) - eye
		main.client.yaw = atan2(-to.x, -to.z)
		main.client.pitch = atan2(to.y, Vector2(to.x, to.z).length())
		await wait(0.05)
		await shot("other_wade%d" % i)
		await wait(0.3)


func boom() -> void:
	gear(0, 0, 0, 0)
	await spawn(0, Vector3(13.0, 0.15, 6.5), PI + 0.95)
	doll(Vector3(-40, 0.2, 30), 0.0, 0)
	main.client.pitch = -0.38
	await wait(0.3)
	keys = [PlayerCmd.GRENADE, 0]
	await wait(0.1)
	keys = [0, 0]
	for i in 26:
		await wait(0.12)
		if not main.client.water._rings.is_empty():
			await shot("grenade_%d" % i)


func spawns() -> void:
	gear(0, 0, 0, 0)
	await spawn(0, Vector3(-99.8, 0.4, 2.6), -PI / 2)
	await wait(0.4)
	await shot("red_porch")
