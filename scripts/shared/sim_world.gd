class_name SimWorld
extends RefCounted
## Collision questions the game rules ask: "can this player move here?" and "what does
## this bullet hit?". The server and each player's game have one of these each.

enum Hull { STAND, CROUCH, CAR }

const CAR_RADIUS := 0.2
const MARGIN := 0.004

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
var ray_body := RID()
var ray_part := 0 ## which box of that body

var doors: Array[Door] = []
var panes: Array[Pane] = []
var bushes: Array[Transform3D] = [] ## see GameMap.get_bushes, turned around: from the world into the box
var _holes: Array[Pane] = [] ## broken windows big enough to get through
var _door_of: Dictionary[RID, int] = {}
var _pane_of: Dictionary[RID, int] = {}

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
				PhysicsServer3D.body_set_collision_mask(body, GameConst.LAYER_WORLD | GameConst.LAYER_CLIP | GameConst.LAYER_NO_TEAM[team] | glass)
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
	for r in _bodies:
		PhysicsServer3D.free_rid(r)
	for r in _shapes:
		PhysicsServer3D.free_rid(r)
	_bodies.clear()
	_shapes.clear()


## Which body the next sweeps are for: someone standing, crouching, or a toy car. Bob's charge
## goes straight through glass.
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
	_ray.collision_mask = GameConst.LAYER_WORLD | GameConst.LAYER_DOOR | GameConst.LAYER_GLASS | GameConst.LAYER_GLASS_DOOR
	_ray.exclude = _open_doors(tick)
	return _cast(from, to)


## Can someone at "from" see "to"? Glass doesn't block the view.
func ray_sight(from: Vector3, to: Vector3, tick: float) -> bool:
	_ray.collision_mask = GameConst.LAYER_WORLD | GameConst.LAYER_DOOR
	_ray.exclude = _open_doors(tick)
	return _cast(from, to)


func in_bush(p: Vector3) -> bool:
	for b in bushes:
		var q := b * p
		if absf(q.x) < 1.0 and absf(q.y) < 1.0 and absf(q.z) < 1.0:
			return true
	return false


## A bullet from someone standing in a doorway: doors don't matter.
func ray_past_doors(from: Vector3, to: Vector3) -> bool:
	_ray.collision_mask = GameConst.LAYER_WORLD | GameConst.LAYER_GLASS
	_ray.exclude = []
	return _cast(from, to)


## Same, but only solid parts of the map count.
func ray_world(from: Vector3, to: Vector3) -> bool:
	_ray.collision_mask = GameConst.LAYER_WORLD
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
	_ray.collision_mask = GameConst.LAYER_WORLD | GameConst.LAYER_CLIP
	return _cast(from, to)


func _cast(from: Vector3, to: Vector3) -> bool:
	_ray.from = from
	_ray.to = to
	var hit := _direct.intersect_ray(_ray)
	ray_door = 0
	ray_pane = 0
	if hit.is_empty():
		ray_pos = to
		return false
	ray_pos = hit.position
	ray_normal = hit.normal
	ray_body = hit.rid
	ray_part = hit.shape
	ray_door = _door_of.get(ray_body, 0)
	ray_pane = _pane_of.get(ray_body, 0)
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
