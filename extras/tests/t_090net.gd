extends Node
const ProgressLab := preload("res://extras/tests/progress_lab.gd")
# 0.9.0 in a real match, with the player connected to their own host over the network: camos and skins,
# vehicles that burn and blow up, the special coming sooner with kills, its chime, and aim assist.

var main: Node
var fails := 0
var checks := 0
var keys := 0
var heard: Array = [] ## the kill feed: [victim, cause]


func check(what: String, ok: bool, more: Variant = "") -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL ", what, "  ", more)
	else:
		print("  ok ", what)


func wait(s: float) -> void:
	await get_tree().create_timer(maxf(s, 0.01)).timeout


func me() -> GameServer.Player:
	return main.server.players[main.client.my_id]


func bots(enemy: bool) -> Array:
	return main.server.players.values().filter(func(p: GameServer.Player) -> bool: return p.is_bot and p.decoy_of == 0 and (p.team != me().team) == enemy)


## Somebody who stands where they're put and does nothing.
class Doll extends BotBrain:
	var cmd := PlayerCmd.new()
	func on_spawn(_y: float) -> void: pass
	func on_hurt(_b: GameServer.Player) -> void: pass
	func think() -> PlayerCmd:
		cmd.move_x = 0
		cmd.move_y = 0
		cmd.buttons = PlayerCmd.slot(0)
		return cmd


func freeze() -> void:
	for p: GameServer.Player in main.server.players.values():
		if p.is_bot and not p.brain is Doll:
			p.brain = Doll.new(main.server, p, 1)


## Puts a bot somewhere, alive.
func put(b: GameServer.Player, at: Vector3) -> void:
	if not b.alive:
		b.respawn_tick = main.server.tick + 1
		for i in 100:
			await wait(0.1)
			if b.alive:
				break
	b.state.pos = at
	b.state.vel = Vector3.ZERO
	b.health = 250
	b.protect_until = 0


func _ready() -> void:
	for pair: Array in [["window_mode", 0], ["shadows", 0], ["player_name", "Tester"], ["news_seen", "99"], ["gear", {}], ["cosmetics", {}], ["sights", {}], ["volume", 0]]:
		Settings.values[pair[0]] = pair[1]
	ProgressLab.somebody_new()
	ProgressLab.everything()
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await wait(0.4)
	var defs := ClassDef.load_all()
	var jim := 0
	for i in defs.size():
		if defs[i].body == "jim":
			jim = i
	MyCosmetics.pick_camo("jim", 4)
	MyCosmetics.pick_camo("bob", 2)
	MyCosmetics.pick_skin("rifle", 4)
	MyCosmetics.pick_skin("pistol", 3)
	main._practice_port = 45555 + randi() % 300
	main._token = "x"
	main._mode = main.Mode.PRACTICE
	main.server = GameServer.new()
	main.add_child(main.server)
	var o: GameServer.Options = main._options()
	o.bot_fill = 3
	main.server.start(o)
	main._connect_to("127.0.0.1", o.port, "x")
	while main.client.status != GameClient.Status.PLAYING or main.overlay == null:
		await wait(0.2)
	main.overlay.deployed.emit(jim)
	while not main.client.alive:
		await wait(0.1)
	main.client.input_override = func(_g: GameClient, c: PlayerCmd) -> void: c.buttons = keys
	main.client.feed.connect(func(_killer: GameClient.Entry, victim: GameClient.Entry, cause: int, _code: int) -> void: heard.append([victim.id, cause]))
	await wait(1.0)
	freeze()
	me().protect_until = 0
	await cosmetics(jim)
	await vehicles()
	await haste()
	await chime()
	await aim_assist()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


func cosmetics(jim: int) -> void:
	print("--- camos and skins")
	var c: GameClient = main.client
	var want := MyCosmetics.all()
	check("the host has what we have on", me().worn == want, [me().worn, want])
	check("and tells everybody", c.roster[c.my_id].worn == want, c.roster[c.my_id].worn)
	check("the camo is on our own arms", c.view_model._camo == 4, c.view_model._camo)
	check("the skin is on the rifle in our hands", c.view_model.weapon != null and Cosmetics.skin(want, c.view_model.weapon.model) == 4, c.view_model.weapon.model if c.view_model.weapon != null else "")
	check("that gun is drawn with it", (c.view_model.weapon.body.material_override as ShaderMaterial).get_shader_parameter("skin") == 4)
	check("bots wear none", c.roster.values().all(func(e: GameClient.Entry) -> bool: return not e.is_bot or e.worn == Cosmetics.plain()))
	MyCosmetics.pick_camo("jim", 1)
	MyCosmetics.pick_skin("rifle", 2)
	c.send_look()
	await wait(0.6)
	check("changed in the middle of the match: the host", Cosmetics.camo(me().worn, jim) == 1 and Cosmetics.skin(me().worn, "rifle") == 2, me().worn)
	check("our arms and gun too", c.view_model._camo == 1 and (c.view_model.weapon.body.material_override as ShaderMaterial).get_shader_parameter("skin") == 2)
	# Somebody else, as if they were a player with things on.
	var b: GameServer.Player = bots(true)[0]
	await put(b, Vector3(-18, 0.1, -25.6))
	var theirs := Cosmetics.plain()
	theirs[b.class_index] = 3
	var gun := String(main.server.def_of(b).primary.model)
	theirs[Cosmetics.CLASSES + Cosmetics.GUNS.find(gun)] = 4
	b.worn = theirs
	main.server._roster_dirty = true
	await wait(1.0)
	var r: RemotePlayer = c.remotes.get(b.id)
	check("somebody else's camo arrives", c.roster[b.id].worn == theirs and r != null and r.model != null, c.roster[b.id].worn)
	if r != null and r.model != null:
		check("and is on their body", (r.model._mat.get_shader_parameter("camo")) == 3, r.model._mat.get_shader_parameter("camo"))
		check("their skin is on their gun", r.model.weapon.body.material_override.get_shader_parameter("skin") == 4, [gun, r.model.weapon.model])
	b.worn = Cosmetics.plain()
	main.server._roster_dirty = true


func vehicles() -> void:
	print("--- vehicles")
	var c: GameClient = main.client
	var fires: CarFires = main.server.car_fires
	var data: MapVehicles = main.server.map.vehicles
	var world: SimWorld = main.server.world
	check("there are vehicles", fires.cars.size() == 28, fires.cars.size())
	# Shoot one, from where nothing is in the way.
	var car := -1
	var stand := Vector3.ZERO
	for i in data.count():
		var middle := data.middle(i)
		for k in 8:
			var from := middle + Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0)) * 6.0
			from.y = data.place(i).origin.y + 0.1
			var eye := from + Vector3(0, 1.55, 0)
			var hit: bool = world.ray(eye, middle, main.server.tick)
			if hit and main.server.map.vehicle_at(world.ray_body, world.ray_part) == i and not world.ray(eye, eye.lerp(middle, 0.6), main.server.tick):
				car = i
				stand = from
				break
		if car >= 0:
			break
	check("found a place to shoot one from", car >= 0)
	if car < 0:
		return
	for b: GameServer.Player in bots(true) + bots(false):
		b.state.pos = Vector3(-18 - b.id, 0.1, -25.6)
	me().state.pos = stand
	me().state.vel = Vector3.ZERO
	me().health = 250
	await wait(0.6)
	var to := data.middle(car) - (stand + Vector3(0, 1.55, 0))
	c.yaw = atan2(-to.x, -to.z)
	c.pitch = asin(to.normalized().y)
	await wait(0.4)
	var before := fires.cars[car].health
	keys = PlayerCmd.FIRE
	await wait(0.6)
	keys = 0
	await wait(0.4)
	check("bullets hurt it", fires.cars[car].health < before and fires.cars[car].health > 0.0, [before, fires.cars[car].health])
	me().state.ability_cd = 0
	fires.hurt(car, fires.full(car) * 0.45)
	await wait(0.5)
	check("damaged: it smokes, here and on the host", fires.cars[car].state == Protocol.CarState.SMOKING and c.vehicle_views.state_of(car) == Protocol.CarState.SMOKING, [fires.cars[car].state, c.vehicle_views.state_of(car)])
	fires.hurt(car, fires.full(car))
	await wait(0.5)
	check("finished off: it burns", fires.cars[car].state == Protocol.CarState.BURNING and c.vehicle_views.state_of(car) == Protocol.CarState.BURNING)
	var since := fires.cars[car].since
	check("for 40 seconds", CarFires.BURN_TICKS == 40 * GameConst.TICK_RATE and CarFires.FLARE_TICKS == 5 * GameConst.TICK_RATE)
	me().state.pos = Vector3(-29.4, 0.1, -26) if data.middle(car).distance_to(Vector3(-29.4, 0.1, -26)) > 15.0 else Vector3(-24, 0.1, 30) # out of the way
	me().state.vel = Vector3.ZERO
	print("    (the car is at ", data.middle(car).snapped(Vector3.ONE), ", we wait at ", me().state.pos.snapped(Vector3.ONE), ")")
	fires.cars[car].since = since - CarFires.BURN_TICKS + 20
	await wait(0.8)
	check("then the flames flare up", fires.cars[car].state == Protocol.CarState.FLARING and c.vehicle_views.state_of(car) == Protocol.CarState.FLARING, [fires.cars[car].state, c.vehicle_views.state_of(car)])
	var victim: GameServer.Player = bots(true)[0]
	var spot := data.middle(car) + (stand - data.middle(car)).normalized() * 3.5
	spot.y = stand.y
	await put(victim, spot)
	heard.clear()
	fires.cars[car].since = main.server.tick - CarFires.FLARE_TICKS + 10
	await wait(1.2)
	check("and it blows up", fires.cars[car].state == Protocol.CarState.WRECK and c.vehicle_views.state_of(car) == Protocol.CarState.WRECK, [fires.cars[car].state, c.vehicle_views.state_of(car)])
	check("it lies as rubble, here and on the host", c.map.is_wreck(car) and main.server.map.is_wreck(car), [c.map.is_wreck(car), main.server.map.is_wreck(car)])
	check("who stood next to it is gone", not victim.alive or victim.health < 250, victim.health)
	if not victim.alive:
		check("the list says it was an explosion", heard.any(func(h: Array) -> bool: return h[0] == victim.id and h[1] == Protocol.Kill.VEHICLE), heard)
	check("a wreck can't be hurt again", true)
	fires.hurt(car, 9999.0)
	check("nothing changes", fires.cars[car].state == Protocol.CarState.WRECK)
	# The next host gets to know.
	var saved := fires.save()
	var theirs := CarFires.new()
	theirs.setup(main.server, data)
	theirs.take_over(saved)
	var same := true
	for i in fires.cars.size():
		same = same and theirs.cars[i].state == fires.cars[i].state and absf(theirs.cars[i].health - fires.cars[i].health) < 1.0
	check("the next host is told: %d cars hurt or gone, all the same there" % (saved.size() / 6), saved.size() % 6 == 0 and saved.size() > 0 and same, saved.size())
	check("we're still alive", me().alive)
	me().health = 250


func haste() -> void:
	print("--- kills bring the special closer")
	var c: GameClient = main.client
	var victim: GameServer.Player = bots(true)[0]
	await put(victim, Vector3(-18, 0.1, -25.6))
	check("both alive", me().alive and victim.alive, [me().alive, victim.alive])
	me().state.ability_t = 0
	me().state.ability_cd = 1800
	main.server._kill(victim, me(), Protocol.Kill.GUN, Vector3.ZERO)
	check("3 seconds off", me().state.ability_cd == 1800 - 180, me().state.ability_cd)
	await wait(0.5)
	check("our screen knows it", c.state.ability_cd <= 1800 - 180 and c.state.ability_cd > 1800 - 180 - 90, c.state.ability_cd)
	await put(victim, Vector3(-18, 0.1, -25.6))
	me().state.ability_cd = 100
	main.server._kill(victim, me(), Protocol.Kill.GUN, Vector3.ZERO)
	check("never below zero", me().state.ability_cd == 0, me().state.ability_cd)
	var friend: GameServer.Player = bots(false)[0]
	await put(friend, Vector3(-19, 0.1, -25.6))
	me().state.ability_cd = 600
	main.server._kill(friend, me(), Protocol.Kill.GUN, Vector3.ZERO)
	check("nothing for your own team", me().state.ability_cd == 600, me().state.ability_cd)


func chime() -> void:
	print("--- the chime")
	var hud: Hud = main.hud
	var before: int = hud._chimed_at
	me().state.ability_cd = 45
	await wait(0.3)
	check("not while it charges", hud._chimed_at == before)
	await wait(1.0)
	check("once it's full", hud._chimed_at > before, [before, hud._chimed_at])
	var at: int = hud._chimed_at
	await wait(3.0)
	check("and only once", hud._chimed_at == at)
	check("the flash is over", hud._flash == 0.0, hud._flash)


func aim_assist() -> void:
	print("--- aim assist")
	var c: GameClient = main.client
	var b: GameServer.Player = bots(true)[0]
	me().state.pos = Vector3(-29.4, 0.1, -26)
	me().state.vel = Vector3.ZERO
	await put(b, Vector3(-19.4, 0.1, -26))
	for other: GameServer.Player in bots(true) + bots(false):
		if other != b:
			other.state.pos = Vector3(30, 0.1, 30 + other.id)
	c.yaw = -PI / 2
	c.pitch = -0.05
	Settings.values.aim_assist = true
	await wait(0.8)
	var r: RemotePlayer = c.remotes.get(b.id)
	check("they can be seen", r != null and r.shown, r)
	if r == null:
		return
	c._pad_aim = true
	var near: float = c._help_aim(0.016, false)
	check("on an enemy with a stick: it helps", near > 0.5, near)
	var home := r.shown_pos
	r.shown_pos = home + Vector3(0, 0, 0.25)
	var yaw := c.yaw
	c._help_aim(0.016, true)
	var turned := angle_difference(yaw, c.yaw)
	var want := angle_difference(atan2(-(home - c.camera.global_position).x, -(home - c.camera.global_position).z), atan2(-(r.shown_pos - c.camera.global_position).x, -(r.shown_pos - c.camera.global_position).z))
	check("the view goes along a bit with them", absf(turned) > 0.001 and signf(turned) == signf(want) and absf(turned) < absf(want), [turned, want])
	r.shown_pos = home
	yaw = c.yaw
	c._pad_aim = false
	r.shown_pos = home + Vector3(0, 0, 0.25)
	near = c._help_aim(0.016, true)
	check("with the mouse: never", near == 0.0 and c.yaw == yaw, [near, angle_difference(yaw, c.yaw)])
	r.shown_pos = home
	c._pad_aim = true
	Settings.values.aim_assist = false
	check("off in the settings: nothing", c._help_aim(0.016, true) == 0.0)
	Settings.values.aim_assist = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		c._pad_aim = true
		var move := InputEventMouseMotion.new()
		move.screen_relative = Vector2(3, 0)
		c._unhandled_input(move)
		check("moving the mouse switches it off", not c._pad_aim)
	else:
		print("  (the mouse can't be caught without a window, not checked)")
	var friend: GameServer.Player = bots(false)[0]
	await put(friend, Vector3(-19.4, 0.1, -26))
	b.state.pos = Vector3(30, 0.1, 20)
	await wait(0.8)
	c.yaw = -PI / 2
	c._pad_aim = true
	check("never on your own team", c._help_aim(0.016, true) == 0.0)
