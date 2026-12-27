class_name BotNav
extends RefCounted
## Lets bots find their way around. The walkable areas are worked out from the map when
## the server starts, so edited or brand new maps work without any extra setup. Each team
## has its own, because neither team can enter the other one's house.

var _maps: Array[RID] = []
var _regions: Array[RID] = []
var _meshes: Array[NavigationMesh] = []
# For picking random places: all walkable triangles, and their areas added up.
var _corners: Array[PackedVector3Array] = []
var _areas: Array[PackedFloat32Array] = []
var _gaps: Array[Array] = [[], []] ## for each team: ways through broken fences, from one side to the other
var _open: Array[int] = []
var _rng := RandomNumberGenerator.new()


func build(map: GameMap, _world: SimWorld = null) -> void:
	for team in 2:
		var mesh: NavigationMesh = map.walk_maps[team] if team < map.walk_maps.size() else null
		if mesh == null:
			mesh = bake(map, team)
		_meshes.append(mesh)
		var m := NavigationServer3D.map_create()
		NavigationServer3D.map_set_cell_size(m, mesh.cell_size)
		NavigationServer3D.map_set_cell_height(m, mesh.cell_height)
		NavigationServer3D.map_set_use_async_iterations(m, false)
		NavigationServer3D.map_set_merge_rasterizer_cell_scale(m, 0.1)
		NavigationServer3D.map_set_active(m, true)
		var region := NavigationServer3D.region_create()
		NavigationServer3D.region_set_use_async_iterations(region, false)
		NavigationServer3D.region_set_map(region, m)
		NavigationServer3D.region_set_navigation_mesh(region, mesh)
		_maps.append(m)
		_regions.append(region)
		_measure(mesh)


func _measure(mesh: NavigationMesh) -> void:
	var v := mesh.vertices
	var corners := PackedVector3Array()
	var areas := PackedFloat32Array()
	var sum := 0.0
	for i in mesh.get_polygon_count():
		var p := mesh.get_polygon(i)
		for k in range(2, p.size()):
			var a := v[p[0]]
			var b := v[p[k - 1]]
			var c := v[p[k]]
			sum += (b - a).cross(c - a).length() * 0.5
			corners.append(a)
			corners.append(b)
			corners.append(c)
			areas.append(sum)
	_corners.append(corners)
	_areas.append(areas)


static func bake(map: Node3D, team: int) -> NavigationMesh:
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_collision_mask = GameConst.LAYER_WORLD | GameConst.LAYER_CLIP | GameConst.LAYER_NO_TEAM[team]
	mesh.cell_size = 0.15
	mesh.cell_height = 0.1
	mesh.agent_radius = 0.45
	mesh.agent_height = 1.8
	mesh.agent_max_climb = 0.4
	mesh.agent_max_slope = 45.0
	mesh.region_min_size = 12.0
	mesh.filter_baking_aabb = AABB(Vector3(-200, -2, -200), Vector3(400, 11, 400))
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh, source, map)
	# Things that can break stand in the way like everything else.
	var props := (map as GameMap).props
	if props != null:
		for i in props.count():
			var some := props.boxes_of(i)
			for k in range(some.x, some.x + some.y):
				var box := BoxMesh.new()
				box.size = props.box_half(k) * 2.0
				source.add_mesh_array(box.get_mesh_arrays(), props.box_transform(k))
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	var starts := PackedVector3Array()
	for t in (map as GameMap).get_spawns(team):
		starts.append(t.origin)
	_keep_reachable(mesh, starts)
	return mesh


## Forgets roofs, table tops and other places nobody can walk to from the spawns, so bots
## never try.
static func _keep_reachable(mesh: NavigationMesh, starts: PackedVector3Array) -> void:
	var v := mesh.vertices
	var count := mesh.get_polygon_count()
	if count == 0 or starts.is_empty():
		return
	var sides := {} # edge -> the polygons next to it
	var middles := PackedVector3Array()
	for i in count:
		var p := mesh.get_polygon(i)
		var middle := Vector3.ZERO
		for k in p.size():
			var a := Vector3i((v[p[k]] * 50.0).round())
			var b := Vector3i((v[p[(k + 1) % p.size()]] * 50.0).round())
			var key := [a, b] if a < b else [b, a]
			if not sides.has(key):
				sides[key] = PackedInt32Array()
			sides[key].append(i)
			middle += v[p[k]] / p.size()
		middles.append(middle)
	var seen := PackedByteArray()
	seen.resize(count)
	var todo := PackedInt32Array()
	for s in starts:
		var best := 0
		for i in count:
			if middles[i].distance_squared_to(s) < middles[best].distance_squared_to(s):
				best = i
		if seen[best] == 0:
			seen[best] = 1
			todo.append(best)
	while not todo.is_empty():
		var i := todo[-1]
		todo.remove_at(todo.size() - 1)
		var p := mesh.get_polygon(i)
		for k in p.size():
			var a := Vector3i((v[p[k]] * 50.0).round())
			var b := Vector3i((v[p[(k + 1) % p.size()]] * 50.0).round())
			for next: int in sides[[a, b] if a < b else [b, a]]:
				if seen[next] == 0:
					seen[next] = 1
					todo.append(next)
	var keep: Array[PackedInt32Array] = []
	for i in count:
		if seen[i] == 1:
			keep.append(mesh.get_polygon(i))
	mesh.clear_polygons()
	for p in keep:
		mesh.add_polygon(p)


## The engine finishes the walkable map a moment after build().
func is_ready() -> bool:
	return NavigationServer3D.map_get_iteration_id(_maps[0]) > 0 and NavigationServer3D.map_get_iteration_id(_maps[1]) > 0


func polygon_count() -> int:
	return _meshes[0].get_polygon_count()


func path(team: int, from: Vector3, to: Vector3) -> PackedVector3Array:
	if not is_ready():
		return PackedVector3Array()
	var way := NavigationServer3D.map_get_path(_maps[team], from, to, true)
	if _gaps[team].is_empty():
		return way
	# Is it shorter through one of the gaps? Only the most promising one gets worked out.
	var least := _length(way) - 1.5 if not way.is_empty() and way[-1].distance_to(to) < 1.0 else 60.0
	var a := Vector3.ZERO
	var b := Vector3.INF
	for gap: PackedVector3Array in _gaps[team]:
		for k in 2:
			var far := from.distance_to(gap[k]) + gap[k].distance_to(gap[1 - k]) + gap[1 - k].distance_to(to)
			if far < least:
				least = far
				a = gap[k]
				b = gap[1 - k]
	if b == Vector3.INF:
		return way
	var first := NavigationServer3D.map_get_path(_maps[team], from, a, true)
	var second := NavigationServer3D.map_get_path(_maps[team], b, to, true)
	if first.is_empty() or second.is_empty() or second[-1].distance_to(to) > 1.0 or first[-1].distance_to(a) > 0.5:
		return way
	first.append_array(second)
	return first if way.is_empty() or way[-1].distance_to(to) > 1.0 or _length(first) < _length(way) - 1.0 else way


## Anywhere on the ground or in a building.
func random_point(team: int) -> Vector3:
	var areas := _areas[team]
	if areas.is_empty():
		return Vector3.ZERO
	var i := mini(areas.bsearch(_rng.randf() * areas[-1]), areas.size() - 1) * 3
	var corners := _corners[team]
	var u := _rng.randf()
	var w := _rng.randf()
	if u + w > 1.0:
		u = 1.0 - u
		w = 1.0 - w
	return corners[i] + (corners[i + 1] - corners[i]) * u + (corners[i + 2] - corners[i]) * w


## How far the walkable ground reaches from a line through "from", to the side.
func reach(from: Vector3, across: Vector3) -> float:
	var most := 1.0
	for corners in _corners:
		for c in corners:
			most = maxf(most, absf((c - from).dot(across)))
	return most


func closest(team: int, p: Vector3) -> Vector3:
	if not is_ready():
		return p
	return NavigationServer3D.map_get_closest_point(_maps[team], p)


## A fence is gone: from now on the way may lead through there. Everything else that breaks stands in
## the open, where people walk around it anyway. The engine would need several milliseconds to take up
## a change in its own map, which is too long in the middle of a fight, so path() does it.
func open_up(p: SimWorld.Prop) -> void:
	if p.def.group != "fences" or p.id in _open:
		return
	_open.append(p.id)
	for team in _maps.size():
		var ends: Array[Vector3] = []
		for side: float in [-0.8, 0.8]:
			var want := p.place * Vector3(p.bounds.get_center().x, 0.1, side)
			var got := closest(team, want)
			if got.distance_to(want) < 0.8:
				ends.append(got)
		if ends.size() == 2 and ends[0].distance_to(ends[1]) > 0.6:
			_gaps[team].append(PackedVector3Array(ends))


## All fences stand again.
func close_up() -> void:
	_open.clear()
	for g in _gaps:
		g.clear()


func open_ways() -> int:
	return _gaps[0].size() + _gaps[1].size()


static func _length(way: PackedVector3Array) -> float:
	var sum := 0.0
	for i in range(1, way.size()):
		sum += way[i].distance_to(way[i - 1])
	return sum


func cleanup() -> void:
	close_up()
	for r in _regions:
		NavigationServer3D.free_rid(r)
	for m in _maps:
		NavigationServer3D.free_rid(m)
	_regions.clear()
	_maps.clear()
