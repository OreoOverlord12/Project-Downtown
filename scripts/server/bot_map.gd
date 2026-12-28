class_name BotMap
extends RefCounted
## What bots know about a map: a list of places worth checking, spread over every street, alley,
## room and upper floor. Worked out from the walkable area while the match starts, a little every
## tick, so changed or brand new maps need no extra setup.

class Spot:
	var pos := Vector3.ZERO
	var inside := false
	var view := 0.0 ## how far you can see from here, in the best direction
	var view_yaw := 0.0
	var ahead: Array[float] = [0.0, 0.0] ## for each team: 0 = our house, 1 = theirs
	var side: Array[float] = [0.0, 0.0] ## for each team: -1 = far left edge, 1 = far right
	var checked: Array[int] = [-9999, -9999] ## when somebody of each team last had a look

## A place where one can get across the water.
class Crossing:
	var pos := Vector3.ZERO
	var wet := false
	var bridge: SimWorld.Prop ## for those that can break
	var trouble: Array[float] = [0.0, 0.0] ## for each team: how badly it went there lately
	var noted: Array[int] = [0, 0] ## and when that was written down
	var used: Array[int] = [0, 0] ## how often somebody picked it, for tests

## Somebody shoots at a team from up there, again and again.
class Nest:
	var team := 0 ## that has the trouble
	var pos := Vector3.ZERO
	var hits := 0
	var until := 0

const COOL := 1800.0 ## ticks until half of the trouble at a crossing is forgotten
const TROUBLE := 13.0 ## meters around a crossing that count as being there
const DETOUR := 22.0 ## so many meters more are as bad as somebody getting killed there a moment ago
const NEST_TIME := 1500 ## ticks
const HUNTERS := 2 ## so many at most go after one of those
const INSIDE_GAP := 4.2 ## how close together places are, in rooms and outside
const OUTSIDE_GAP := 8.0
const TRIES := 0.32 ## per square meter that people can walk on
const SQUARE := 11.0 ## meters; nothing here looks further than this, so nine squares are always enough
const SLICES := 20

var spots: Array[Spot] = []
var crossings: Array[Crossing] = []
var nests: Array[Nest] = []
var _creek := PackedVector2Array()
var _by: Dictionary[Vector2i, Array] = {} ## the same, by where they are on the ground
var _across_map: Array[Array] = [] ## and by how far it is from red's house to there
var _tries := 0
var _nav: BotNav
var _world: SimWorld
var _homes: Array[Vector3] = []
var _closed: Array[Vector3] = [] ## the middle of every house that only one team can enter
var _way := Vector3.RIGHT
var _across := Vector3.FORWARD
var _length := 1.0
var _widest := 1.0
var _tried := 0


func setup(map: GameMap, nav: BotNav, world: SimWorld) -> void:
	_nav = nav
	_world = world
	for team in 2:
		var middle := Vector3.ZERO
		var list := map.get_spawns(team)
		for t in list:
			middle += t.origin / list.size()
		_homes.append(middle)
		for spots_there: Array in map.get_homes(team):
			var center := Vector3.ZERO
			for t: Transform3D in spots_there:
				center += t.origin / spots_there.size()
			_closed.append(center)
	_way = _homes[1] - _homes[0]
	_way.y = 0.0
	_length = maxf(_way.length(), 1.0)
	_way /= _length
	_across = _way.cross(Vector3.UP)
	_widest = nav.reach(_homes[0], _across)
	_tries = roundi(nav.walkable() * TRIES)
	for i in SLICES:
		_across_map.append([])
	_creek = map.creek
	for at in map.crossings:
		var c := Crossing.new()
		c.pos = at
		c.wet = at.y < map.water
		for p in world.props:
			if p.def.bridge and Vector2(p.middle.x - at.x, p.middle.z - at.z).length() < 1.5:
				c.bridge = p
		crossings.append(c)


func is_done() -> bool:
	return _tried >= _tries


## Goes on finding places for a moment. Bots can start as soon as there are some.
func work(microseconds: int) -> void:
	if _homes.is_empty() or not _nav.is_ready():
		return
	var until := Time.get_ticks_usec() + microseconds
	while _tried < _tries and Time.get_ticks_usec() < until:
		_try(_nav.random_point(_tried & 1))
		_tried += 1


func _try(p: Vector3) -> void:
	for house in _closed:
		if p.distance_to(house) < 9.0:
			return # too close to where people start
	for team in 2:
		if _nav.ground(team, p) == Vector3.INF:
			return # out of bounds for this team
	var near: Array[Spot] = []
	for s: Spot in around(p):
		var far := s.pos.distance_squared_to(p)
		if far < 4.8:
			return
		if far < OUTSIDE_GAP * OUTSIDE_GAP:
			near.append(s)
	var inside := _world.ray_world(p + Vector3(0, 1.0, 0), p + Vector3(0, 12.0, 0))
	var gap := INSIDE_GAP if inside else OUTSIDE_GAP
	for s in near:
		if s.pos.distance_to(p) < gap and not _world.ray_world(s.pos + Vector3(0, 1.3, 0), p + Vector3(0, 1.3, 0)):
			return # we already have one here, in the same room
	var s := Spot.new()
	s.pos = p
	s.inside = inside
	var from := p - _homes[0]
	s.ahead[0] = clampf(from.dot(_way) / _length, 0.0, 1.0)
	s.ahead[1] = 1.0 - s.ahead[0]
	s.side[0] = clampf(from.dot(_across) / _widest, -1.0, 1.0)
	s.side[1] = -s.side[0]
	var eye := p + Vector3(0, 1.5, 0)
	for k in 24:
		var yaw := TAU * k / 24.0
		_world.ray_sight(eye, eye + Vector3(-sin(yaw), 0, -cos(yaw)) * 70.0, 0.0)
		var far := eye.distance_to(_world.ray_pos)
		if far > s.view:
			s.view = far
			s.view_yaw = yaw
	spots.append(s)
	var square := Vector2i(floori(p.x / SQUARE), floori(p.z / SQUARE))
	if not _by.has(square):
		_by[square] = []
	_by[square].append(s)
	_across_map[mini(int(s.ahead[0] * SLICES), SLICES - 1)].append(s)


## All places within SQUARE meters, and some more.
func around(at: Vector3) -> Array:
	var out := []
	var middle := Vector2i(floori(at.x / SQUARE), floori(at.z / SQUARE))
	for x in range(-1, 2):
		for z in range(-1, 2):
			var some: Variant = _by.get(middle + Vector2i(x, z))
			if some != null:
				out.append_array(some)
	return out


## All places about "t" of the way across the map, from that team's house.
func at_line(team: int, t: float) -> Array:
	var out := []
	var from := t if team == 0 else 1.0 - t
	for i in range(maxi(int((from - 0.14) * SLICES), 0), mini(int((from + 0.14) * SLICES), SLICES - 1) + 1):
		out.append_array(_across_map[i])
	return out


## How far somebody has come: 0 at their own house, 1 at the other one.
func progress(team: int, at: Vector3) -> float:
	var t := clampf((at - _homes[0]).dot(_way) / _length, 0.0, 1.0)
	return t if team == 0 else 1.0 - t


# --- The creek, and people who shoot from upstairs ------------------------------------------------


## Which side of the creek that is: -1 or 1, or 0 on a map without one.
func bank(p: Vector3) -> int:
	var at := Vector2(p.x, p.z)
	var best := INF
	var side := 0
	for i in _creek.size() - 1:
		var far := Geometry2D.get_closest_point_to_segment(at, _creek[i], _creek[i + 1]).distance_squared_to(at)
		if far < best:
			best = far
			side = 1 if (_creek[i + 1] - _creek[i]).cross(at - _creek[i]) > 0.0 else -1
	return side


## Somebody of that team got shot. If that was at a crossing, the others will think twice.
func note_trouble(team: int, at: Vector3, much: float, tick: int) -> void:
	for c in crossings:
		if Vector2(c.pos.x - at.x, c.pos.z - at.z).length_squared() < TROUBLE * TROUBLE:
			c.trouble[team] = minf(trouble_at(c, team, tick) + much, 4.0)
			c.noted[team] = tick


static func trouble_at(c: Crossing, team: int, tick: int) -> float:
	return c.trouble[team] * pow(0.5, (tick - c.noted[team]) / COOL)


## The best place to get to the other side: not too far out of the way, and rather not where it just went wrong.
func pick_crossing(team: int, from: Vector3, to: Vector3, tick: int, rng: RandomNumberGenerator) -> Crossing:
	var best: Crossing = null
	var best_score := -INF
	for c in crossings:
		if c.bridge != null and c.bridge.broken:
			continue
		var score := rng.randf() * 0.9 - (from.distance_to(c.pos) + c.pos.distance_to(to)) / DETOUR - trouble_at(c, team, tick) - (0.4 if c.wet else 0.0)
		if score > best_score:
			best_score = score
			best = c
	if best != null:
		best.used[team] += 1
	return best


## A new match.
func forget() -> void:
	nests.clear()
	for c in crossings:
		c.trouble.assign([0.0, 0.0])


## Somebody of that team was shot at from up there.
func note_nest(team: int, at: Vector3, tick: int) -> void:
	for n in nests:
		if n.team == team and n.pos.distance_squared_to(at) < 36.0:
			n.pos = at
			n.hits += 1
			n.until = tick + NEST_TIME
			return
	var n := Nest.new()
	n.team = team
	n.pos = at
	n.hits = 1
	n.until = tick + NEST_TIME
	nests.append(n)


## The closest one worth going after, or null. "busy" says how many are on their way there already.
func nest_near(team: int, at: Vector3, tick: int, busy: Callable) -> Nest:
	var best: Nest = null
	var best_far := 55.0
	for i in range(nests.size() - 1, -1, -1):
		var n := nests[i]
		if tick > n.until:
			nests.remove_at(i)
		elif n.team == team and n.hits >= 3:
			var far := n.pos.distance_to(at)
			if far < best_far and busy.call(n) < HUNTERS:
				best_far = far
				best = n
	return best


## Somebody walked by: that part of the map is known to be clear for now.
func look_around(team: int, at: Vector3, tick: int) -> void:
	for s: Spot in around(at):
		if absf(s.pos.y - at.y) < 1.6 and s.pos.distance_squared_to(at) < (10.0 if s.inside else 26.0):
			s.checked[team] = tick
