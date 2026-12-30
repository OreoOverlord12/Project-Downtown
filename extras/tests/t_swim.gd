extends Node
## Wading and swimming on Creekside: how fast, how deep, what the hands can do meanwhile, that everybody gets out
## again everywhere, and that the same keys always lead to the same place.
##   godot --headless --path . --script res://extras/tests/boot.gd -- --node=res://extras/tests/t_swim.gd
var w: SimWorld
var defs: Array[ClassDef]
var ev := SimEvents.new()
var map: GameMap
var bad := 0
var space: PhysicsDirectSpaceState3D

func check(ok: bool, what: String) -> void:
	print("  ", "ok   " if ok else "BAD  ", what)
	if not ok:
		bad += 1

func _ready() -> void:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	map = load("res://maps/creekside.tscn").instantiate()
	vp.add_child(map)
	await get_tree().physics_frame
	await get_tree().physics_frame
	w = SimWorld.new()
	w.setup(vp.find_world_3d())
	space = vp.find_world_3d().direct_space_state
	map.add_doors(w)
	map.add_windows(w)
	map.add_props(w)
	defs = ClassDef.load_all()
	print("water at ", w.water)
	across()
	hands()
	car()
	await ways()
	if not "--quick" in OS.get_cmdline_user_args():
		everywhere()
	same()
	w.cleanup()
	print("swimming: ", bad, " problems")
	get_tree().quit(1 if bad > 0 else 0)


## Is there room for somebody to stand (or float) there? A little smaller than people are, so touching something is fine.
func fits(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = GameConst.HULL_RADIUS - 0.04
	body.height = GameConst.HULL_HEIGHT - 0.08
	q.shape = body
	q.transform.origin = at + Vector3(0, GameConst.HULL_HEIGHT * 0.5, 0)
	q.collision_mask = GameConst.LAYER_SOLID | GameConst.LAYER_CLIP
	return space.intersect_shape(q, 1).is_empty()

func at_top(x: float, z: float) -> Vector3:
	return w.ray_pos if w.ray_floor(Vector3(x, 2.5, z), Vector3(x, -6, z)) else Vector3(x, 0.2, z)

func mk(pos: Vector3, cls := 0) -> PlayerState:
	var s := PlayerState.new()
	s.reset(pos + Vector3(0, 0.02, 0), defs[cls], 0)
	s.buttons = 0
	return s

func cmd(seq: int, x: float, y: float, yaw: float, buttons := 0, pitch := 0.0, slot := 0) -> PlayerCmd:
	var c := PlayerCmd.new()
	c.seq = seq
	c.move_x = roundi(x * 127)
	c.move_y = roundi(y * 127)
	c.set_look(yaw, pitch)
	c.buttons = buttons
	return c

## Straight across, from the left lawn to the right one.
func walk(z: float, from: float, to: float, buttons := 0, cls := 0) -> Dictionary:
	var s := mk(at_top(from, z), cls)
	var way := signf(to - from)
	var out := {ticks = 0, swim = 0, wade = 0, deepest = 0.0, slowest = 99.0, jumps = 0, flips = 0, end = Vector3.ZERO, worst_step = 0.0}
	var was := false
	var y := s.pos.y
	for i in 1500:
		Sim.step(s, cmd(i, 0, 1, -PI / 2 * way, buttons), defs[cls], w, i, ev)
		var deep := w.water - s.pos.y
		var swims := Movement.swims(s, w)
		out.ticks += 1
		out.swim += 1 if swims else 0
		out.wade += 1 if deep > 0.05 and not swims else 0
		out.deepest = maxf(out.deepest, deep)
		if i > 40:
			out.slowest = minf(out.slowest, Vector2(s.vel.x, s.vel.z).length())
		out.flips += 1 if swims != was else 0
		out.worst_step = maxf(out.worst_step, absf(s.pos.y - y))
		was = swims
		y = s.pos.y
		if (s.pos.x - to) * way > 0.0:
			break
	out.end = s.pos
	return out

func across() -> void:
	print("across, where it's deep:")
	for z: float in [-68.0, -56.0, 71.0]: # where nothing lies in the water
		var mid := middle(z)
		for way: float in [1.0, -1.0]:
			var r := walk(z, mid - 9.0 * way, mid + 9.0 * way)
			print("   z %.0f: %.2f s, %.2f s of it swimming, %.2f wading, feet at most %.2f under water, slowest %.2f m/s, changes %d, biggest step in height %.2f, ends %s" % [z, r.ticks / 60.0, r.swim / 60.0, r.wade / 60.0, r.deepest, r.slowest, r.flips, r.worst_step, r.end])
			check(absf(r.end.x - (mid + 9.0 * way)) < 0.5, "gets to the other side")
			check(r.swim > 90 and r.flips <= 4, "swims once, without flickering")
			check(r.deepest < GameConst.FLOAT + 0.12, "floats")
	print("at the shallow spots:")
	for z: float in [-47.5, -23.0, 25.0, 47.5]:
		var mid := middle(z)
		var best := {}
		for off: float in [-1.5, -0.75, 0.0, 0.75, 1.5]:
			var r := walk(z + off, mid - 9.0, mid + 9.0)
			if best.is_empty() or r.ticks < best.ticks:
				best = r
		print("   z %.0f: %.2f s, %.2f s of it swimming, %.2f wading, feet at most %.2f under water" % [z, best.ticks / 60.0, best.swim / 60.0, best.wade / 60.0, best.deepest])
		check(best.swim == 0 and absf(best.end.x - (mid + 9.0)) < 0.5, "can be waded through")

func middle(z: float) -> float:
	# the lowest ground at that z
	var best := 0.0
	var low := 9.0
	for x in range(-50, 50):
		if w.ray_floor(Vector3(x, 0.6, z), Vector3(x, -6, z)) and w.ray_pos.y < low - 0.02:
			low = w.ray_pos.y
			best = x
	var a := best
	while w.ray_floor(Vector3(a, 0.6, z), Vector3(a, -6, z)) and w.ray_pos.y < low + 0.05:
		a += 0.1
	return (best + a) * 0.5

func hands() -> void:
	print("hands while swimming:")
	var z := -56.0
	var mid := middle(z)
	var s := mk(Vector3(mid, -2.0, z))
	var fired := 0
	var thrown := 0
	for i in 200:
		var b := (PlayerCmd.FIRE if i % 20 < 10 else 0) | (PlayerCmd.AIM if i % 50 < 25 else 0) | (PlayerCmd.GRENADE if i % 40 == 5 else 0) | (PlayerCmd.RELOAD if i == 60 else 0)
		Sim.step(s, cmd(i, 0, 0, 0, b), defs[0], w, i, ev)
		if i > 30:
			fired += 1 if ev.fired else 0
			thrown += 1 if ev.thrown or ev.throw_started else 0
	print("   feet %.2f under water, eyes %.2f above it, head ends at %.2f" % [w.water - s.pos.y, s.eye().y - w.water, s.pos.y + GameConst.HULL_HEIGHT])
	check(fired == 0 and thrown == 0, "no shots, no grenades")
	check(absf(w.water - s.pos.y - GameConst.FLOAT) < 0.05, "floats still")
	check(s.aim_t == 0 and not s.sprinting, "no aiming")
	s = mk(at_top(middle(-47.5) + 1.0, -47.5))
	for i in 60:
		Sim.step(s, cmd(i, 0, 0, 0), defs[0], w, i, ev)
	fired = 0
	for i in 60:
		Sim.step(s, cmd(100 + i, 0, 0, 0, PlayerCmd.FIRE), defs[0], w, 100 + i, ev)
		fired += 1 if ev.fired else 0
	check(fired > 3 and w.water - s.pos.y > 0.4, "shooting while wading works, %.2f m deep" % (w.water - s.pos.y))

func car() -> void:
	var cls := -1
	for i in defs.size():
		if defs[i].ability_type == ClassDef.Ability.RC_CAR:
			cls = i
	var z := -56.0
	var mid := middle(z)
	var s := mk(at_top(mid - 9.0, z), cls)
	s.ability_cd = 0
	for i in 20:
		Sim.step(s, cmd(i, 0, 0, -PI / 2), defs[cls], w, i, ev)
	Sim.step(s, cmd(21, 0, 0, -PI / 2, PlayerCmd.ABILITY), defs[cls], w, 21, ev)
	check(ev.car_started, "the toy car starts")
	var drowned := -1
	for i in 200:
		Sim.step(s, cmd(22 + i, 0, 1, -PI / 2), defs[cls], w, 22 + i, ev)
		if ev.car_drowned:
			drowned = i
			break
	check(drowned > 0 and not s.car_on, "and drowns after %.2f s at %s" % [drowned / 60.0, ev.car_at])

## Drop somebody in every place of the creek, let them blunder about, and then head for the nearest bank: do they always get out?
func everywhere() -> void:
	var stuck := 0
	var tries := 0
	var no_room := 0
	var worst := 0
	for zi in range(-73, 74, 3):
		var mid := middle(zi)
		for off: float in [-4.5, -3.0, -1.5, 0.0, 1.5, 3.0, 4.5]:
			for k in 4:
				if not w.ray_floor(Vector3(mid + off, -0.3, zi), Vector3(mid + off, -6, zi)):
					continue
				var at := Vector3(mid + off, maxf(w.ray_pos.y, w.water - GameConst.FLOAT) + 0.05, zi)
				if not fits(at):
					no_room += 1 # below the edge of a bridge
					continue
				var s := mk(at)
				tries += 1
				var yaw := k * PI / 2.0 + 0.3
				for i in 150:
					Sim.step(s, cmd(i, 0, 1, yaw, PlayerCmd.JUMP if i % 30 == 0 else 0), defs[0], w, i, ev)
				# Any straight way out will do.
				var best := 9999
				for way in 16:
					var q := PlayerState.new()
					q.copy_from(s)
					var i := 0
					while i < mini(best, 700) and not (q.pos.y > -0.45 and q.on_ground):
						Sim.step(q, cmd(i, 0, 1, way * TAU / 16.0, 0), defs[0], w, i, ev)
						i += 1
					if q.pos.y > -0.45 and q.on_ground:
						best = mini(best, i)
				if best < 9999:
					worst = maxi(worst, best)
				elif not in_two_moves(s):
					stuck += 1
					if stuck < 12:
						print("   stuck at ", s.pos, " from ", Vector3(mid + off, 0, zi))
	print("   %d tries, no room in %d, slowest way to the bank %.1f s" % [tries, no_room, worst / 60.0])
	check(stuck == 0, "nobody gets stuck (%d)" % stuck)

## How bots get to the other side.
func ways() -> void:
	print("bots:")
	var nav := BotNav.new()
	nav.build(map, w)
	for i in 10:
		await get_tree().physics_frame
	var swam := 0
	var waded := 0
	var dry := 0
	var worst := 0.0
	for zi in range(-72, 73, 4):
		var mid := middle(zi)
		var a := Vector3.ZERO
		var b := Vector3.ZERO
		for out: float in [13.0, 11.0, 9.5, 8.0]: # the nearest dry place, the creek is wider where it runs at an angle
			var left := nav.closest(0, Vector3(mid - out, 0.2, zi))
			var right := nav.closest(0, Vector3(mid + out, 0.2, zi))
			a = left if nav.wet_at(left) == 0 or a == Vector3.ZERO else a
			b = right if nav.wet_at(right) == 0 or b == Vector3.ZERO else b
		var way := nav.path(0, a, b)
		var car := nav.path(0, a, b, true)
		var most := 0
		for k in range(1, way.size()):
			for q in 20:
				var p := way[k - 1].lerp(way[k], q / 20.0)
				most = maxi(most, nav.wet_at(p))
		var car_wet := 0
		for k in range(1, car.size()):
			for q in 20:
				car_wet = maxi(car_wet, nav.wet_at(car[k - 1].lerp(car[k], q / 20.0)))
		swam += 1 if most == 2 else 0
		waded += 1 if most == 1 else 0
		dry += 1 if most == 0 else 0
		var far := BotNav._length(way)
		worst = maxf(worst, far)
		if way.is_empty() or way[-1].distance_to(b) > 1.0 or car_wet > 0 or car[-1].distance_to(b) > 1.0:
			check(false, "z %d: way %.1f m ends %.1f m off, the car's way is wet: %d and ends %.1f m off, from %s to %s" % [zi, far, way[-1].distance_to(b) if not way.is_empty() else -1.0, car_wet, car[-1].distance_to(b) if not car.is_empty() else -1.0, a, b])
	# Out of the water, from everywhere in it: red to the left side, blue to the right one.
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var homes := [map.get_spawns(0)[0].origin, map.get_spawns(1)[0].origin]
	var from_water := 0
	var lost := 0
	var off := 0.0
	while from_water < 1500:
		var k := rng.randi() % map.wet_deep.size()
		var p := map.wet[k * 4].lerp(map.wet[k * 4 + 1], rng.randf()).lerp(map.wet[k * 4 + 3].lerp(map.wet[k * 4 + 2], rng.randf()), rng.randf())
		if absf(p.x) > 118.0 or absf(p.y) > 73.0 or not w.ray_floor(Vector3(p.x, -0.3, p.y), Vector3(p.x, -6.0, p.y)):
			continue
		var at := Vector3(p.x, maxf(w.ray_pos.y, w.water - GameConst.FLOAT) + 0.05, p.y)
		if not fits(at):
			continue
		from_water += 1
		for team in 2:
			var home: Vector3 = homes[team]
			var way := nav.path(team, at, home)
			if way.is_empty() or way[-1].distance_to(home) > 1.5:
				lost += 1
				if lost < 8:
					print("   no way out from ", at, " to ", home, ", it ends at ", way[-1] if not way.is_empty() else at)
			elif not way.is_empty():
				off = maxf(off, Vector2(way[0].x - at.x, way[0].z - at.z).length())
	check(lost == 0, "from %d places in the water there's a way to both sides, it begins at most %.2f m away" % [from_water, off])
	check(swam > 0 and waded > 0 and dry > 0, "across the creek: %d times swimming, %d wading, %d over a bridge, longest %.0f m" % [swam, waded, dry, worst])
	nav.cleanup()


## Below the middle of a bridge there is no straight way out: along the creek first.
func in_two_moves(s: PlayerState) -> bool:
	for way in 16:
		var a := PlayerState.new()
		a.copy_from(s)
		for i in 240:
			Sim.step(a, cmd(i, 0, 1, way * TAU / 16.0), defs[0], w, i, ev)
		for then in 16:
			var b := PlayerState.new()
			b.copy_from(a)
			for i in 400:
				Sim.step(b, cmd(i, 0, 1, then * TAU / 16.0), defs[0], w, i, ev)
				if b.pos.y > -0.45 and b.on_ground:
					return true
	return false

func same() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var worst := 0.0
	for round_ in 40:
		var z := rng.randf_range(-70, 70)
		var start := mk(Vector3(middle(z) + rng.randf_range(-7, 7), 0.3, z), rng.randi() % defs.size())
		var a := PlayerState.new()
		var b := PlayerState.new()
		a.copy_from(start)
		b.copy_from(start)
		var keys: Array[PlayerCmd] = []
		var held := 0
		var x := 0.0
		var y := 1.0
		var yaw := 0.0
		for i in 400:
			if rng.randf() < 0.06:
				held = [0, PlayerCmd.SPRINT, PlayerCmd.CROUCH, PlayerCmd.JUMP, PlayerCmd.FIRE, PlayerCmd.AIM, PlayerCmd.GRENADE, PlayerCmd.ABILITY][rng.randi() % 8]
				x = rng.randf_range(-1, 1)
				y = rng.randf_range(-0.4, 1)
				yaw = rng.randf_range(-PI, PI)
			keys.append(cmd(i, x, y, yaw, held))
		var cls := defs.find(defs[rng.randi() % defs.size()])
		for i in 400:
			Sim.step(a, keys[i], defs[cls], w, i, ev)
		for i in 400:
			Sim.step(b, keys[i], defs[cls], w, i, ev)
			if i % 50 == 20: # through the network and back
				var buf := StreamPeerBuffer.new()
				b.write(buf)
				buf.seek(0)
				var c := PlayerState.new()
				c.reset(b.pos, defs[cls], b.team)
				c.read(buf)
				b = c
		worst = maxf(worst, a.pos.distance_to(b.pos))
	check(worst < 0.001, "the same keys lead to the same place (%.6f m)" % worst)
