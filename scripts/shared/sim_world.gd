class_name SimWorld
extends RefCounted
## Collision questions the game rules ask: "can this player move here?" and "what does
## this bullet hit?". The server and each player's game have one of these each.

enum Hull { STAND, CROUCH, CAR }

const CAR_RADIUS := 0.2
const MARGIN := 0.004
const SQUARE := 8.0 ## meters, see props_near()

## A door. People push straight through it, but it stops bullets and sight while closed. A glass
## door doesn't stop sight, and no bullets either once its glass is broken.
class Door:
	var id := 0
	var pos := Vector3.ZERO ## middle of the doorway, at the floor
	var yaw := 0.0 ## the way the doorway faces
	var width := 1.0
	var height := 2.1
	var style := 0
	var open := false
	var broken := false
	## When it last started to open and last finished closing. Shots are judged by the
	## moment the shooter saw, so both are needed.
	var opened_at := -1
	var closed_at := 0
	var side := 1.0 ## which way it swings: away from whoever came through
	var hold_until := 0
	var keeps_out := -1 ## stays shut for this team
	var glass := false
	var glass_damage := 0.0 ## 1 = the glass is gone; that lasts until a new match, or a new door
	var glass_gone := false
	var wear := 0.0 ## on the server: what bullets did to it, 1 = it falls to pieces
	var body: RID
	var shape: RID
	var to_local := Transform3D.IDENTITY

	func blocks(tick: float) -> bool:
		if broken or open:
			return tick < opened_at and tick >= closed_at
		return tick >= closed_at or tick < opened_at

## A window. Solid until enough shots have hit it; then it stays gone for the rest of the match.
class Pane:
	var id := 0
	var pos := Vector3.ZERO ## middle of the glass
	var yaw := 0.0
	var width := 1.0
	var height := 1.0
	var kind := 0 ## 0 = window with bars, 1 = shop window, 2 = small one up high
	var damage := 0.0 ## 1 = broken
	var broken := false
	var spot := Vector2.ZERO ## where the first shot hit it, -1..1 across and up
	var to_local := Transform3D.IDENTITY
	var body: RID
	var shape: RID

	## How far a point is from the nearest bit of glass.
	func distance_to(p: Vector3) -> float:
		var q := to_local * p
		return Vector3(maxf(absf(q.x) - width * 0.5, 0.0), maxf(absf(q.y) - height * 0.5, 0.0), q.z).length()

	## Would someone standing at "feet" be within "reach" of the glass?
	func touches(feet: Vector3, reach: float) -> bool:
		var q := to_local * feet
		return absf(q.z) < reach and absf(q.x) < width * 0.5 + GameConst.HULL_RADIUS and q.y < height * 0.5 and q.y + GameConst.HULL_HEIGHT > -height * 0.5

## Something on the map that can break, see Breakable. It stays gone for the rest of the match.
class Prop:
	var id := 0
	var def: Breakable.Kind
	var place := Transform3D.IDENTITY ## where it stands
	var to_local := Transform3D.IDENTITY
	var bounds := AABB() ## seen from there
	var middle := Vector3.ZERO
	var size := 1.0 ## from its middle to the furthest corner
	var damage := 0.0 ## 1 = broken
	var broken := false
	var broken_at := 0
	var broken_by := 0 ## that player saw it at once; on the players' side, -1 is the player
	var stands_on := 0 ## the number of the thing below it, or 0
	var also_on := 0 ## and of a second one, for things on two others
	var carries: Array[int] = [] ## and of those on top of it
	var boxes: Array[Transform3D] = [] ## from the world into each of its boxes
	var halves: PackedVector3Array = []
	var part_boxes: Array[Transform3D] = [] ## the same for the parts that only bullets hit
	var part_halves: PackedVector3Array = []
	var body: RID
	var clip: RID ## the part that only stops people, like the room below a table
	var parts: RID ## see GameConst.LAYER_PART
	var shapes: Array[RID] = []
	var _asked := 0 ## see props_near()

	func distance_to(p: Vector3) -> float:
		var q := to_local * p
		return q.distance_to(q.clamp(bounds.position, bounds.end))

	## Would somebody standing at "feet" be within "reach" of it?
	func touches(feet: Vector3, reach: float) -> bool:
		var q := to_local * feet
		var low := bounds.position
		var high := bounds.end
		return q.x > low.x - reach and q.x < high.x + reach and q.z > low.z - reach and q.z < high.z + reach and q.y < high.y and q.y + GameConst.HULL_HEIGHT > low.y

	## How many meters of it a bullet on this line has to get through.
	func way_through(from: Vector3, dir: Vector3) -> float:
		return _way(boxes, halves, from, dir) + _way(part_boxes, part_halves, from, dir)

	## Does it only touch the parts that nobody can bump into?
	func only_parts(from: Vector3, dir: Vector3) -> bool:
		return _way(boxes, halves, from, dir) <= 0.0

	## Its fragile parts take more harm from a bullet on this line.
	func softness(from: Vector3, dir: Vector3) -> float:
		return def.fragile if def.fragile != 1.0 and only_parts(from, dir) else 1.0

	static func _way(list: Array[Transform3D], half: PackedVector3Array, from: Vector3, dir: Vector3) -> float:
		var sum := 0.0
		for i in list.size():
			var a := list[i] * from
			var d := list[i].basis * dir
			var first := 0.0
			var last := 1000.0
			for k in 3:
				if absf(d[k]) < 0.00001:
					if absf(a[k]) > half[i][k]:
						last = -1.0
				else:
					var t := -a[k] / d[k]
					var h := half[i][k] / absf(d[k])
					first = maxf(first, t - h)
					last = minf(last, t + h)
			sum += maxf(last - first, 0.0)
		return sum

## Water between walls of its own, higher than the rest of it: see GameMap.pools.
class Pool:
	var middle := Vector3.ZERO ## of the surface
	var to_local := Transform3D.IDENTITY
	var half := Vector2.ONE ## from the middle to the sides. If it's round, x says how far that is
	var round := false
	var depth := 1.0
	var reach := 1.0

	func holds(x: float, z: float) -> bool:
		var q := to_local * Vector3(x, middle.y, z)
		return q.x * q.x + q.z * q.z < half.x * half.x if round else absf(q.x) < half.x and absf(q.z) < half.y

# Results of the last sweep()
var travel := Vector3.ZERO
var remainder := Vector3.ZERO
var normal := Vector3.UP
var point := Vector3.ZERO

# Results of the last ray()
var ray_pos := Vector3.ZERO
var ray_normal := Vector3.UP
var ray_door := 0 ## id of the door that was hit, or 0
var ray_pane := 0 ## id of the window that was hit, or 0
var ray_prop := 0 ## number of the breakable thing that was hit, or 0
var ray_body := RID()
var ray_part := 0 ## which box of that body

var doors: Array[Door] = []
var panes: Array[Pane] = []
var props: Array[Prop] = []
var _props_in: Dictionary[Vector2i, Array] = {} ## for every square of the ground: what reaches into it
var _questions := 0
var bushes: Array[Transform3D] = [] ## see GameMap.get_bushes, turned around: from the world into the box
var _holes: Array[Pane] = [] ## broken windows big enough to get through
var _door_of: Dictionary[RID, int] = {}
var _pane_of: Dictionary[RID, int] = {}
var _prop_of: Dictionary[RID, int] = {}
var water := -1000.0 ## how high it stands, see GameMap.water. Ask water_at() for a place: there can be a pool
var pools: Array[Pool] = []
var _bouncy: Array[Prop] = [] ## trampolines
var viewer := 0 ## whose shot it is, for things that broke a moment ago, see Prop.broken_by
var _fading: Array[Prop] = [] ## see LAYER_GONE

var _space: RID
var _direct: PhysicsDirectSpaceState3D
var _shapes: Array[RID] = []
var _bodies: Array[RID] = [] ## one per hull and team, and again for going through glass
var _current: RID
var _middle := GameConst.HULL_HEIGHT * 0.5
var _params := PhysicsTestMotionParameters3D.new()
var _result := PhysicsTestMotionResult3D.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _open_tick := -1.0
var _open: Array[RID] = []


func setup(world: World3D) -> void:
	_space = world.space
	_direct = world.direct_space_state
	for hull in 3:
		var shape: RID
		if hull == Hull.CAR:
			shape = PhysicsServer3D.sphere_shape_create()
			PhysicsServer3D.shape_set_data(shape, CAR_RADIUS)
		else:
			shape = PhysicsServer3D.capsule_shape_create()
			PhysicsServer3D.shape_set_data(shape, {
				"radius": GameConst.HULL_RADIUS,
				"height": GameConst.HULL_HEIGHT if hull == Hull.STAND else GameConst.HULL_CROUCHED})
		_shapes.append(shape)
	for glass: int in [GameConst.LAYER_GLASS, 0]:
		for hull in 3:
			for team in 2:
				var body := PhysicsServer3D.body_create()
				PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_KINEMATIC)
				PhysicsServer3D.body_set_collision_layer(body, 0)
				PhysicsServer3D.body_set_collision_mask(body, (GameConst.LAYER_WORLD if glass == 0 else GameConst.LAYER_SOLID | GameConst.LAYER_CLIP_LIGHT) | GameConst.LAYER_CLIP | GameConst.LAYER_NO_TEAM[team] | glass)
				PhysicsServer3D.body_add_shape(body, _shapes[hull])
				PhysicsServer3D.body_set_space(body, _space)
				PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(Basis.IDENTITY, Vector3(0, -500, 0)))
				_bodies.append(body)
	_current = _bodies[0]
	_params.margin = MARGIN
	_params.max_collisions = 1
	_ray.collision_mask = GameConst.LAYER_WORLD | GameConst.LAYER_DOOR
	_ray.collide_with_areas = false


func cleanup() -> void:
	for d in doors:
		PhysicsServer3D.free_rid(d.body)
		PhysicsServer3D.free_rid(d.shape)
	doors.clear()
	for p in panes:
		PhysicsServer3D.free_rid(p.body)
		PhysicsServer3D.free_rid(p.shape)
	panes.clear()
	for p in props:
		for r in [p.body, p.clip, p.parts] + p.shapes:
			if r.is_valid():
				PhysicsServer3D.free_rid(r)
	props.clear()
	pools.clear()
	_bouncy.clear()
	_props_in.clear()
	_fading.clear()
	for r in _bodies:
		PhysicsServer3D.free_rid(r)
	for r in _shapes:
		PhysicsServer3D.free_rid(r)
	_bodies.clear()
	_shapes.clear()


## Which body the next sweeps are for: someone standing, crouching, or a toy car. Bob's charge
## goes straight through glass, fences and everything else that is light.
func use_hull(hull: Hull, team: int, through_glass := false) -> void:
	_current = _bodies[hull * 2 + (team & 1) + (6 if through_glass else 0)]
	match hull:
		Hull.STAND: _middle = GameConst.HULL_HEIGHT * 0.5
		Hull.CROUCH: _middle = GameConst.HULL_CROUCHED * 0.5
		Hull.CAR: _middle = CAR_RADIUS


## Moves the body from "from" (feet) along "motion" until it touches something.
func sweep(from: Vector3, motion: Vector3) -> bool:
	_params.from = Transform3D(Basis.IDENTITY, Vector3(from.x, from.y + _middle, from.z))
	_params.motion = motion
	var hit := PhysicsServer3D.body_test_motion(_current, _params, _result)
	travel = _result.get_travel()
	if hit and _result.get_collision_count() > 0:
		normal = _result.get_collision_normal(0)
		point = _result.get_collision_point(0)
		remainder = _result.get_remainder()
		return true
	remainder = Vector3.ZERO
	return false


## The way of a bullet: a straight line from "from" to "to". "tick" decides which doors were open.
func ray(from: Vector3, to: Vector3, tick: float) -> bool:
	return ray_through(from, to, tick, [])


## The same, for a bullet that has gone through "skip" already. What broke only a moment ago still
## counts for somebody who saw it standing when they shot. "parts": those of LAYER_PART count too.
func ray_through(from: Vector3, to: Vector3, tick: float, skip: Array[RID], parts := false) -> bool:
	_ray.collision_mask = GameConst.LAYER_SOLID | GameConst.LAYER_DOOR | GameConst.LAYER_GLASS | GameConst.LAYER_GLASS_DOOR | (GameConst.LAYER_PART if parts else 0)
	var past := _open_doors(tick)
	if not skip.is_empty() or not _fading.is_empty():
		past = past + skip
		for i in range(_fading.size() - 1, -1, -1):
			var p := _fading[i]
			if tick > p.broken_at + GameConst.MAX_REWIND_TICKS + 4 or tick < p.broken_at - 400:
				_fading.remove_at(i)
				_set_layers(p)
			elif tick >= p.broken_at or (viewer != 0 and p.broken_by == viewer):
				past.append_array(bodies_of(p))
			elif not parts and p.parts.is_valid():
				past.append(p.parts)
		if not _fading.is_empty():
			_ray.collision_mask |= GameConst.LAYER_GONE
	_ray.exclude = past
	return _cast(from, to)


## Can someone at "from" see "to"? Glass doesn't block the view.
func ray_sight(from: Vector3, to: Vector3, tick: float) -> bool:
	_ray.collision_mask = GameConst.LAYER_SOLID | GameConst.LAYER_DOOR
	_ray.exclude = _open_doors(tick)
	return _cast(from, to)


## The way of something thrown: the same, only that it doesn't fit through chain-link.
func ray_throw(from: Vector3, to: Vector3, tick: float) -> bool:
	_ray.collision_mask = GameConst.LAYER_SOLID | GameConst.LAYER_DOOR | GameConst.LAYER_MESH
	_ray.exclude = _open_doors(tick)
	return _cast(from, to)


## How high the water stands where "p" is.
func water_at(p: Vector3) -> float:
	for o in pools:
		if absf(p.x - o.middle.x) < o.reach and absf(p.z - o.middle.z) < o.reach and p.y > o.middle.y - o.depth - 0.4 and o.holds(p.x, p.z):
			return o.middle.y
	return water


## Where a straight line goes into the water from above, or INF.
func into_water(from: Vector3, to: Vector3) -> Vector3:
	var best := Vector3.INF
	if from.y > water and to.y < water:
		best = from.lerp(to, (from.y - water) / (from.y - to.y))
	for o in pools:
		if from.y > o.middle.y and to.y < o.middle.y:
			var at := from.lerp(to, (from.y - o.middle.y) / (from.y - to.y))
			if o.holds(at.x, at.z) and (best == Vector3.INF or from.distance_squared_to(at) < from.distance_squared_to(best)):
				best = at
	return best


func add_pool(middle: Vector3, half: Vector2, yaw: float, is_round: bool, depth: float) -> void:
	var o := Pool.new()
	o.middle = middle
	o.half = half
	o.round = is_round
	o.depth = depth
	o.reach = half.x if is_round else half.length()
	o.to_local = Transform3D(Basis(Vector3.UP, yaw), middle).affine_inverse()
	pools.append(o)


## Is that on the mat of a trampoline that still stands?
func bounces_at(feet: Vector3, slack := 0.16) -> bool:
	for p in _bouncy:
		if not p.broken and absf(feet.x - p.middle.x) < p.size and absf(feet.z - p.middle.z) < p.size:
			var q := p.to_local * feet - p.bounds.get_center()
			if absf(q.y - p.bounds.size.y * 0.5) < slack and Vector2(q.x, q.z).length() < minf(p.bounds.size.x, p.bounds.size.z) * 0.5:
				return true
	return false


func in_bush(p: Vector3) -> bool:
	for b in bushes:
		var q := b * p
		if absf(q.x) < 1.0 and absf(q.y) < 1.0 and absf(q.z) < 1.0:
			return true
	return false


## A bullet from someone standing in a doorway: doors don't matter.
func ray_past_doors(from: Vector3, to: Vector3) -> bool:
	_ray.collision_mask = GameConst.LAYER_SOLID | GameConst.LAYER_GLASS
	_ray.exclude = []
	return _cast(from, to)


## Same, but only solid parts of the map count.
func ray_world(from: Vector3, to: Vector3) -> bool:
	_ray.collision_mask = GameConst.LAYER_SOLID
	_ray.exclude = []
	return _cast(from, to)


## Same, but only what never breaks counts.
func ray_fixed(from: Vector3, to: Vector3) -> bool:
	_ray.collision_mask = GameConst.LAYER_FIXED
	_ray.exclude = []
	return _cast(from, to)


## The unbroken window between two points, or 0 if there is none.
func pane_between(from: Vector3, to: Vector3) -> int:
	_ray.collision_mask = GameConst.LAYER_GLASS
	_ray.exclude = []
	return ray_pane if _cast(from, to) else 0


## The unbroken glass door between two points that was closed at that moment, or 0.
func glass_door_between(from: Vector3, to: Vector3, tick: float) -> int:
	_ray.collision_mask = GameConst.LAYER_GLASS_DOOR
	_ray.exclude = _open_doors(tick)
	return ray_door if _cast(from, to) else 0


## For looking for floors: everything a player can stand on.
func ray_floor(from: Vector3, to: Vector3) -> bool:
	_ray.collision_mask = GameConst.LAYER_SOLID | GameConst.LAYER_CLIP | GameConst.LAYER_CLIP_LIGHT
	_ray.exclude = []
	return _cast(from, to)


func _cast(from: Vector3, to: Vector3) -> bool:
	_ray.from = from
	_ray.to = to
	var hit := _direct.intersect_ray(_ray)
	ray_door = 0
	ray_pane = 0
	ray_prop = 0
	if hit.is_empty():
		ray_pos = to
		return false
	ray_pos = hit.position
	ray_normal = hit.normal
	ray_body = hit.rid
	ray_part = hit.shape
	ray_door = _door_of.get(ray_body, 0)
	ray_pane = _pane_of.get(ray_body, 0)
	ray_prop = _prop_of.get(ray_body, 0)
	return true


# --- Doors -----------------------------------------------------------------------

func add_door(id: int, xf: Transform3D, width: float, height: float, style: int, keeps_out := -1) -> Door:
	var d := Door.new()
	d.keeps_out = keeps_out
	d.id = id
	d.pos = xf.origin
	d.yaw = xf.basis.get_euler().y
	d.width = width
	d.height = height
	d.style = style
	d.glass = style == MapDoor.Style.GLASS
	var flat := Transform3D(Basis(Vector3.UP, d.yaw), d.pos)
	d.to_local = flat.affine_inverse()
	d.shape = PhysicsServer3D.box_shape_create()
	PhysicsServer3D.shape_set_data(d.shape, Vector3(width * 0.5, height * 0.5, 0.035))
	d.body = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(d.body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_collision_layer(d.body, GameConst.LAYER_GLASS_DOOR if d.glass else GameConst.LAYER_DOOR)
	PhysicsServer3D.body_set_collision_mask(d.body, 0)
	PhysicsServer3D.body_add_shape(d.body, d.shape)
	PhysicsServer3D.body_set_state(d.body, PhysicsServer3D.BODY_STATE_TRANSFORM, flat.translated_local(Vector3(0, height * 0.5, 0)))
	PhysicsServer3D.body_set_space(d.body, _space)
	doors.append(d)
	_door_of[d.body] = id
	return d


func get_door(id: int) -> Door:
	return doors[id - 1] if id > 0 and id <= doors.size() else null


## Call after changing a door.
func doors_changed() -> void:
	_open_tick = -1.0


## Breaks the glass of a glass door, or puts a new one in. The rest of the door stays.
func set_door_glass(d: Door, gone: bool) -> void:
	d.glass_gone = gone and d.glass
	d.glass_damage = 1.0 if d.glass_gone else 0.0
	if d.glass:
		PhysicsServer3D.body_set_collision_layer(d.body, 0 if gone else GameConst.LAYER_GLASS_DOOR)


func _open_doors(tick: float) -> Array[RID]:
	if tick != _open_tick:
		_open_tick = tick
		_open = []
		for d in doors:
			if not d.blocks(tick):
				_open.append(d.body)
	return _open


## Is someone at "pos", moving at "vel", about to walk through this door (or already in it)?
static func at_door(d: Door, pos: Vector3, vel: Vector3) -> bool:
	var p := d.to_local * pos
	if absf(p.y) > 1.4 or absf(p.x) > d.width * 0.5 + 0.3 or absf(p.z) > 1.9:
		return false
	if absf(p.z) < 0.75:
		return true
	var toward := (d.to_local.basis * vel).z * -signf(p.z)
	return toward > 0.6


# --- Windows ----------------------------------------------------------------------

func add_pane(id: int, at: Vector3, yaw: float, width: float, height: float, kind: int) -> Pane:
	var p := Pane.new()
	p.id = id
	p.pos = at
	p.yaw = yaw
	p.width = width
	p.height = height
	p.kind = kind
	var xf := Transform3D(Basis(Vector3.UP, yaw), at)
	p.to_local = xf.affine_inverse()
	p.shape = PhysicsServer3D.box_shape_create()
	PhysicsServer3D.shape_set_data(p.shape, Vector3(width * 0.5, height * 0.5, 0.02))
	p.body = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(p.body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_collision_layer(p.body, GameConst.LAYER_GLASS)
	PhysicsServer3D.body_set_collision_mask(p.body, 0)
	PhysicsServer3D.body_add_shape(p.body, p.shape)
	PhysicsServer3D.body_set_state(p.body, PhysicsServer3D.BODY_STATE_TRANSFORM, xf)
	PhysicsServer3D.body_set_space(p.body, _space)
	panes.append(p)
	_pane_of[p.body] = id
	return p


func get_pane(id: int) -> Pane:
	return panes[id - 1] if id > 0 and id <= panes.size() else null


## Breaks a window, or puts a new one in.
func set_pane(p: Pane, broken: bool) -> void:
	if p.kind != 2 and p.height > 1.25:
		if not broken:
			_holes.erase(p)
		elif not p.broken:
			_holes.append(p)
	p.broken = broken
	p.damage = 1.0 if broken else 0.0
	PhysicsServer3D.body_set_collision_layer(p.body, 0 if broken else GameConst.LAYER_GLASS)


## The broken window right in front of someone at "feet" who wants to go "way", or null.
func window_ahead(feet: Vector3, way: Vector3) -> Pane:
	for p in _holes:
		var q := p.to_local * feet
		if absf(q.z) < 0.95 and absf(q.x) < p.width * 0.5 - 0.15 and q.y > -p.height * 0.5 - 1.3 and q.y < p.height * 0.5:
			var toward := (p.to_local.basis * way).z * -signf(q.z)
			if toward > 0.45 or (absf(q.z) < 0.2 and absf(toward) > 0.45):
				return p
	return null


# --- Everything else that breaks -----------------------------------------------------------

func add_prop(id: int, list: MapProps, i: int) -> Prop:
	var p := Prop.new()
	p.id = id
	p.def = Breakable.kind(list.kind_of(i))
	p.place = list.place_of(i)
	p.to_local = p.place.affine_inverse()
	p.bounds = list.bounds_of(i)
	p.middle = p.place * p.bounds.get_center()
	p.size = p.bounds.size.length() * 0.5
	p.stands_on = list.stands_on(i) + 1
	p.also_on = list.also_on(i) + 1
	var some := list.boxes_of(i)
	for k in range(some.x, some.x + some.y):
		var layer := list.box_layer(k)
		var body := p.clip if layer == GameConst.LAYER_CLIP else (p.parts if layer == GameConst.LAYER_PART else p.body)
		if not body.is_valid():
			body = PhysicsServer3D.body_create()
			PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
			PhysicsServer3D.body_set_collision_mask(body, 0)
			match layer:
				GameConst.LAYER_CLIP: p.clip = body
				GameConst.LAYER_PART: p.parts = body
				_: p.body = body
			if layer != GameConst.LAYER_CLIP:
				_prop_of[body] = id
		var shape := PhysicsServer3D.box_shape_create()
		PhysicsServer3D.shape_set_data(shape, list.box_half(k))
		p.shapes.append(shape)
		var at := list.box_transform(k)
		PhysicsServer3D.body_add_shape(body, shape, at)
		if layer == GameConst.LAYER_PART:
			p.part_boxes.append(at.affine_inverse())
			p.part_halves.append(list.box_half(k))
		elif layer != GameConst.LAYER_CLIP:
			p.boxes.append(at.affine_inverse())
			p.halves.append(list.box_half(k))
	_set_layers(p)
	for body in [p.body, p.clip, p.parts]:
		if body.is_valid():
			PhysicsServer3D.body_set_space(body, _space)
	props.append(p)
	if p.def.bouncy:
		_bouncy.append(p)
	for x in range(floori((p.middle.x - p.size) / SQUARE), floori((p.middle.x + p.size) / SQUARE) + 1):
		for z in range(floori((p.middle.z - p.size) / SQUARE), floori((p.middle.z + p.size) / SQUARE) + 1):
			_props_in.get_or_add(Vector2i(x, z), []).append(p)
	return p


## Everything that still stands and may be within "reach" of a spot, seen from above. A big map has more than a thousand of
## these things, so nobody should look through all of them.
func props_near(at: Vector3, reach: float) -> Array[Prop]:
	var out: Array[Prop] = []
	_questions += 1
	for x in range(floori((at.x - reach) / SQUARE), floori((at.x + reach) / SQUARE) + 1):
		for z in range(floori((at.z - reach) / SQUARE), floori((at.z + reach) / SQUARE) + 1):
			var some: Variant = _props_in.get(Vector2i(x, z))
			if some == null:
				continue
			for p: Prop in some:
				if p._asked != _questions:
					p._asked = _questions
					if not p.broken and absf(p.middle.x - at.x) <= reach + p.size and absf(p.middle.z - at.z) <= reach + p.size:
						out.append(p)
	return out


## Everything of it that a bullet can hit.
static func bodies_of(p: Prop) -> Array[RID]:
	var out: Array[RID] = []
	for body in [p.body, p.parts]:
		if body.is_valid():
			out.append(body)
	return out


func get_prop(id: int) -> Prop:
	return props[id - 1] if id > 0 and id <= props.size() else null


## Takes something away, or puts it back like new.
func set_prop(p: Prop, broken: bool, tick := 0) -> void:
	p.damage = 1.0 if broken else 0.0
	if broken == p.broken:
		return
	p.broken = broken
	p.broken_at = tick
	p.broken_by = 0
	_fading.erase(p)
	if broken and tick > 0:
		_fading.append(p)
	_set_layers(p)


## Where something that lay on a thing ends up now that the thing is gone. All else stays where it is.
func sunk(p: Prop, at: Vector3) -> Vector3:
	var q := p.to_local * at
	var low := p.bounds.position
	var high := p.bounds.end
	if q.x < low.x - 0.1 or q.x > high.x + 0.1 or q.z < low.z - 0.1 or q.z > high.z + 0.1 or q.y < low.y + 0.1 or q.y > high.y + 0.1:
		return at
	return ray_pos if ray_floor(at + Vector3(0.0, 0.1, 0.0), at - Vector3(0.0, 9.0, 0.0)) else at


func _set_layers(p: Prop) -> void:
	var gone := GameConst.LAYER_GONE if p in _fading else 0
	if p.body.is_valid():
		PhysicsServer3D.body_set_collision_layer(p.body, gone if p.broken else (GameConst.LAYER_LIGHT if p.def.light else GameConst.LAYER_WORLD))
	if p.parts.is_valid():
		PhysicsServer3D.body_set_collision_layer(p.parts, gone if p.broken else GameConst.LAYER_PART)
	if p.clip.is_valid():
		PhysicsServer3D.body_set_collision_layer(p.clip, 0 if p.broken else (GameConst.LAYER_CLIP_LIGHT if p.def.light else GameConst.LAYER_CLIP) | (GameConst.LAYER_MESH if p.def.sheer else 0))
