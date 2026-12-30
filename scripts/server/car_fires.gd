class_name CarFires
extends RefCounted
## The server's side of the parked cars, the truck and the bus: what hurts them, when they catch fire, burn and blow
## up, and telling everybody. A burning or exploding one is nobody's: it hurts everybody alike, and nobody gets
## a kill for it. What's left of one is a low pile of rubble, see GameMap.set_wreck.

const HEALTH: Array[float] = [2000.0, 2000.0, 2400.0, 2400.0, 3400.0, 4800.0, 3800.0, 4800.0, 3600.0] ## for each kind, in damage of a gun
const BLASTS := 3.0 ## explosions count this much against them
const SMOKES := 0.5 ## below this part of their health they smoke
const BURN_TICKS := 40 * GameConst.TICK_RATE ## burning...
const FLARE_TICKS := 5 * GameConst.TICK_RATE ## ...then flaring up, and then they blow up
const RADIUS: Array[float] = [9.75, 9.75, 10.5, 10.5, 12.0, 12.75, 12.0, 12.75, 12.0] ## of their explosion, in meters
const POWER := 285.0 ## damage right next to it
const CHAIN := 0.45 ## how much of BLASTS another one's explosion counts, so that they rarely set each other off
const PUSH := 11.0
const SCORCH := 5 ## damage, twice a second, to somebody right against a burning one
const TOUCH := 0.55 ## meters
const EVERY := 30 ## ticks between those
const RAM := 250.0 ## Bob running into one

class Car:
	var health := 0.0
	var state := Protocol.CarState.WHOLE
	var since := 0 ## the tick its state began

var cars: Array[Car] = []
var exploded := 0 ## in this match, for tests and the log
var set_off := 0 ## and how many of those explosions set another one on fire
var burning := 0 ## how many are on fire right now

var _server: GameServer
var _data: MapVehicles
var _changed: Array[int] = []


func setup(server: GameServer, data: MapVehicles) -> void:
	_server = server
	_data = data
	cars.clear()
	if data != null:
		for i in data.count():
			var c := Car.new()
			c.health = full(i)
			cars.append(c)


func full(i: int) -> float:
	return HEALTH[_data.kinds[i]]


## A new match: all as good as new.
func reset() -> void:
	for i in cars.size():
		var c := cars[i]
		c.health = full(i)
		c.state = Protocol.CarState.WHOLE
		c.since = 0
		_data_changed(i)
	exploded = 0
	set_off = 0
	burning = 0
	_changed.clear()


## Bullets, bats and everything else that hits one of them. "amount" is the damage.
func hurt(i: int, amount: float) -> void:
	if i < 0 or i >= cars.size() or amount <= 0.0 or _server.phase != Protocol.Phase.PLAYING:
		return
	var c := cars[i]
	if c.state >= Protocol.CarState.BURNING:
		return
	c.health -= amount
	if c.health <= 0.0:
		c.health = 0.0
		_become(i, Protocol.CarState.BURNING)
	elif c.state == Protocol.CarState.WHOLE and c.health < full(i) * SMOKES:
		_become(i, Protocol.CarState.SMOKING)


## An explosion: the closer, the more it does. Something solid in between shields, like for people.
## "spared" is the one that just blew up itself.
func blast(center: Vector3, radius: float, power: float, spared := -1) -> void:
	for i in cars.size():
		if i == spared or cars[i].state >= Protocol.CarState.BURNING:
			continue
		var far := _data.distance(i, center)
		if far >= radius or not _reaches(center, i):
			continue
		hurt(i, power * BLASTS * (1.0 - 0.7 * far / radius) * (CHAIN if spared >= 0 else 1.0))


## Burning floor under them does them in too.
func burn(z: GameServer.Blaze, seconds: float) -> void:
	for i in cars.size():
		if cars[i].state >= Protocol.CarState.BURNING or _data.distance(i, z.middle) > 4.0:
			continue
		for spot in z.spots:
			if _data.distance(i, spot + Vector3.UP * 0.2) < 0.3:
				hurt(i, z.def.damage * 2.0 * seconds)
				break


## Can the blast see one of its corners or its middle? Its own boxes don't count.
func _reaches(center: Vector3, i: int) -> bool:
	var xf := _data.place(i)
	var box := _data.room(i)
	var middle := _data.middle(i)
	var near := xf * (xf.affine_inverse() * center).clamp(box.position, box.end)
	for point: Vector3 in [near.lerp(middle, 0.1) + Vector3.UP * 0.1, middle + Vector3.UP * 0.7, near + Vector3.UP * 0.9]:
		if not _server.world.ray_fixed(center + Vector3.UP * 0.4, point) or _server.map.vehicle_at(_server.world.ray_body, _server.world.ray_part) == i:
			return true
	return false


func update() -> void:
	var now := _server.tick
	for i in cars.size():
		var c := cars[i]
		if c.state == Protocol.CarState.BURNING and now - c.since >= BURN_TICKS:
			_become(i, Protocol.CarState.FLARING)
		elif c.state == Protocol.CarState.FLARING and now - c.since >= FLARE_TICKS:
			_blow_up(i)
	if now % EVERY == 0 and _server.phase == Protocol.Phase.PLAYING:
		_scorch()
	tell()


func _blow_up(i: int) -> void:
	_become(i, Protocol.CarState.WRECK)
	exploded += 1
	tell()
	var radius := RADIUS[_data.kinds[i]]
	_server.vehicle_blows_up(_data.middle(i), radius, POWER, PUSH)
	var before := burning
	blast(_data.middle(i), radius, POWER, i)
	if burning > before:
		set_off += 1


## Right against a burning one it's hot, for anybody.
func _scorch() -> void:
	for i in cars.size():
		var c := cars[i]
		if c.state != Protocol.CarState.BURNING and c.state != Protocol.CarState.FLARING:
			continue
		var middle := _data.middle(i)
		for o: GameServer.Player in _server.players.values():
			if o.alive and _data.distance(i, o.state.pos + Vector3.UP * 0.6) <= TOUCH:
				_server.scorch(o, SCORCH, middle)


func _become(i: int, state: Protocol.CarState) -> void:
	var c := cars[i]
	c.state = state
	c.since = _server.tick
	_data_changed(i)
	_count()
	if not i in _changed:
		_changed.append(i)


## A wreck is lower than the car was, for whoever walks and shoots here.
func _data_changed(i: int) -> void:
	var was := _server.map.is_wreck(i)
	var now := cars[i].state == Protocol.CarState.WRECK
	if was != now:
		_server.map.set_wreck(i, now)
		if now:
			_server.sink_onto_wreck(i)
			if i < _data.panes.size():
				for id in _data.panes[i]:
					_server.shatter(id, _data.middle(i))


func _count() -> void:
	burning = 0
	for c in cars:
		if c.state == Protocol.CarState.BURNING or c.state == Protocol.CarState.FLARING:
			burning += 1


# --- Telling the players ------------------------------------------------------------------------


## What changed since the last time.
func tell() -> void:
	if _changed.is_empty():
		return
	_server._broadcast(GameConst.CH_EVENTS, _message(_changed, false))
	_changed.clear()


## All that aren't like new, for somebody who just joined, or for everybody after a new match.
func everything() -> StreamPeerBuffer:
	var list: Array[int] = []
	for i in cars.size():
		if cars[i].state != Protocol.CarState.WHOLE:
			list.append(i)
	return _message(list, true)


func _message(list: Array[int], whole: bool) -> StreamPeerBuffer:
	var b := Wire.message(Protocol.S.VEHICLES)
	b.put_u8(1 if whole else 0) # 1: every other one is like new
	b.put_u8(list.size())
	for i in list:
		b.put_u8(i)
		b.put_u8(cars[i].state)
		b.put_u32(cars[i].since)
	return b


# --- For the next host --------------------------------------------------------------------------


## Six bytes for each one that's hurt: which, state, damage and ticks in that state.
func save() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	for i in cars.size():
		var c := cars[i]
		if c.state == Protocol.CarState.WHOLE and c.health >= full(i):
			continue
		b.put_u8(i)
		b.put_u8(c.state)
		b.put_u16(clampi(ceili(full(i) - c.health), 0, 65535)) # rounded up, so that nothing gets repaired
		b.put_u16(clampi(_server.tick - c.since, 0, 65535) if c.state >= Protocol.CarState.BURNING else 0)
	return b.data_array


func take_over(raw: PackedByteArray) -> void:
	reset()
	var b := Wire.reader(raw)
	while b.get_available_bytes() >= 6:
		var i := b.get_u8()
		var state := b.get_u8()
		var damage := b.get_u16()
		var age := b.get_u16()
		if i >= cars.size() or state > Protocol.CarState.WRECK:
			continue
		var c := cars[i]
		c.health = maxf(full(i) - damage, 0.0)
		c.state = state as Protocol.CarState
		c.since = _server.tick - age
		_data_changed(i)
		_changed.append(i)
	_count()
