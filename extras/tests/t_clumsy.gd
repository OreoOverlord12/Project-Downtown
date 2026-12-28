extends Node
## People who run, jump and crouch at random, everywhere on a map: does anybody get stuck, fall through the ground or leave
## the map? Stuck means: no way to go in any direction, not even with a jump.
##   godot --headless --path . --script res://extras/tests/boot.gd -- --node=res://extras/tests/t_clumsy.gd --map=creekside --people=3000 --secs=12 --seed=1
var w: SimWorld
var defs: Array[ClassDef]
var ev := SimEvents.new()
var args := {}


func num(k: String, d: int) -> int:
	return int(args.get(k, str(d)))


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	var entry := MapList.of(args.get("map", "creekside"))
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var map := (load(entry.path) as PackedScene).instantiate() as GameMap
	vp.add_child(map)
	await get_tree().physics_frame
	await get_tree().physics_frame
	w = SimWorld.new()
	w.setup(vp.find_world_3d())
	map.add_doors(w)
	map.add_windows(w)
	map.add_props(w)
	for d in w.doors: # they open by themselves for people
		d.open = true
		d.opened_at = -999
	w.doors_changed()
	defs = ClassDef.load_all()
	var nav := BotNav.new()
	nav.build(map, w)
	for i in 5:
		await get_tree().physics_frame
	var rng := RandomNumberGenerator.new()
	rng.seed = num("seed", 1)
	var half := Vector2(120, 75) if entry.id == "creekside" else Vector2(62, 36)
	var left := {}
	var fell := {}
	var stuck: Array[Vector3] = []
	var high := {}
	var people := num("people", 3000)
	for n in people:
		var team := n & 1
		var s := PlayerState.new()
		var cls := rng.randi() % defs.size()
		s.reset(nav.random_point(team) + Vector3(0, 0.05, 0), defs[cls], team)
		s.buttons = 0
		var from := s.pos
		var c := PlayerCmd.new()
		var yaw := rng.randf() * TAU
		for i in num("secs", 12) * 60:
			if rng.randf() < 0.025:
				yaw += rng.randf_range(-2.0, 2.0)
				c.move_x = [0, 0, 0, 127, -127][rng.randi() % 5]
				c.move_y = [127, 127, 127, 127, -127, 0][rng.randi() % 6]
				c.buttons = [PlayerCmd.SPRINT, PlayerCmd.SPRINT, PlayerCmd.SPRINT, 0, PlayerCmd.CROUCH, PlayerCmd.SPRINT | PlayerCmd.CROUCH][rng.randi() % 6]
			c.seq = i
			c.set_look(yaw, 0.0)
			var b := c.buttons
			if i % 22 == 0 and rng.randf() < 0.7:
				c.buttons |= PlayerCmd.JUMP
			Sim.step(s, c, defs[cls], w, i, ev)
			c.buttons = b
			if s.car_on or s.charging:
				s.car_on = false
				s.charging = false
			if absf(s.pos.x) > half.x + 0.6 or absf(s.pos.z) > half.y + 0.6:
				left[Vector3i(s.pos)] = from
				break
			if s.pos.y < -5.0:
				fell[Vector3i(s.pos)] = from
				break
			if s.pos.y > 6.6 and s.on_ground:
				high[Vector3i(s.pos)] = from
		if s.pos.y > -5.0 and is_stuck(s, cls):
			stuck.append(s.pos)
	print("%d people for %d s each: %d left the map, %d fell through, %d stuck, %d places above the upper floors reached" % [people, num("secs", 12), left.size(), fell.size(), stuck.size(), high.size()])
	for k: Vector3i in left.keys().slice(0, 12):
		print("   left at ", k, " started at ", left[k])
	for k: Vector3i in fell.keys().slice(0, 12):
		print("   fell at ", k, " started at ", fell[k])
	for p in stuck.slice(0, 40):
		print("   stuck at ", p.snapped(Vector3.ONE * 0.01))
	for k: Vector3i in high.keys().slice(0, 30):
		print("   high up at ", k)
	nav.cleanup()
	w.cleanup()
	get_tree().quit(1 if left.size() + fell.size() + stuck.size() > 0 else 0)


func is_stuck(s: PlayerState, cls: int) -> bool:
	var far := 0.0
	for way in 16:
		for how in 3: # walking, jumping, crouching
			var q := PlayerState.new()
			q.copy_from(s)
			var c := PlayerCmd.new()
			c.move_y = 127
			c.set_look(way * TAU / 16.0, 0.0)
			for i in 90:
				c.seq = i
				c.buttons = [0, PlayerCmd.JUMP if i % 20 == 0 else 0, PlayerCmd.CROUCH][how]
				Sim.step(q, c, defs[cls], w, i, ev)
			far = maxf(far, Vector2(q.pos.x - s.pos.x, q.pos.z - s.pos.z).length())
			if far > 1.0:
				return false
	return true
