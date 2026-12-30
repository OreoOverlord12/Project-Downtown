extends SceneTree
# Finds the spots for health packs, one in every room of every house, and writes them into maps/<map>/plan.tres.
#   godot --headless --path . --script res://extras/tests/find_rooms.gd -- --map=creekside --rooms=/tmp/rooms.json
# rooms.json comes from "python3 creekside.py rooms": [[house, floor height, [[x, z], ...]], ...]. Without it (the city) a house is the
# box around everything that ends in "_in", and a spot is anywhere in there with a few meters to the next one.
var world: SimWorld; var nav: BotNav; var map: GameMap
func arg(k: String, d := "") -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + k + "="): return a.trim_prefix("--" + k + "=")
	return d
func _initialize() -> void: go.call_deferred()
## The floor there, if there's room around it, a ceiling above, and a way to it from where a team starts.
func spot(x: float, z: float, floor_y: float) -> Vector3:
	var from := Vector3(x, floor_y + 0.8, z)
	if not world.ray_fixed(from, from - Vector3(0, 1.2, 0)): return Vector3.INF
	var at := world.ray_pos
	if absf(at.y - floor_y) > 0.13: return Vector3.INF
	if not world.ray_fixed(at + Vector3(0, 0.3, 0), at + Vector3(0, 3.6, 0)): return Vector3.INF
	for h: float in [0.25, 0.9]:
		for i in 12:
			var way := Vector3(sin(i * TAU / 12), 0, cos(i * TAU / 12)) * 0.42
			if world.ray_fixed(at + Vector3(0, h, 0), at + Vector3(0, h, 0) + way): return Vector3.INF
	for team in 2: # their own houses only open for one of them
		if nav.closest(team, at).distance_to(at) > 0.45: continue
		var start: Vector3 = map.get_spawns(team)[0].origin; var p := nav.path(team, start, at)
		if not p.is_empty() and p[-1].distance_to(at) < 0.6: return at + Vector3(0, 0.02, 0)
	return Vector3.INF
func go() -> void:
	var path := MapList.of(arg("map", "creekside")).path; map = (load(path) as PackedScene).instantiate(); get_root().add_child(map)
	world = SimWorld.new(); world.setup(get_root().find_world_3d()); map.add_doors(world); map.add_windows(world); map.add_props(world)
	nav = BotNav.new(); nav.build(map, world)
	for i in 900:
		await physics_frame
		if nav.is_ready(): break
	var spots := PackedVector3Array(); var homes := PackedInt32Array(); var none := 0
	if arg("rooms") != "":
		for q: Array in JSON.parse_string(FileAccess.get_file_as_string(arg("rooms"))):
			var poly := PackedVector2Array(); var middle := Vector2.ZERO
			for c: Array in q[2]: poly.append(Vector2(c[0], c[1])); middle += Vector2(c[0], c[1]) / q[2].size()
			var tries: Array[Vector2] = []
			for i in range(-16, 17): for j in range(-16, 17): tries.append(middle + Vector2(i, j) * 0.35)
			tries = tries.filter(func(p: Vector2) -> bool: return Geometry2D.is_point_in_polygon(p, poly)); tries.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(middle) < b.distance_squared_to(middle))
			var got := Vector3.INF
			for p in tries:
				got = spot(p.x, p.y, q[1])
				if got != Vector3.INF: break
			if got == Vector3.INF: none += 1; continue
			spots.append(got); homes.append(int(q[0]))
	else:
		var look := map.find_children("*_in", "MeshInstance3D", true, false); if look.is_empty(): map.load_look(); look = map.find_children("*_in", "MeshInstance3D", true, false)
		var n := 0; var floors := MapPlan.of(path).floor_heights
		for m: MeshInstance3D in look:
			var box := m.global_transform * m.get_aabb(); var all: Array[Vector3] = []; var mine: Array[Vector3] = []
			for f in floors: for up: float in [0.1, 0.35, 0.6]: for i in int(box.size.x / 0.7): for j in int(box.size.z / 0.7):
				var p := spot(box.position.x + i * 0.7, box.position.z + j * 0.7, f + up); if p != Vector3.INF: all.append(p)
			seed(n + 1); all.shuffle()
			for p in all: if mine.size() < 8 and mine.all(func(o: Vector3) -> bool: return o.distance_to(p) > 4.0): mine.append(p)
			print("   ", m.name, " ", all.size(), " -> ", mine.map(func(p: Vector3) -> Vector3: return p.snapped(Vector3.ONE * 0.1)))
			for p in mine: spots.append(p); homes.append(n)
			n += 1
	# what's outside stays: more than 3 m from every spot, and nothing above it
	var last := 1000
	for t in map.get_health_packs():
		if not world.ray_fixed(t.origin + Vector3(0, 0.3, 0), t.origin + Vector3(0, 7.0, 0)): spots.append(t.origin); homes.append(last); last += 1
	var plan := MapPlan.of(path); plan.health_spots = spots; plan.health_homes = homes; ResourceSaver.save(plan, plan.resource_path)
	var each := {}; for h in homes: each[h] = each.get(h, 0) + 1
	print("%s: %d packs (%d outside), %d spots, %d rooms without room. Spots per house: %s" % [path, each.size(), last - 1000, spots.size(), none, each.values()]); quit()
