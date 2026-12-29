class_name HomePicker
extends RefCounted
## Decides which of a team's houses somebody starts from: the one with the least danger around
## it. The main house still wins when it's about as safe as the others, unless the map says they are all alike.
##
## What makes a house dangerous: enemies close to it, enemies who can see its doors (snipers
## from much further away), an enemy RC car, and teammates who just died next to it.

class Home:
	var spots: Array[Transform3D] = []
	var middle := Vector3.ZERO
	var exits: Array[Vector3] = [] ## just outside its doors, at chest height

class Loss:
	var team := 0
	var pos := Vector3.ZERO
	var tick := 0

const CLOSE := 26.0 ## enemies further away than this are only dangerous if they see a door
const CAR_CLOSE := 22.0
const REMEMBER := 600 ## for how many ticks a death next to a house counts
const MAIN_LEAD := 0.35 ## with only this much more danger, the main house is still fine

var _server: GameServer
var _homes: Array[Array] = [[], []]
var _losses: Array[Loss] = []


func setup(server: GameServer) -> void:
	_server = server
	for team in 2:
		for spots: Array in server.map.get_homes(team):
			if spots.is_empty():
				continue
			var h := Home.new()
			h.spots.assign(spots)
			for t in h.spots:
				h.middle += t.origin / h.spots.size()
			_homes[team].append(h)
	for d in server.map.get_doors():
		if d.keeps_out < 0:
			continue
		var best: Home = null
		for h: Home in _homes[GameConst.other_team(d.keeps_out)]:
			if best == null or h.middle.distance_to(d.global_position) < best.middle.distance_to(d.global_position):
				best = h
		if best != null and d.global_position.y < best.middle.y + 1.5: # not the balcony
			var out := d.global_basis.z
			if out.dot(d.global_position - best.middle) < 0.0:
				out = -out
			best.exits.append(d.global_position + out * 1.3 + Vector3(0, 1.3, 0))


## The spots in the house where somebody of this team should start right now.
## "wanted" is the house they have picked themselves, from 1, or 0.
func pick(team: int, wanted := 0) -> Array[Transform3D]:
	var none: Array[Transform3D] = []
	var homes := _homes[team]
	if homes.is_empty():
		return none
	if wanted > 0 and wanted <= homes.size():
		return (homes[wanted - 1] as Home).spots
	if _server.map.homes_alike:
		var safe: Array[Home] = []
		for h: Home in homes:
			if danger(h, team) <= MAIN_LEAD:
				safe.append(h)
		if not safe.is_empty():
			return safe[randi() % safe.size()].spots
	var best: Home = homes[0]
	var least := danger(best, team)
	if homes.size() == 1 or least <= MAIN_LEAD:
		return best.spots
	least -= MAIN_LEAD
	# When the others are just as safe as each other, take turns at random.
	var first := randi()
	for i in homes.size() - 1:
		var other: Home = homes[1 + (first + i) % (homes.size() - 1)]
		var much := danger(other, team)
		if much < least:
			least = much
			best = other
	return best.spots


func danger(h: Home, team: int) -> float:
	var sum := 0.0
	for o: GameServer.Player in _server.players.values():
		if o.team == team or o.decoy_of != 0:
			continue
		if o.alive:
			sum += clampf(1.0 - _gap(h, o.state.pos) / CLOSE, 0.0, 1.0) + 0.8 * _sees(h, o)
		if o.state.car_on:
			sum += 0.9 * clampf(1.0 - _gap(h, o.state.car_pos) / CAR_CLOSE, 0.0, 1.0)
	for l in _losses:
		if l.team == team:
			var left := 1.0 - float(_server.tick - l.tick) / REMEMBER
			sum += 0.7 * clampf(left, 0.0, 1.0) * clampf(1.5 - _gap(h, l.pos) / 8.0, 0.0, 1.0)
	return sum


## Somebody died. For the next few seconds nobody of their team should start right there.
func note_loss(team: int, at: Vector3) -> void:
	while not _losses.is_empty() and _server.tick - _losses[0].tick > REMEMBER:
		_losses.pop_front()
	var l := Loss.new()
	l.team = team
	l.pos = at
	l.tick = _server.tick
	_losses.append(l)


func forget() -> void:
	_losses.clear()


## How far it is to the closest door of the house, or to its walls.
func _gap(h: Home, at: Vector3) -> float:
	var least := maxf(h.middle.distance_to(at) - 5.0, 0.0)
	for e in h.exits:
		least = minf(least, Vector2(e.x - at.x, e.z - at.z).length())
	return least


## 0 = can't see any of the doors, 1 = has one right in front of them. Snipers stay dangerous
## from far away.
func _sees(h: Home, o: GameServer.Player) -> float:
	var sniper: bool = _server.defs[o.class_index].primary.scope
	var reach := 80.0 if sniper else 45.0
	var eye := o.state.eye()
	var most := 0.0
	for e in h.exits:
		var far := eye.distance_to(e)
		if far < reach and not _server.world.ray_sight(eye, e, _server.tick):
			most = maxf(most, 1.0 - (0.5 if sniper else 0.8) * far / reach)
	return most
