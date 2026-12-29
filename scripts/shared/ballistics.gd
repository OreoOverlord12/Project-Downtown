class_name Ballistics
extends RefCounted
## Shot patterns, hit tests and explosion math. No randomness that the two sides could
## disagree on: the "random" spread is worked out from the shot's number.

const GOLDEN := 2.39996323


static func _hash01(n: int) -> float:
	n = (n ^ 61) ^ (n >> 16)
	n = (n + (n << 3)) & 0xFFFFFFFF
	n = n ^ (n >> 4)
	n = (n * 0x27d4eb2d) & 0xFFFFFFFF
	n = n ^ (n >> 15)
	return (n & 0xFFFFFF) / 16777216.0


static func shot_seed(player_id: int, seq: int) -> int:
	return ((seq * 7919) ^ (player_id * 104729)) & 0xFFFFFFFF


## Directions of every bullet in one shot. "spread_degrees" is how far off the aim it can go. The pellets of a shotgun stay
## together: the middle of them goes off like any other bullet, and "pattern" is how far they fly apart around it.
static func directions(yaw: float, pitch: float, shot_id: int, spread_degrees: float, pellets: int, pattern := 0.0) -> PackedVector3Array:
	var out := PackedVector3Array()
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var turn := _hash01(shot_id * 31 + 7) * TAU
	var off := Vector2.from_angle(turn) * sqrt(_hash01(shot_id * 31 + 11)) * tan(deg_to_rad(spread_degrees))
	if pellets == 1:
		out.append((basis * Vector3(off.x, off.y, -1.0)).normalized())
		return out
	var wide := tan(deg_to_rad(pattern))
	for i in pellets:
		# Spread evenly over a disc (like seeds in a sunflower), each nudged a little, so the damage at a
		# given range is consistent.
		var angle := turn * 3.0 + i * GOLDEN
		var radius := sqrt((i + 0.15 + 0.7 * _hash01(shot_id * 31 + 13 + i)) / pellets) * wide
		out.append((basis * Vector3(off.x + cos(angle) * radius, off.y + sin(angle) * radius, -1.0)).normalized())
	return out


static func ray_sphere(from: Vector3, dir: Vector3, center: Vector3, radius: float) -> float:
	var m := from - center
	var b := m.dot(dir)
	var c := m.length_squared() - radius * radius
	if c > 0.0 and b > 0.0:
		return INF
	var disc := b * b - c
	if disc < 0.0:
		return INF
	return maxf(-b - sqrt(disc), 0.0)


## Distance along the ray to an upright capsule, or INF. "low" and "high" are the heights
## of the centers of its round ends.
static func ray_capsule(from: Vector3, dir: Vector3, base: Vector3, low: float, high: float, radius: float) -> float:
	var ox := from.x - base.x
	var oz := from.z - base.z
	var a := dir.x * dir.x + dir.z * dir.z
	var c := ox * ox + oz * oz - radius * radius
	if a > 0.000001:
		var b := ox * dir.x + oz * dir.z
		var disc := b * b - a * c
		if disc < 0.0:
			return INF
		var t := (-b - sqrt(disc)) / a
		if c <= 0.0:
			t = 0.0
		if t < 0.0:
			return INF
		var y := from.y + dir.y * t - base.y
		if y >= low and y <= high:
			return t
	elif c > 0.0:
		return INF
	return minf(
		ray_sphere(from, dir, base + Vector3(0.0, low, 0.0), radius),
		ray_sphere(from, dir, base + Vector3(0.0, high, 0.0), radius))


static var hit_head := false


static func head_height(d: ClassDef, crouch: float) -> float:
	return d.height(crouch) - d.head_radius * 1.05


## The middle of the round upper end of the body.
static func body_top(d: ClassDef, crouch: float) -> float:
	return maxf(head_height(d, crouch) - d.head_radius * 0.6 - d.body_radius, d.body_radius)


## Tests a bullet against a player standing at "feet". "crouch" goes from 0 (standing) to
## 1 (all the way down). Sets hit_head.
static func ray_player(from: Vector3, dir: Vector3, feet: Vector3, d: ClassDef, crouch: float) -> float:
	var head := ray_sphere(from, dir, feet + Vector3(0.0, head_height(d, crouch), 0.0), d.head_radius)
	var body := ray_capsule(from, dir, feet, d.body_radius, body_top(d, crouch), d.body_radius)
	hit_head = head < body
	return minf(head, body)


## James's Hellfire: a bullet that only just misses somebody bends onto them. Returns the way it
## goes then, or "dir" itself when there's nobody that close. "reach" is how far it gets before it
## hits the map. The pulls are in meters: how far the bullet may move at the person's distance.
## "blocked" says whether something solid is between two points, so it can't go around a corner.
static func bend(eye: Vector3, dir: Vector3, reach: float, feet: PackedVector3Array, sizes: Array[ClassDef],
		downs: PackedFloat32Array, body_pull: float, head_pull: float, blocked: Callable) -> Vector3:
	var first := -1
	var best := reach
	var on_head := false
	for i in feet.size():
		var t := ray_player(eye, dir, feet[i], sizes[i], downs[i])
		if t < best:
			best = t
			first = i
			on_head = hit_head
	if first >= 0 and on_head:
		return dir
	# A head nearby comes first, even if the bullet was going to hit the body below it.
	var way := dir
	var least := INF
	for i in feet.size():
		if first >= 0 and i != first:
			continue
		var head := feet[i] + Vector3(0.0, head_height(sizes[i], downs[i]), 0.0)
		var at := eye + dir * (head - eye).dot(dir)
		var off := head - at
		var most := minf(head_pull, off.length())
		if most <= 0.0 or (at - eye).dot(dir) < 0.5 or not _on_head(eye, at + off.normalized() * most, feet[i], sizes[i], downs[i]):
			continue
		# Only as far as it takes.
		var low := 0.0
		var high := most
		for k in 7:
			var mid := (low + high) * 0.5
			if _on_head(eye, at + off.normalized() * mid, feet[i], sizes[i], downs[i]):
				high = mid
			else:
				low = mid
		var spot := at + off.normalized() * minf(high + 0.005, most)
		if high < least and not _hidden(eye, spot, feet[i], sizes[i], downs[i], blocked):
			least = high
			way = (spot - eye).normalized()
	if least < INF or first >= 0:
		return way
	for i in feet.size():
		var r := sizes[i].body_radius
		var pair := Geometry3D.get_closest_points_between_segments(eye + dir * 0.5, eye + dir * 200.0,
				feet[i] + Vector3(0.0, r, 0.0), feet[i] + Vector3(0.0, body_top(sizes[i], downs[i]), 0.0))
		var off := pair[1] - pair[0]
		var gap := off.length() - r
		if gap < 0.0 or gap >= minf(body_pull, least):
			continue
		var spot := pair[0] + off.normalized() * minf(gap + 0.01, body_pull)
		if not _hidden(eye, spot, feet[i], sizes[i], downs[i], blocked):
			least = gap
			way = (spot - eye).normalized()
	return way


static func _on_head(eye: Vector3, at: Vector3, feet: Vector3, d: ClassDef, crouch: float) -> bool:
	return ray_player(eye, (at - eye).normalized(), feet, d, crouch) < INF and hit_head


static func _hidden(eye: Vector3, at: Vector3, feet: Vector3, d: ClassDef, crouch: float, blocked: Callable) -> bool:
	var way := (at - eye).normalized()
	var t := ray_player(eye, way, feet, d, crouch)
	return t == INF or blocked.call(eye, eye + way * maxf(t - 0.02, 0.01))


## With a shotgun, one stray pellet to the head doesn't make it a head shot.
static func is_headshot(to_head: float, total: float) -> bool:
	return to_head > total * 0.4


## How close an explosion is to the nearest part of a player's body.
static func blast_distance(center: Vector3, feet: Vector3, crouch: float) -> float:
	var tall := lerpf(GameConst.HULL_HEIGHT, GameConst.HULL_CROUCHED, crouch)
	var y := clampf(center.y, feet.y + GameConst.HULL_RADIUS, feet.y + tall - GameConst.HULL_RADIUS)
	return maxf(center.distance_to(Vector3(feet.x, y, feet.z)) - GameConst.HULL_RADIUS, 0.0)


## 1 at the center of the blast, 0.3 at the edge, 0 outside.
static func blast_strength(center: Vector3, feet: Vector3, crouch: float, radius: float) -> float:
	var dist := blast_distance(center, feet, crouch)
	if dist >= radius:
		return 0.0
	return 1.0 - 0.7 * dist / radius


static func blast_push(center: Vector3, feet: Vector3, strength: float, power: float) -> Vector3:
	var dir := feet + Vector3(0.0, 1.0, 0.0) - center
	if dir.length_squared() < 0.0001:
		dir = Vector3.UP
	dir = dir.normalized()
	dir.y += 0.35
	return dir.normalized() * power * strength


## Is there a clear line between an explosion and a player?
static func blast_reaches(center: Vector3, feet: Vector3, w: SimWorld, tick: float) -> bool:
	for h: float in [0.9, 1.4, 0.25]:
		if not w.ray_sight(center, feet + Vector3(0.0, h, 0.0), tick):
			return true
	return false
