class_name BotNav
extends RefCounted
## Lets bots find their way around. The walkable areas are worked out from the map when
## the server starts, so edited or brand new maps work without any extra setup. Each team
## has its own, because neither team can enter the other one's house.

const SQUARE := 2.0 ## meters, see _ground()
const SMALL := 0.7 ## meters; anything smaller isn't in anybody's way
const WORTH := 2.0 ## so many meters have to be saved by a new way
const LOOK_STEP := 0.15 ## meters between two looks for walkable ground: some aisles are narrow
const FAR_STEPS := 20
const STEP := 0.25 ## people walk over edges this high
const TRY := 3 ## new ways to work out for one path
# Water is there for people, but not for the toy car, and it takes longer: so bots mostly look for a bridge.
const DRY := 1 ## navigation layers
const WET := 2
const WADE_COST := 1.5
const SWIM_COST := 2.0
const SHORE := 0.2 ## meters of water at the edge of those pieces
# A bridge that can break is a walkable area of its own, with a layer of its own. So paths can leave it out from one
# moment to the next, without the engine working out its map again.
const BRIDGES := 4 ## layer of the first one, the others have the next ones
const BRIDGE_OUT := 0.4 ## meters that area reaches out over its ends
const BRIDGE_SIDE := 0.55 ## and to both sides of its middle
const BRIDGE_WIDE := 1.0 ## half of the bridge itself
const BRIDGE_ROOM := 0.45 ## people don't fit right next to its rails
const DECK := 0.12 ## people walk on it this high above where it stands, see extras/map/creekstuff.py
const BAKE_BOX := AABB(Vector3(-200, -4, -200), Vector3(400, 13, 400)) ## down to the bed of a creek

var _maps: Array[RID] = []
var _regions: Array[RID] = []
var _meshes: Array[NavigationMesh] = []
var _water := -1000.0
var _wet := PackedVector2Array() ## see GameMap.wet
var _wet_deep := PackedByteArray()
var _wet_at: Dictionary[Vector2i, PackedInt32Array] = {} ## the pieces in every square of the ground
# For picking random places: all walkable triangles, and their areas added up.
var _corners: Array[PackedVector3Array] = []
var _areas: Array[PackedFloat32Array] = []
var _squares: Array[Dictionary] = [] ## for each team: the triangles in every square of the ground
var _bridges: Array[SimWorld.Prop] = []
var version := 0 ## goes up when there are other ways than before
var _world: SimWorld
var _gaps: Array[Array] = [[], []] ## for each team: ways through what broke, from one side to the other
var _open: Array[int] = []
var _todo: Array[SimWorld.Prop] = [] ## broken things that still have to be looked at
var _rng := RandomNumberGenerator.new()
var _asked := -1


func build(map: GameMap, world: SimWorld = null) -> void:
	_world = world
	_water = map.water
	_wet = map.wet
	_wet_deep = map.wet_deep
	for i in _wet_deep.size():
		var low := (_wet[i * 4].min(_wet[i * 4 + 1]).min(_wet[i * 4 + 2]).min(_wet[i * 4 + 3]) / SQUARE).floor()
		var high := (_wet[i * 4].max(_wet[i * 4 + 1]).max(_wet[i * 4 + 2]).max(_wet[i * 4 + 3]) / SQUARE).floor()
		for x in range(int(low.x), int(high.x) + 1):
			for z in range(int(low.y), int(high.y) + 1):
				var list: PackedInt32Array = _wet_at.get(Vector2i(x, z), PackedInt32Array())
				list.append(i)
				_wet_at[Vector2i(x, z)] = list
	if world != null:
		for p in world.props:
			if p.def.bridge:
				_bridges.append(p)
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
		NavigationServer3D.region_set_navigation_layers(region, DRY)
		_maps.append(m)
		_regions.append(region)
		_measure(mesh)
		if not _wet_deep.is_empty():
			NavigationServer3D.map_set_edge_connection_margin(m, 0.6)
			_add_water(m, map.water_maps[0] if map.water_maps.size() > 1 else _pieces(0), WADE_COST)
			_add_water(m, map.water_maps[1] if map.water_maps.size() > 1 else _pieces(1), SWIM_COST)
		for k in _bridges.size():
			_add_bridge(m, k)


## The water that is deep, or the rest of it, as a walkable area of its own.
func _add_water(m: RID, mesh: NavigationMesh, cost: float) -> void:
	var region := NavigationServer3D.region_create()
	NavigationServer3D.region_set_use_async_iterations(region, false)
	NavigationServer3D.region_set_map(region, m)
	NavigationServer3D.region_set_navigation_layers(region, WET)
	NavigationServer3D.region_set_travel_cost(region, cost)
	NavigationServer3D.region_set_navigation_mesh(region, mesh)
	_regions.append(region)


func _add_bridge(m: RID, k: int) -> void:
	var p := _bridges[k]
	var mesh := NavigationMesh.new()
	mesh.cell_size = _meshes[0].cell_size
	mesh.cell_height = _meshes[0].cell_height
	mesh.vertices = p.place * PackedVector3Array(bridge_outline(p.bounds, BRIDGE_SIDE, DECK))
	mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationServer3D.region_create()
	NavigationServer3D.region_set_use_async_iterations(region, false)
	NavigationServer3D.region_set_map(region, m)
	NavigationServer3D.region_set_navigation_layers(region, BRIDGES << k)
	NavigationServer3D.region_set_navigation_mesh(region, mesh)
	_regions.append(region)
	NavigationServer3D.map_set_edge_connection_margin(m, 0.6)


## The corners of the area on top of a bridge, seen from where it stands. It lies along its own x axis.
static func bridge_outline(bounds: AABB, side: float, y: float) -> Array[Vector3]:
	var a := bounds.position.x - BRIDGE_OUT
	var b := bounds.end.x + BRIDGE_OUT
	return [Vector3(a, y, -side), Vector3(b, y, -side), Vector3(b, y, side), Vector3(a, y, side)]


## Which areas a path may use right now.
func _layers(dry: bool) -> int:
	var out := DRY if dry else DRY | WET
	for k in _bridges.size():
		if not _bridges[k].broken:
			out |= BRIDGES << k
	return out


## Is this on top of a bridge that still stands? Then exactly where, otherwise INF.
func _on_bridge(p: Vector3, side: float) -> Vector3:
	for b in _bridges:
		if not b.broken:
			var q := b.to_local * p
			if absf(q.z) <= side and absf(q.y - DECK) < 0.5 and q.x >= b.bounds.position.x - BRIDGE_OUT and q.x <= b.bounds.end.x + BRIDGE_OUT:
				return b.place * Vector3(q.x, DECK, q.z)
	return Vector3.INF


## For maps without water_maps: the pieces as they are.
func _pieces(deep: int) -> NavigationMesh:
	var mesh := NavigationMesh.new()
	mesh.cell_size = _meshes[0].cell_size
	mesh.cell_height = _meshes[0].cell_height
	var v := PackedVector3Array()
	for i in _wet_deep.size():
		if _wet_deep[i] == deep:
			var first := v.size()
			for k in 4:
				v.append(Vector3(_wet[i * 4 + k].x, _water - SHORE, _wet[i * 4 + k].y))
			mesh.add_polygon(PackedInt32Array([first, first + 1, first + 2, first + 3]))
	mesh.vertices = v
	return mesh


## The same, but worked out in advance, without the rocks and other places where nobody fits.
static func bake_water(map: GameMap, deep: int, no_room: Array[PackedVector2Array]) -> NavigationMesh:
	var mesh := NavigationMesh.new()
	mesh.cell_size = 0.15
	mesh.cell_height = 0.1
	mesh.agent_radius = 0.0
	mesh.agent_max_climb = 0.2
	mesh.region_min_size = 4.0
	mesh.filter_baking_aabb = BAKE_BOX
	var faces := PackedVector3Array()
	for i in map.wet_deep.size():
		if map.wet_deep[i] != deep:
			continue
		var at := PackedVector3Array()
		for k in 4:
			at.append(Vector3(map.wet[i * 4 + k].x, map.water - SHORE, map.wet[i * 4 + k].y))
		if (at[1] - at[0]).cross(at[2] - at[0]).y > 0.0: # they have to face up
			at.reverse()
		faces.append_array([at[0], at[1], at[2], at[0], at[2], at[3]])
	var source := NavigationMeshSourceGeometryData3D.new()
	source.add_faces(faces, Transform3D.IDENTITY)
	for outline in no_room:
		var piece := PackedVector3Array()
		for p in outline:
			piece.append(Vector3(p.x, 0.0, p.y))
		source.add_projected_obstruction(piece, map.water - 1.0, 2.0, true)
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	return mesh


func has_water() -> bool:
	return not _wet_deep.is_empty()


## Would somebody who stands or swims there be in the water? 0 = no, 1 = yes, 2 = it's too deep to stand.
func wet_at(p: Vector3) -> int:
	if p.y > _water:
		return 0
	var list: PackedInt32Array = _wet_at.get(Vector2i(floori(p.x / SQUARE), floori(p.z / SQUARE)), PackedInt32Array())
	var at := Vector2(p.x, p.z)
	for i in list:
		if Geometry2D.is_point_in_polygon(at, _wet.slice(i * 4, i * 4 + 4)):
			return 1 + _wet_deep[i]
	return 0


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
	var squares: Dictionary[Vector2i, Array] = {}
	for t in range(0, corners.size(), 3):
		var low := (corners[t].min(corners[t + 1]).min(corners[t + 2]) / SQUARE).floor()
		var high := (corners[t].max(corners[t + 1]).max(corners[t + 2]) / SQUARE).floor()
		for x in range(int(low.x), int(high.x) + 1):
			for z in range(int(low.z), int(high.z) + 1):
				var key := Vector2i(x, z)
				if not squares.has(key):
					squares[key] = []
				squares[key].append(t)
	_squares.append(squares)


## The walkable ground right at this spot, or INF. The engine's own search for the closest point takes far
## longer.
func _ground(team: int, p: Vector3) -> Vector3:
	var list: Variant = _squares[team].get(Vector2i(floori(p.x / SQUARE), floori(p.z / SQUARE)))
	if list == null:
		return Vector3.INF
	var v := _corners[team]
	var at := Vector2(p.x, p.z)
	for t: int in list:
		var a := v[t]
		var b := v[t + 1]
		var c := v[t + 2]
		var u := Vector2(b.x - a.x, b.z - a.z)
		var w := Vector2(c.x - a.x, c.z - a.z)
		var whole := u.cross(w)
		if absf(whole) < 0.00001:
			continue
		var q := at - Vector2(a.x, a.z)
		var m := q.cross(w) / whole
		var n := u.cross(q) / whole
		if m >= 0.0 and n >= 0.0 and m + n <= 1.0:
			var y := a.y + (b.y - a.y) * m + (c.y - a.y) * n
			if absf(y - p.y) < 0.5:
				return Vector3(p.x, y, p.z)
	return Vector3.INF


## The same for others: is this somewhere people of that team can stand? Then exactly where, otherwise INF.
func ground(team: int, p: Vector3) -> Vector3:
	var got := _ground(team, p)
	return got if got != Vector3.INF or _bridges.is_empty() else _on_bridge(p, BRIDGE_SIDE + 0.1)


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
	mesh.filter_baking_aabb = BAKE_BOX
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh, source, map)
	# Things that can break stand in the way like everything else.
	var props := (map as GameMap).props
	if props != null:
		for i in props.count():
			if Breakable.kind(props.kind_of(i)).bridge: # see _add_bridge()
				var bounds := props.bounds_of(i)
				var hole := props.place_of(i) * PackedVector3Array(bridge_outline(bounds, BRIDGE_WIDE + BRIDGE_ROOM, 0.0))
				source.add_projected_obstruction(hole, -4.0, 5.0, true)
				continue
			var some := props.boxes_of(i)
			for k in range(some.x, some.x + some.y):
				if props.box_layer(k) == GameConst.LAYER_PART:
					continue
				var box := BoxMesh.new()
				box.size = props.box_half(k) * 2.0
				source.add_mesh_array(box.get_mesh_arrays(), props.box_transform(k))
	# The water is no ground, see _add_water(). Bridges over it are.
	var wet := (map as GameMap).wet
	for i in range(0, wet.size(), 4):
		var piece := PackedVector3Array()
		for k in 4:
			piece.append(Vector3(wet[i + k].x, 0.0, wet[i + k].y))
		source.add_projected_obstruction(piece, -6.0, 6.0 + (map as GameMap).water - 0.05, true)
	# And nobody walks on the floor of a pool, or on the edge of one that stands above the ground.
	var pools := (map as GameMap).pools
	for o in range(0, pools.size(), GameMap.POOL):
		var wide := Vector2(pools[o + 3], pools[o + 4]) + Vector2(0.12, 0.12)
		var outline := PackedVector3Array()
		for k in 12 if pools[o + 6] > 0.5 else 4:
			var at := Vector2.from_angle(TAU * k / 12.0) * wide.x * 1.03 if pools[o + 6] > 0.5 else Vector2([-1.0, 1.0, 1.0, -1.0][k], [-1.0, -1.0, 1.0, 1.0][k]) * wide
			outline.append(Vector3(pools[o], 0.0, pools[o + 2]) + Vector3(at.x, 0.0, at.y).rotated(Vector3.UP, pools[o + 5]))
		source.add_projected_obstruction(outline, pools[o + 1] - pools[o + 7] - 0.5, pools[o + 7] + 0.9, true)
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	var starts := PackedVector3Array()
	for t in (map as GameMap).get_spawns(team):
		starts.append(t.origin)
	_keep_reachable(mesh, starts)
	_put_together(mesh)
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


## The baker leaves only triangles. Put together to bigger pieces wherever that makes no dent, they are less than half as
## many, and looking for a way takes half as long. All corners stay, so that the edges of neighbors still match.
static func _put_together(mesh: NavigationMesh) -> void:
	const MOST_CORNERS := 12
	const FLAT := 0.02 ## how far a corner may be from the plane of the other piece
	var v := mesh.vertices
	var pieces: Array[PackedInt32Array] = []
	var ids: Dictionary[Vector3i, int] = {} # corners at the same place get the same number
	var at := PackedInt32Array()
	for p in v:
		at.append(ids.get_or_add(Vector3i((p * 200.0).round()), at.size()))
	var sides := {} # edge, in one direction -> the piece it belongs to
	for i in mesh.get_polygon_count():
		var p := mesh.get_polygon(i)
		for k in p.size():
			p[k] = at[p[k]]
			sides[Vector2i(p[k], at[mesh.get_polygon(i)[(k + 1) % p.size()]])] = i
		pieces.append(p)
	var inner: Array[Vector2i] = []
	for e: Vector2i in sides:
		if e.x < e.y and sides.has(Vector2i(e.y, e.x)):
			inner.append(e)
	inner.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return v[a.x].distance_squared_to(v[a.y]) > v[b.x].distance_squared_to(v[b.y]))
	var now := range(pieces.size()) # which piece each one has become part of
	var find := func(i: int) -> int:
		while now[i] != i:
			now[i] = now[now[i]]
			i = now[i]
		return i
	for e in inner:
		var i: int = find.call(sides[e])
		var j: int = find.call(sides[Vector2i(e.y, e.x)])
		if i == j or pieces[i].size() + pieces[j].size() - 2 > MOST_CORNERS:
			continue
		var a := pieces[i]
		var b := pieces[j]
		var ka := a.find(e.x)
		var kb := b.find(e.y)
		if ka < 0 or kb < 0 or a[(ka + 1) % a.size()] != e.y or b[(kb + 1) % b.size()] != e.x:
			continue
		# all of a from the end of the edge on, then what b has beyond it
		var whole := PackedInt32Array()
		for k in a.size():
			whole.append(a[(ka + 1 + k) % a.size()])
		for k in range(2, b.size()):
			whole.append(b[(kb + k) % b.size()])
		if _is_flat(v, a, b, FLAT) and _has_no_dent(v, whole):
			pieces[i] = whole
			pieces[j] = PackedInt32Array()
			now[j] = i
	mesh.clear_polygons()
	for p in pieces:
		if p.size() > 2:
			mesh.add_polygon(p)


static func _is_flat(v: PackedVector3Array, a: PackedInt32Array, b: PackedInt32Array, most: float) -> bool:
	var normal := Vector3.ZERO
	for k in range(2, a.size()):
		normal += (v[a[k - 1]] - v[a[0]]).cross(v[a[k]] - v[a[0]])
	if normal.length_squared() < 0.0000001:
		return false
	normal = normal.normalized()
	for list in [a, b]:
		for i: int in list:
			if absf(normal.dot(v[i] - v[a[0]])) > most:
				return false
	return true


static func _has_no_dent(v: PackedVector3Array, p: PackedInt32Array) -> bool:
	var turn := 0.0
	for k in p.size():
		var a := v[p[k]]
		var b := v[p[(k + 1) % p.size()]]
		var c := v[p[(k + 2) % p.size()]]
		var bend := (b.x - a.x) * (c.z - b.z) - (b.z - a.z) * (c.x - b.x)
		if absf(bend) < 0.0002:
			continue
		if turn != 0.0 and signf(bend) != turn:
			return false
		turn = signf(bend)
	return turn != 0.0


## The engine finishes the walkable map a moment after build().
func is_ready() -> bool:
	return NavigationServer3D.map_get_iteration_id(_maps[0]) > 0 and NavigationServer3D.map_get_iteration_id(_maps[1]) > 0


func polygon_count() -> int:
	return _meshes[0].get_polygon_count()


## The engine needs a millisecond or more for every way it looks for on a big map. So only one bot may ask in each tick, and
## the others walk on until it's their turn.
func may_ask(tick: int) -> bool:
	if _asked == tick:
		return false
	_asked = tick
	return true


func path(team: int, from: Vector3, to: Vector3, dry := false) -> PackedVector3Array:
	if not is_ready():
		return PackedVector3Array()
	var layers := _layers(dry)
	var way := NavigationServer3D.map_get_path(_maps[team], from, to, true, layers)
	if _gaps[team].is_empty() or dry:
		return way
	# Is it shorter through one of the gaps? Only the most promising ones get worked out.
	var best := _length(way) - 1.0 if not way.is_empty() and way[-1].distance_to(to) < 1.0 else 60.0
	var some: Array[Array] = []
	for gap: PackedVector3Array in _gaps[team]:
		var long := gap[0].distance_to(gap[1])
		for k in 2:
			var far := from.distance_to(gap[k]) + long + gap[1 - k].distance_to(to)
			if far < best - 0.5:
				some.append([far, gap[k], gap[1 - k]])
	some.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in mini(some.size(), TRY):
		if some[i][0] >= best:
			break
		var first := NavigationServer3D.map_get_path(_maps[team], from, some[i][1], true, layers)
		var second := NavigationServer3D.map_get_path(_maps[team], some[i][2], to, true, layers)
		if first.is_empty() or second.is_empty() or second[-1].distance_to(to) > 1.0 or first[-1].distance_to(some[i][1]) > 0.5:
			continue
		first.append_array(second)
		if _length(first) < best:
			best = _length(first)
			way = first
	return way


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


## How many square meters people can walk on, upper floors included.
func walkable() -> float:
	return _areas[0][-1] if not _areas[0].is_empty() else 0.0


## How far the walkable ground reaches from a line through "from", to the side.
func reach(from: Vector3, across: Vector3) -> float:
	var most := 1.0
	for corners in _corners:
		for c in corners:
			most = maxf(most, absf((c - from).dot(across)))
	return most


## Takes about as long as everything else a bot does in ten ticks, on a big map even longer. For "is this
## walkable at all?" ground() is a lot faster.
func closest(team: int, p: Vector3) -> Vector3:
	if not is_ready():
		return p
	var got := NavigationServer3D.map_get_closest_point(_maps[team], p)
	if not _bridges.is_empty():
		for b in _bridges:
			var q := b.to_local * got
			if b.broken and absf(q.z) <= BRIDGE_SIDE + 0.05 and absf(q.y - DECK) < 0.3 and q.x > b.bounds.position.x - BRIDGE_OUT and q.x < b.bounds.end.x + BRIDGE_OUT:
				return b.place * Vector3(b.bounds.position.x - BRIDGE_OUT - 0.3 if q.x < 0.0 else b.bounds.end.x + BRIDGE_OUT + 0.3, 0.0, q.z)
	return got


# --- New ways ---------------------------------------------------------------------------------


## Something is gone, and maybe there's a way through now where it stood. Small things don't matter:
## people walk around them without noticing. The engine would need several milliseconds to take up a change
## in its own map, which is too long in the middle of a fight. So these ways are kept in a list of their
## own, and path() knows about them. Looking for them happens in update(), one thing per tick.
func open_up(p: SimWorld.Prop) -> void:
	if p.def.bridge: # one way less
		version += 1
		return
	if p.id in _open or p.stands_on > 0 or maxf(p.bounds.size.x, p.bounds.size.z) < SMALL:
		return
	_open.append(p.id)
	_todo.append(p)


func update() -> void:
	if _todo.is_empty() or not is_ready() or _world == null:
		return
	var p: SimWorld.Prop = _todo.pop_front()
	for team in _maps.size():
		for axis: int in ([2] if p.def.group == "fences" else [2, 0]):
			_look_through(team, p, axis)


## Is there a way across the place where this stood, and is it any good? It may lead through the places of
## other things that are gone too.
func _look_through(team: int, p: SimWorld.Prop, axis: int) -> void:
	var side_axis := 2 - axis
	var out := p.bounds.size[axis] * 0.5 + 0.43
	for off: float in [0.0, -0.3, 0.3]:
		var ends: Array[Vector3] = []
		for side: float in [-1.0, 1.0]:
			for k in FAR_STEPS:
				var at := p.bounds.get_center()
				at.y = 0.1
				at[axis] += side * (out + k * LOOK_STEP)
				at[side_axis] += off * p.bounds.size[side_axis]
				var got := _ground(team, p.place * at)
				if got != Vector3.INF:
					ends.append(got)
					break
			if ends.is_empty():
				break
		if ends.size() < 2 or absf(ends[0].y - ends[1].y) > 0.6 or not _is_free(team, ends[0], ends[1]):
			continue
		var straight := ends[0].distance_to(ends[1])
		var around := NavigationServer3D.map_get_path(_maps[team], ends[0], ends[1], true, _layers(false))
		if around.is_empty() or around[-1].distance_to(ends[1]) > 0.5 or _length(around) > straight + WORTH:
			_gaps[team].append(PackedVector3Array(ends))
			version += 1
		return


## Can somebody walk from one end to the other in a straight line, with a bit of room on both sides? Goes
## along the real floor in short pieces: there may be a curb on the way, or a chair that's still standing.
func _is_free(team: int, a: Vector3, b: Vector3) -> bool:
	var way := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var pieces := ceili(way.length() / 0.35)
	if pieces < 1:
		return false
	_world.use_hull(SimWorld.Hull.STAND, team)
	var side := way.normalized().cross(Vector3.UP) * 0.09
	for off: Vector3 in [Vector3.ZERO, side, -side]:
		if _world.sweep(a + off + Vector3.UP * STEP, b - a):
			return false
	var before := Vector3.INF
	for k in pieces + 1:
		var at := a.lerp(b, float(k) / pieces)
		if not _world.ray_floor(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.45) or _world.ray_prop != 0:
			return false
		at.y = _world.ray_pos.y
		if before != Vector3.INF and (absf(at.y - before.y) > GameConst.STEP_HEIGHT or _world.sweep(before + Vector3.UP * STEP, at - before)):
			return false
		before = at
	return true


## Everything stands again.
func close_up() -> void:
	_open.clear()
	_todo.clear()
	version += 1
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
