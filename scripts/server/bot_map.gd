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

const INSIDE_GAP := 4.2 ## how close together places are, in rooms and outside
const OUTSIDE_GAP := 8.0
const TRIES := 2200

var spots: Array[Spot] = []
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


func is_done() -> bool:
	return _tried >= TRIES


## Goes on finding places for a moment. Bots can start as soon as there are some.
func work(microseconds: int) -> void:
	if _homes.is_empty() or not _nav.is_ready():
		return
	var until := Time.get_ticks_usec() + microseconds
	while _tried < TRIES and Time.get_ticks_usec() < until:
		_try(_nav.random_point(_tried & 1))
		_tried += 1


func _try(p: Vector3) -> void:
	for house in _closed:
		if p.distance_to(house) < 9.0:
			return # too close to where people start
	for team in 2:
		if _nav.closest(team, p).distance_squared_to(p) > 0.4:
			return # out of bounds for this team
	var near: Array[Spot] = []
	for s in spots:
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


## How far somebody has come: 0 at their own house, 1 at the other one.
func progress(team: int, at: Vector3) -> float:
	var t := clampf((at - _homes[0]).dot(_way) / _length, 0.0, 1.0)
	return t if team == 0 else 1.0 - t


## Somebody walked by: that part of the map is known to be clear for now.
func look_around(team: int, at: Vector3, tick: int) -> void:
	for s in spots:
		if absf(s.pos.y - at.y) < 1.6 and s.pos.distance_squared_to(at) < (10.0 if s.inside else 26.0):
			s.checked[team] = tick
