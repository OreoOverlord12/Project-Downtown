extends SceneTree
# The parked cars, the truck and the bus with the host's own code: what hurts them, when they burn, blow up, whom that
# hurts and who it counts for, a new match and the next host. --map=creekside: the same there.
class Still extends BotBrain:
	var want := PlayerCmd.new(); var yaw := 0.0; var pitch := 0.0; var btn := 0; var fwd := 0; var side := 0; var slot := 0
	func on_spawn(_y: float) -> void: pass
	func on_hurt(_b: GameServer.Player) -> void: pass
	func think() -> PlayerCmd: want.buttons = btn | PlayerCmd.slot(slot); want.move_x = side; want.move_y = fwd; want.set_look(yaw, pitch); return want
class Ears extends GameServer: ## hears what the host tells everybody
	var said: Array[PackedByteArray] = []
	func _broadcast(ch: int, b: StreamPeerBuffer) -> void: said.append(b.data_array.duplicate()); super(ch, b)
var sv: Ears; var fails := 0; var checks := 0
const F := PlayerCmd.FIRE
func ok(what: String, good: bool, note: Variant = "") -> void:
	checks += 1; if not good: fails += 1
	print("  ", "ok   " if good else "FAIL ", what, "  ", note)
func _initialize() -> void: run.call_deferred()
func step(n := 1) -> void: for i in n: sv._physics_process(1.0 / 60)
func clear() -> void:
	sv.players.clear(); sv.grenades.clear(); sv.mines.clear(); sv.blazes.clear(); sv.drops.clear(); sv.scores.assign([0, 0]); sv.phase = Protocol.Phase.PLAYING; sv.phase_end_tick = 0
	sv.car_fires.reset(); sv.car_fires.tell(); sv.said.clear()
	for d in sv.world.doors: d.broken = false; d.open = false; sv.world.set_door_glass(d, false)
	for p in sv.world.panes: sv.world.set_pane(p, false)
func add(id: int, team: int, cls: int, at: Vector3, second := 0, nade := 0, melee := 0) -> GameServer.Player:
	var p := GameServer.Player.new(); p.id = id; p.is_bot = true; p.team = team; p.class_index = cls; p.next_class = cls; p.brain = Still.new(sv, p, 0); p.name = "x%d" % id; p.deployed = true; sv._wait_anew(p); sv.players[id] = p; sv._spawn(p)
	p.gear = Gear.new(); p.gear.put(cls, 0, second, nade, melee); p.kit = p.gear.outfit(sv.defs[cls], cls); var cd := p.state.ability_cd; p.state.reset(at, p.kit, team); p.state.ability_cd = cd; p.protect_until = 0; p.health = p.kit.health; return p
func br(p: GameServer.Player) -> Still: return p.brain as Still
func aim(p: GameServer.Player, at: Vector3) -> void: var g := at - p.state.eye(); br(p).yaw = atan2(-g.x, -g.z); br(p).pitch = atan2(g.y, Vector2(g.x, g.z).length())
func tap(p: GameServer.Player, b: int, n := 2) -> void: var had := br(p).btn; br(p).btn = had | b; step(n); br(p).btn = had
func run() -> void:
	sv = Ears.new(); get_root().add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.bots = false; o.port = 24000 + randi() % 700; o.score_limit = 0; o.time_limit_minutes = 0
	for a in OS.get_cmdline_user_args(): if a.begins_with("--map="): o.map_path = MapList.of(a.trim_prefix("--map=")).path
	await sv.start(o); sv.set_physics_process(false)
	for i in 6: await physics_frame
	step(30)
	for f: Callable in [t_data, t_shots, t_others, t_fire, t_bang, t_reset, t_baton, t_bots, t_wreck]: print(f.get_method().trim_prefix("t_")); clear(); f.call()
	print("%d checks, %d failed" % [checks, fails]); quit(fails)

## Where somebody can stand "far" meters from a car and see its side. Returns [feet, the point to aim at].
func beside(i: int, far: float) -> Array:
	var d := sv.map.vehicles; var middle := d.middle(i)
	for k in 16:
		var way := Vector3(sin(k * PI / 8), 0, cos(k * PI / 8))
		var feet := Vector3(middle.x, d.place(i).origin.y + 0.05, middle.z) + way * far
		var eye := feet + Vector3(0, 1.6, 0)
		var at := middle
		if not sv.world.ray_fixed(eye, at) or sv.map.vehicle_at(sv.world.ray_body, sv.world.ray_part) != i:
			continue
		# room to stand: nothing solid from the middle of the body to the eye
		if sv.world.ray_fixed(feet + Vector3(0, 0.4, 0), feet + Vector3(0, 1.7, 0)):
			continue
		return [feet, at]
	return []

func t_data() -> void:
	var d := sv.map.vehicles
	var many := 42 if "creekside" in sv.opts.map_path else 28
	ok("%d parked cars, trucks and buses" % many, d != null and d.count() == many, d.count() if d != null else 0)
	ok("each has hit boxes", range(d.count()).all(func(i: int) -> bool: return not d.solids[i].is_empty()))
	ok("all of them new and whole", sv.car_fires.cars.size() == d.count() and sv.car_fires.cars.all(func(c: CarFires.Car) -> bool: return c.state == Protocol.CarState.WHOLE))
	var seen := 0
	for i in d.count():
		if not beside(i, 4.0).is_empty() or not beside(i, 6.0).is_empty(): seen += 1
	ok("each can be shot at from somewhere", seen == d.count(), "%d of %d" % [seen, d.count()])

func first(kind: int) -> int:
	for i in sv.map.vehicles.count():
		if sv.map.vehicles.kinds[i] == kind and not beside(i, 4.0).is_empty(): return i
	return -1

func t_shots() -> void:
	var i := first(MapVehicles.Kind.SEDAN)
	if i < 0: i = first(MapVehicles.Kind.HATCH)
	var spot := beside(i, 4.0)
	var a := add(1, 0, 0, spot[0]); var c := sv.car_fires.cars[i]
	aim(a, spot[1]); step(60)
	var g := a.kit.primary; var full := c.health
	tap(a, F, 1); step(3)
	var one := full - c.health
	ok("a shot from the %s takes off %d of %d" % [g.display_name, int(one), int(full)], one > g.damage * 0.4 and one <= g.damage * g.pellets + 0.1, one)
	ok("still looks fine", c.state == Protocol.CarState.WHOLE)
	var mags := 0
	while c.state == Protocol.CarState.WHOLE and mags < 3000:
		br(a).btn = F; step(1); br(a).btn = 0; step(8); mags += 1
		a.state.ammo = a.kit.primary.magazine
	ok("below half of its health it smokes", c.state == Protocol.CarState.SMOKING and c.health < full * 0.5 and c.health > 0, [c.health, full])
	while c.state == Protocol.CarState.SMOKING and mags < 6000:
		br(a).btn = F; step(1); br(a).btn = 0; step(8); mags += 1
		a.state.ammo = a.kit.primary.magazine
	ok("at none it catches fire", c.state == Protocol.CarState.BURNING, c.state)
	step(1); var told := sv.said.filter(func(m: PackedByteArray) -> bool: return m[0] == Protocol.S.VEHICLES)
	ok("everybody is told about both", told.size() >= 2, told.size())
	var was := c.since; br(a).btn = F; step(30); br(a).btn = 0
	ok("shooting a burning one changes nothing", c.since == was and c.state == Protocol.CarState.BURNING)

func t_others() -> void:
	var i := first(MapVehicles.Kind.SEDAN)
	if i < 0: i = first(MapVehicles.Kind.HATCH)
	var d := sv.map.vehicles; var spot := beside(i, 4.0); var c := sv.car_fires.cars[i]
	var a := add(1, 0, 0, spot[0]); var full := c.health
	var middle := d.middle(i); var by_it: Vector3 = spot[1]
	var side := (spot[0] as Vector3) - Vector3(middle.x, (spot[0] as Vector3).y, middle.z)
	var near := Vector3(middle.x, d.place(i).origin.y + 0.1, middle.z) + side.normalized() * 2.2
	sv._boom(a, near, 6.0, 150.0, 8.0, sv.tick, 0, Protocol.Kill.GRENADE, [])
	ok("a grenade next to it takes a good part of it", full - c.health > full * 0.1 and full - c.health < full * 0.3, [full - c.health, full])
	for k in 3:
		sv._boom(a, near, 6.0, 150.0, 8.0, sv.tick, 0, Protocol.Kill.GRENADE, [])
	ok("four of them don't set it on fire", c.state != Protocol.CarState.BURNING, c.health)
	for k in 2:
		sv._boom(a, near, 6.0, 150.0, 8.0, sv.tick, 0, Protocol.Kill.GRENADE, [])
	ok("six of them do", c.state == Protocol.CarState.BURNING, c.health)
	for row: Array in [[0, "fists", 0.02], [3, "sledgehammer", 0.12]]:
		clear(); c = sv.car_fires.cars[i]
		var foot: Vector3 = spot[0]; var close := beside(i, 2.4)
		if not close.is_empty(): foot = close[0]
		var b := add(2, 0, 0, foot, 0, 0, row[0]); br(b).slot = 2; aim(b, spot[1]); step(60); br(b).btn = F; step(90); br(b).btn = 0; step(30)
		var took := full - c.health
		ok("%s: %d in 1.5 s" % [row[1], int(took)], took > 0.0, took)
	clear(); c = sv.car_fires.cars[i]
	var z := GameServer.Blaze.new(); z.owner = 1; z.team = 0; z.def = null
	a = add(1, 0, 0, spot[0])
	for cls in sv.defs:
		if cls.ability_throws != null and cls.ability_throws.kind == GrenadeDef.Kind.MOLOTOV: z.def = cls.ability_throws
	z.middle = near; z.spots = PackedVector3Array([near, near - side.normalized() * 1.0])
	if z.def != null:
		for k in 100: sv.car_fires.burn(z, 0.1)
		ok("burning floor under it takes it down", full - c.health > full * 0.3, [full - c.health, full])
	else:
		ok("Carl has a bottle that burns", false)

func t_fire() -> void:
	var i := first(MapVehicles.Kind.SEDAN)
	if i < 0: i = first(MapVehicles.Kind.HATCH)
	var spot := beside(i, 4.0); var a := add(1, 0, 0, spot[0]); var c := sv.car_fires.cars[i]
	sv.car_fires.hurt(i, 99999.0); step(1)
	var began := c.since
	step(CarFires.BURN_TICKS - 5); ok("after 40 s it still burns", c.state == Protocol.CarState.BURNING, c.state)
	step(10); ok("then it flares up", c.state == Protocol.CarState.FLARING and c.since - began == CarFires.BURN_TICKS, c.since - began)
	step(CarFires.FLARE_TICKS - 10); ok("for 5 s", c.state == Protocol.CarState.FLARING, c.state)
	sv.said.clear(); step(10)
	ok("and blows up", c.state == Protocol.CarState.WRECK and sv.car_fires.exploded == 1, c.state)
	var bang := sv.said.filter(func(m: PackedByteArray) -> bool: return m[0] == Protocol.S.BLAST and m[6] == Protocol.Bang.VEHICLE)
	ok("everybody is told about the bang", bang.size() == 1, bang.size())
	step(60); ok("and then it's done for", c.state == Protocol.CarState.WRECK)
	# Right against a burning one it hurts.
	clear(); c = sv.car_fires.cars[i]; var d := sv.map.vehicles
	var near: Array = []
	for far: float in [1.2, 1.4, 1.6, 1.8, 2.0, 2.2, 2.4, 2.6, 3.0, 3.4]:
		var s := beside(i, far)
		if not s.is_empty() and d.distance(i, (s[0] as Vector3) + Vector3.UP * 0.6) < CarFires.TOUCH: near = s; break
	ok("a place right against it", not near.is_empty())
	if not near.is_empty():
		var b := add(1, 1, 0, near[0]); var mate := add(2, 0, 0, near[0])
		sv.car_fires.hurt(i, 99999.0); var h := b.health; var h2 := mate.health; step(120)
		ok("somebody right against it gets hot", h - b.health >= 3 * CarFires.SCORCH, h - b.health)
		ok("whichever team they're on", h2 - mate.health == h - b.health, [h - b.health, h2 - mate.health])

func t_bang() -> void:
	var i := first(MapVehicles.Kind.SEDAN)
	if i < 0: i = first(MapVehicles.Kind.HATCH)
	var d := sv.map.vehicles; var spot := beside(i, 4.0); var near := beside(i, 2.4)
	if near.is_empty(): near = spot
	var c := sv.car_fires.cars[i]
	var owner := add(1, 0, 0, spot[0]); var enemy := add(2, 1, 0, near[0]); var mate := add(3, 0, 0, near[0])
	var far := add(4, 1, 0, (spot[0] as Vector3) + Vector3(30, 0, 30))
	sv.car_fires.hurt(i, 99999.0)
	owner.health = 1000; enemy.health = 1000; mate.health = 1000; far.health = 1000
	step(CarFires.BURN_TICKS + CarFires.FLARE_TICKS - 3)
	enemy.health = 1000; owner.health = 1000; mate.health = 1000
	owner.state.reset(spot[0], owner.kit, 0); enemy.state.reset(near[0], enemy.kit, 1); mate.state.reset(near[0], mate.kit, 0)
	enemy.protect_until = 0; owner.protect_until = 0; mate.protect_until = 0
	step(5)
	var took_e := 1000 - enemy.health; var took_o := 1000 - owner.health; var took_m := 1000 - mate.health
	ok("the bang hurts somebody next to it badly", took_e > 140, took_e)
	ok("both teams alike", took_m == took_e, [took_e, took_m])
	ok("further off it's less, but it still hurts", took_o > 0 and took_o < took_e, took_o)
	ok("somebody far away gets none", far.health == 1000)
	ok("the blast pushes", enemy.state.vel.length() > 1.0, enemy.state.vel)
	ok("half again as big and as strong as before", CarFires.RADIUS[0] == 9.75 and CarFires.POWER == 285.0)
	# Nobody gets anything for it, not even somebody who had just shot them.
	clear(); c = sv.car_fires.cars[i]
	owner = add(1, 0, 0, (spot[0] as Vector3) + Vector3(40, 0, 40)); enemy = add(2, 1, 0, near[0]); mate = add(3, 0, 0, near[0])
	sv.car_fires.hurt(i, 99999.0); enemy.health = 9999; mate.health = 9999; step(CarFires.BURN_TICKS + CarFires.FLARE_TICKS - 3)
	for p: GameServer.Player in [enemy, mate]:
		p.health = 20; p.state.reset(near[0], p.kit, p.team); p.protect_until = 0
	enemy.last_attacker = owner.id; enemy.last_attacker_tick = sv.tick; enemy.hurt_by[owner.id] = sv.tick
	var kills := owner.kills; var score: Array = sv.scores.duplicate(); var drops := sv.drops.size(); var cd: float = owner.state.ability_cd
	step(5)
	ok("both die, and each death is on the board", not enemy.alive and not mate.alive and enemy.deaths == 1 and mate.deaths == 1, [enemy.deaths, mate.deaths])
	ok("no kill, no team point, no assist", owner.kills == kills and sv.scores == score and owner.assists == 0, [owner.kills, sv.scores, owner.assists])
	ok("no heal drop either", sv.drops.size() == drops)
	ok("nobody's special gets charged by it", owner.state.ability_cd >= cd - 10, [cd, owner.state.ability_cd])
	# A second car right next to the first one gets its share.
	var pair: Array = []
	for x in d.count():
		for y in d.count():
			if x != y and d.distance(y, d.middle(x)) < CarFires.RADIUS[d.kinds[x]] * 0.6 and pair.is_empty(): pair = [x, y]
	if not pair.is_empty():
		clear(); owner = add(1, 0, 0, spot[0]); c = sv.car_fires.cars[pair[1]]; var full := c.health
		sv.car_fires.hurt(pair[0], 99999.0); step(CarFires.BURN_TICKS + CarFires.FLARE_TICKS + 3)
		ok("the one next to it takes damage from the bang", c.health < full, [full, c.health, c.state])
	else:
		print("     no two that close")

func t_reset() -> void:
	var i := first(MapVehicles.Kind.SEDAN)
	if i < 0: i = first(MapVehicles.Kind.HATCH)
	var spot := beside(i, 4.0); var a := add(1, 0, 0, spot[0]); var c := sv.car_fires.cars[i]
	sv.car_fires.hurt(i, 99999.0); step(2)
	sv.said.clear(); sv._new_match(); step(2)
	ok("a new match makes all of them new", sv.car_fires.cars.all(func(x: CarFires.Car) -> bool: return x.state == Protocol.CarState.WHOLE and x.health > 0))
	var told := sv.said.filter(func(m: PackedByteArray) -> bool: return m[0] == Protocol.S.VEHICLES)
	ok("and everybody is told", told.size() >= 1 and told[0][1] == 1 and told[0][2] == 0, told.size())

func t_baton() -> void:
	var i := first(MapVehicles.Kind.SEDAN)
	if i < 0: i = first(MapVehicles.Kind.HATCH)
	var spot := beside(i, 4.0); var a := add(1, 0, 0, spot[0]); var c := sv.car_fires.cars[i]
	var other := (i + 1) % sv.map.vehicles.count()
	sv.car_fires.hurt(i, 99999.0); step(600)
	var o := sv.car_fires.cars[other]; o.health = sv.car_fires.full(other) - 301.4
	var raw := sv.car_fires.save()
	var age := sv.tick - c.since
	ok("what goes to the next host: a few bytes", raw.size() == 2 * 6, raw.size())
	# Through the whole note to the next host and back, also with every vehicle hurt or burning.
	var note := Baton.from_bytes(sv._make_baton().to_bytes())
	ok("it comes through the note to the next host unchanged", note != null and note.cars == raw, [note != null, raw.size()])
	var before := raw
	for k in sv.car_fires.cars.size(): sv.car_fires.hurt(k, 99999.0 if k % 2 == 0 else 100.0)
	var full_note := sv._make_baton().to_bytes()
	note = Baton.from_bytes(full_note)
	ok("all %d hurt at once: the note still fits, %d of at most %d bytes" % [sv.car_fires.cars.size(), full_note.size(), Baton.LONGEST], note != null and note.cars.size() == sv.car_fires.cars.size() * 6 and full_note.size() <= Baton.LONGEST, [note != null, full_note.size()])
	sv.car_fires.reset(); sv.car_fires.take_over(before)
	ok("the burning one still burns, as long as it did", c.state == Protocol.CarState.BURNING and sv.tick - c.since == age, [sv.tick - c.since, age])
	ok("the hurt one is still as hurt", absf((sv.car_fires.full(other) - o.health) - 302.0) < 1.1 and o.state == Protocol.CarState.WHOLE, sv.car_fires.full(other) - o.health)
	step(CarFires.BURN_TICKS - age + 3)
	ok("and goes on from there", c.state == Protocol.CarState.FLARING, c.state)

func t_bots() -> void:
	var i := first(MapVehicles.Kind.SEDAN)
	if i < 0: i = first(MapVehicles.Kind.HATCH)
	var d := sv.map.vehicles; var spot := beside(i, 2.4)
	if spot.is_empty(): spot = beside(i, 4.0)
	var away := 0; var tries := 12
	for k in tries:
		clear()
		var owner := add(1, 0, 0, (spot[0] as Vector3) + Vector3(40, 0, 40))
		var bot := add(2, 1, k % 5, spot[0]); bot.brain = BotBrain.new(sv, bot, 2)
		sv.car_fires.hurt(i, 99999.0); step(CarFires.BURN_TICKS - 2)
		bot.health = bot.kit.health; bot.state.reset(spot[0], bot.kit, 1); bot.protect_until = 0
		step(CarFires.FLARE_TICKS)
		var far := Vector2(bot.state.pos.x - d.middle(i).x, bot.state.pos.z - d.middle(i).z).length()
		if bot.alive and far > 5.5: away += 1
	ok("bots get away before it blows up", away >= tries - 2, "%d of %d" % [away, tries])

## What's left is a low pile, and the hit boxes say the same.
func t_wreck() -> void:
	var d := sv.map.vehicles
	var low := 0; var over := 0; var back := 0; var tries := 0
	for i in d.count():
		clear()
		var xf := d.place(i); var room := d.room(i)
		# A line across its width, just above where the pile ends, and one through the pile.
		var side := func(y: float, way: float) -> Vector3: return xf * Vector3((room.size.x * 0.5 + 0.25) * way, y, room.get_center().z)
		var hits := func(y: float) -> bool: return sv.world.ray_world(side.call(y, 1.0), side.call(y, -1.0)) and sv.map.vehicle_at(sv.world.ray_body, sv.world.ray_part) == i
		var high := MapVehicles.WRECK_HIGH[d.kinds[i]]
		var was_high: bool = hits.call(high + 0.35)
		sv.car_fires.hurt(i, 99999.0); step(CarFires.BURN_TICKS + CarFires.FLARE_TICKS + 2)
		await_physics()
		tries += 1
		if hits.call(high - 0.2): low += 1
		if was_high and not hits.call(high + 0.35): over += 1
		sv._new_match(); step(2)
		if hits.call(high + 0.35) == was_high: back += 1
	ok("the pile stops bullets", low == tries, "%d of %d" % [low, tries])
	ok("above it they now go over", over >= tries - 1, "%d of %d" % [over, tries])
	ok("a new match puts the whole box back", back == tries, "%d of %d" % [back, tries])
	# Somebody can get up onto a car's pile and walk across it.
	clear()
	var i := first(MapVehicles.Kind.SEDAN)
	if i < 0: i = first(MapVehicles.Kind.HATCH)
	var spot := beside(i, 3.0)
	if spot.is_empty(): spot = beside(i, 4.0)
	sv.car_fires.hurt(i, 99999.0); step(CarFires.BURN_TICKS + CarFires.FLARE_TICKS + 2)
	var p := add(1, 0, 0, spot[0]); var middle := d.middle(i)
	aim(p, Vector3(middle.x, p.state.eye().y, middle.z)); br(p).pitch = 0.0
	br(p).fwd = 127
	var highest := 0.0
	for k in 90:
		br(p).btn = PlayerCmd.JUMP if k % 40 == 10 else 0
		step(1)
		if d.distance(i, p.state.pos + Vector3.UP * 0.1) < 0.05: highest = maxf(highest, p.state.pos.y - d.place(i).origin.y)
	br(p).fwd = 0; br(p).btn = 0
	ok("somebody can get up on it", highest > 0.4 and highest < 1.2, highest)


func await_physics() -> void:
	PhysicsServer3D.space_get_direct_state(sv.world._space)
