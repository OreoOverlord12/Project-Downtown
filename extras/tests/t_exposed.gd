extends Node
## How well can people be seen while they cross the creek? Looks at every footbridge and every shallow spot from thousands of
## places where somebody could wait, on the ground and upstairs, and says how much of the way across they see.
##   godot --headless --path . --script res://extras/tests/boot.gd -- --node=res://extras/tests/t_exposed.gd [--map=creekside] [--places=2500] [--far=75]
const STEPS := 14
var w: SimWorld


func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.get_slice("=", 1)
	return d


func ground(p: Vector2, from := 2.2) -> Vector3:
	return w.ray_pos if w.ray_floor(Vector3(p.x, from, p.y), Vector3(p.x, -6, p.y)) else Vector3(p.x, 0.2, p.y)


func _ready() -> void:
	var entry := MapList.of(arg("map", "creekside"))
	var J: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://extras/map/creekside.json"))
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
	var nav := BotNav.new()
	nav.build(map, w)
	for i in 6:
		await get_tree().physics_frame
	var ways: Array[Array] = [] # [name, points on the way]
	for k in J.footbridges.size():
		var a := Vector2(J.footbridges[k][0][0], J.footbridges[k][0][1])
		var b := Vector2(J.footbridges[k][1][0], J.footbridges[k][1][1])
		ways.append(["footbridge at %s" % ((a + b) * 0.5), a, b])
	for z: float in J.fords:
		var low := 9.0
		var mid := 0.0
		for x in range(-50, 50):
			if w.ray_floor(Vector3(x, 0.05, z), Vector3(x, -6, z)) and w.ray_pos.y < low - 0.02:
				low = w.ray_pos.y
				mid = x + 1.0
		ways.append(["shallow spot at z %.1f" % z, Vector2(mid - 6.3, z), Vector2(mid + 6.3, z)])
	var many := int(arg("places", "2500"))
	var far := float(arg("far", "75"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	seed(4)
	var sum := [0.0, 0, 0, 0.0]
	for way: Array in ways:
		var a: Vector2 = way[1]
		var b: Vector2 = way[2]
		var heads := PackedVector3Array()
		var chests := PackedVector3Array()
		for i in STEPS:
			var p := ground(a.lerp(b, (i + 0.5) / STEPS), 0.9)
			var y := maxf(p.y, w.water - GameConst.FLOAT) if w.water > -100.0 else p.y
			heads.append(Vector3(p.x, y + 1.58, p.z))
			chests.append(Vector3(p.x, y + 1.05, p.z))
		var seen_all := 0
		var most := 0
		var share := 0.0
		var streak := 0.0
		var n := 0
		nav._rng.seed = 11
		while n < many:
			var at := nav.random_point(n & 1)
			var mid := (a + b) * 0.5
			var off := Vector2(at.x, at.z).distance_to(mid)
			if off > far or off < 7.5:
				continue
			n += 1
			var eye := at + Vector3(0, 1.62, 0)
			var got := 0
			var run := 0
			var best := 0
			for i in STEPS:
				var clear := w.ray_sight(eye, heads[i], 0) or w.ray_sight(eye, chests[i], 0)
				# ray_sight says whether something is in the way
				clear = not w.ray_sight(eye, heads[i], 0) or not w.ray_sight(eye, chests[i], 0)
				got += int(clear)
				run = run + 1 if clear else 0
				best = maxi(best, run)
			seen_all += int(got >= STEPS - 1)
			most += int(got >= roundi(STEPS * 0.7))
			share += float(got) / STEPS
			streak += float(best) / STEPS
		print("%-34s see all of it: %4.1f%%   most of it: %4.1f%%   on average %4.1f%% of the way, longest piece %4.1f%%" % [way[0], 100.0 * seen_all / n, 100.0 * most / n, 100.0 * share / n, 100.0 * streak / n])
		sum[0] += share / n
		sum[1] += seen_all
		sum[2] += most
	print("all together: see all of it %.1f%%, most of it %.1f%%, on average %.1f%%" % [100.0 * sum[1] / many / ways.size(), 100.0 * sum[2] / many / ways.size(), 100.0 * sum[0] / ways.size()])
	nav.cleanup()
	w.cleanup()
	get_tree().quit()
