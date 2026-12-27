class_name Wreckage
extends RefCounted
## The server's side of everything that breaks, except for doors and windows: who hits what how hard,
## what goes down along with it, and telling everybody. What a thing can take is in Breakable.

const MOST_IN_MESSAGE := 90
const CORNERS: Array[Vector3] = [Vector3(0, 0.9, 0), Vector3(-1, 0.5, -1), Vector3(1, 0.5, 1), Vector3(-1, 0.5, 1), Vector3(1, 0.5, -1), Vector3(-1, -0.5, -1), Vector3(1, -0.5, 1), Vector3(-1, -0.5, 1), Vector3(1, -0.5, -1)]

var broken_by_group: Dictionary[String, int] = {} ## of this match, for tests and the log
var damage_done := 0.0

var _server: GameServer
var _world: SimWorld
## What changed since the last message: thing -> [direction it was hit in, how hard]
var _news: Dictionary[int, Array] = {}


func setup(server: GameServer) -> void:
	_server = server
	_world = server.world


## Somebody hit a thing. "amount" is the damage of the gun, blast or swing. True if that broke it.
func hit(p: SimWorld.Prop, amount: float, cause: Breakable.Cause, dir: Vector3, by: GameServer.Player) -> bool:
	if p == null or p.broken or amount <= 0.0 or _server.phase != Protocol.Phase.PLAYING:
		return false
	var before := Breakable.stage(p.damage)
	var more: float = amount * Breakable.HARM[p.def.stuff][cause] / p.def.health
	p.damage += more
	damage_done += more * p.def.health
	var force := clampf(amount / 150.0, 0.0, 1.0) if cause != Breakable.Cause.BULLET else clampf(amount / 400.0, 0.05, 0.5)
	if p.damage > 0.9999:
		_break(p, dir, force, by.id if by != null else 0)
		return true
	if Breakable.stage(p.damage) != before:
		_news[p.id] = [dir, force]
	return false


func _break(p: SimWorld.Prop, dir: Vector3, force: float, by: int) -> void:
	_world.set_prop(p, true, _server.tick)
	p.broken_by = by
	_news[p.id] = [dir, force]
	broken_by_group[p.def.group] = broken_by_group.get(p.def.group, 0) + 1
	# Nothing keeps hanging in the air.
	for id in p.carries:
		var above := _world.get_prop(id)
		if not above.broken:
			_break(above, dir, force * 0.5, by)
	for m in _server.mines:
		if m.trips_at == 0 and p.distance_to(Claymore.middle(m.at)) < 0.2:
			m.trips_at = _server.tick + 3
	loosen(_server.grenades, p)
	for drop in _server.drops:
		drop.pos = _world.sunk(p, drop.pos)
	for z in _server.blazes:
		for i in z.spots.size():
			z.spots[i] = _world.sunk(p, z.spots[i])
	_server.nav.open_up(p)


## Grenades that lay on it, or against it, fall down.
static func loosen(grenades: Array[Grenade], p: SimWorld.Prop) -> void:
	for g in grenades:
		if g.resting and not g.burst and p.distance_to(g.pos) < 0.25:
			g.resting = false


func bullet(id: int, amount: float, dir: Vector3, by: GameServer.Player) -> void:
	hit(_world.get_prop(id), amount, Breakable.Cause.BULLET, dir, by)


## An explosion. Walls protect what's behind them. Other things that break don't: they fly around too.
## So it makes no difference which of them goes first.
func blast(center: Vector3, radius: float, power: float, by: GameServer.Player) -> void:
	for p in _world.props:
		if p.broken or absf(p.middle.x - center.x) > radius + p.size or absf(p.middle.z - center.z) > radius + p.size:
			continue
		var far := p.distance_to(center)
		if far >= radius or _hidden(center, p):
			continue
		hit(p, power * (1.0 - 0.7 * far / radius), Breakable.Cause.BLAST, p.middle - center, by)


## Is there a wall between the explosion and every part of this thing? Most of the time the first look
## already tells. The corners are for things that only stick out a bit.
func _hidden(from: Vector3, p: SimWorld.Prop) -> bool:
	var near := p.place * (p.to_local * from).clamp(p.bounds.position, p.bounds.end)
	if not _world.ray_fixed(from, near.lerp(p.middle, 0.15)) or not _world.ray_fixed(from, p.middle):
		return false
	var half := p.bounds.size * 0.4
	for at: Vector3 in CORNERS:
		if not _world.ray_fixed(from, p.place * (p.bounds.get_center() + half * at)):
			return false
	return true


## The same for a door or window. Only the side that faces the explosion counts: the frame
## around it isn't in the way.
func hides(from: Vector3, to_local: Transform3D, width: float, height: float, low: float) -> bool:
	var place := to_local.affine_inverse()
	var side := signf((to_local * from).z) * 0.14
	for at: Vector2 in [Vector2(0.0, 0.5), Vector2(-0.4, 0.5), Vector2(0.4, 0.5), Vector2(0.0, 0.9), Vector2(0.0, 0.1)]:
		if not _world.ray_fixed(from, place * Vector3(at.x * width, low + at.y * height, side)):
			return false
	return true


## Bob runs through light things, and dents what stops him.
func charge(s: PlayerState, ahead: Vector3, by: GameServer.Player) -> void:
	for p in _world.props:
		if not p.broken and p.def.light and absf(p.middle.x - s.pos.x) < p.size + 1.0 and absf(p.middle.z - s.pos.z) < p.size + 1.0 \
				and (p.touches(s.pos, GameConst.HULL_RADIUS) or p.touches(s.pos + ahead * 0.35, GameConst.HULL_RADIUS * 0.6)):
			hit(p, 100000.0, Breakable.Cause.CHARGE, ahead, by)


func crash(s: PlayerState, ahead: Vector3, power: float, by: GameServer.Player) -> void:
	var from := s.pos + Vector3(0.0, 0.7, 0.0)
	if _world.ray_world(from, from + ahead * 1.2) and _world.ray_prop != 0:
		hit(_world.get_prop(_world.ray_prop), power * 1.5, Breakable.Cause.CHARGE, ahead, by)


## The floor burns: called every "seconds".
func burn(z: GameServer.Blaze, seconds: float, by: GameServer.Player) -> void:
	for p in _world.props:
		if p.broken or absf(p.place.origin.x - z.middle.x) > z.def.radius + 1.0 or absf(p.place.origin.z - z.middle.z) > z.def.radius + 1.0:
			continue
		for at in z.spots:
			if p.distance_to(at) < GameServer.FLAME_REACH * 0.7:
				hit(p, z.def.damage * seconds * 0.5, Breakable.Cause.FIRE, Vector3.UP, by)
				break


func reset() -> void:
	_news.clear()
	broken_by_group.clear()
	damage_done = 0.0
	for p in _world.props:
		if p.damage > 0.0:
			_world.set_prop(p, false)
	_server.nav.close_up()


# --- Telling everybody ---------------------------------------------------------------------


## Call this after every shot or blast. Whoever did it sees it at once, everyone else together with the shot.
func tell(by: GameServer.Player) -> void:
	if _news.is_empty():
		return
	var list := _news
	_news = {}
	for at in range(0, list.size(), MOST_IN_MESSAGE):
		var part := list.keys().slice(at, at + MOST_IN_MESSAGE)
		for mine in 2:
			var b := Wire.message(Protocol.S.PROP)
			b.put_u32(_server.tick)
			b.put_u8(mine)
			b.put_u8(part.size())
			for id: int in part:
				_put(b, _world.get_prop(id), list[id][0], list[id][1])
			if mine == 1:
				if by != null and not by.is_bot:
					_server._send(by, GameConst.CH_EVENTS, b)
			else:
				for p: GameServer.Player in _server.players.values():
					if p != by and not p.is_bot:
						_server._send(p, GameConst.CH_EVENTS, b)


static func _put(b: StreamPeerBuffer, p: SimWorld.Prop, dir: Vector3, force: float) -> void:
	b.put_u16(p.id)
	b.put_u8(Breakable.stage(p.damage) if not p.broken else Breakable.BROKEN)
	b.put_u8(roundi(fposmod(atan2(dir.x, dir.z), TAU) / TAU * 255.0))
	b.put_u8(roundi(clampf(force, 0.0, 1.0) * 255.0))


## Everything that isn't like new.
func everything() -> StreamPeerBuffer:
	var b := Wire.message(Protocol.S.PROPS)
	var list := _world.props.filter(func(p: SimWorld.Prop) -> bool: return Breakable.stage(p.damage) > 0)
	b.put_u16(list.size())
	for p: SimWorld.Prop in list:
		b.put_u16(p.id)
		b.put_u8(Breakable.stage(p.damage) if not p.broken else Breakable.BROKEN)
	return b


# --- For the next host ------------------------------------------------------------------------


## Goes on where another host stopped, see Wear.
func take_over(bits: PackedByteArray, hurt: PackedInt32Array) -> void:
	for smashed in Wear.apply(_world, bits, hurt):
		_server.keep_smashed(smashed[0], smashed[1])
	for p in _world.props:
		if p.broken:
			_server.nav.open_up(p)
