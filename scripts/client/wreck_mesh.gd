class_name WreckMesh
extends RefCounted
## The shapes of a hurt vehicle, made from its own corners and triangles (in the vehicle's own measures): dented
## while it burns, and a heap of rubble once it has blown up. Only for the looks; the hit box of the heap is
## MapVehicles.wreck_room. The same numbers on every computer give the same heap.

const EDGE: Array[float] = [0.4, 0.4, 0.4, 0.4, 0.45, 0.48] ## longer edges get split, so that there's something to bend
const PIECE: Array[float] = [0.75, 0.7, 0.75, 0.8, 1.05, 1.35] ## size of the bits it falls apart into

## One mesh surface's worth of corners.
class Part:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var custom0 := PackedByteArray()
	var custom1 := PackedByteArray()
	var index := PackedInt32Array()

	func arrays(place: Transform3D) -> Array:
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = place * points
		out[Mesh.ARRAY_NORMAL] = Transform3D(place.basis, Vector3.ZERO) * normals
		out[Mesh.ARRAY_COLOR] = colors
		out[Mesh.ARRAY_TEX_UV] = uvs
		out[Mesh.ARRAY_CUSTOM0] = custom0
		out[Mesh.ARRAY_CUSTOM1] = custom1
		out[Mesh.ARRAY_INDEX] = index
		return out

	func copy_corner(i: int, to: Part) -> int:
		to.points.append(points[i])
		to.normals.append(normals[i])
		to.colors.append(colors[i])
		to.uvs.append(uvs[i])
		for k in 4:
			to.custom0.append(custom0[i * 4 + k])
		for k in 4:
			to.custom1.append(custom1[i * 4 + k])
		return to.points.size() - 1


## Splits every edge longer than "most". Both neighbors split a shared edge in the same place, so no gaps open.
static func split(p: Part, most: float) -> void:
	var halfway := {}
	var todo := p.index.duplicate()
	var done := PackedInt32Array()
	var limit := most * most
	var at := 0
	while at < todo.size():
		var a := todo[at]
		var b := todo[at + 1]
		var c := todo[at + 2]
		at += 3
		var ab := p.points[a].distance_squared_to(p.points[b])
		var bc := p.points[b].distance_squared_to(p.points[c])
		var ca := p.points[c].distance_squared_to(p.points[a])
		if maxf(ab, maxf(bc, ca)) <= limit:
			done.append_array([a, b, c])
			continue
		# Turn it so that the longest edge is a-b.
		if bc >= ab and bc >= ca:
			var t := a
			a = b
			b = c
			c = t
		elif ca >= ab and ca >= bc:
			var t := c
			c = b
			b = a
			a = t
		var key := Vector2i(mini(a, b), maxi(a, b))
		var m: int = halfway.get(key, -1)
		if m < 0:
			m = p.points.size()
			halfway[key] = m
			p.points.append(p.points[a].lerp(p.points[b], 0.5))
			p.normals.append((p.normals[a] + p.normals[b]).normalized())
			p.colors.append(p.colors[a])
			p.uvs.append(p.uvs[a].lerp(p.uvs[b], 0.5))
			for k in 4: # which texture: taken from one end, not mixed
				p.custom0.append(p.custom0[a * 4 + k])
			for k in 4:
				p.custom1.append((p.custom1[a * 4 + k] + p.custom1[b * 4 + k]) >> 1)
		todo.append_array([a, m, c, m, b, c])
	p.index = done


## Everything for one stage of damage: the bent (or, at "rubble", broken up) parts, the mound under the heap, and how it
## was bent. Meant to run on a thread of its own, so it only reads what it's given. "parts" stay as they are.
static func build(parts: Array, room: AABB, pile: AABB, kind: int, seed_: int, level: int, rubble_too: bool) -> Dictionary:
	var how := Bend.new(room, kind, seed_, level)
	var out: Array = []
	for p: Part in parts:
		var cut := Part.new()
		cut.points = p.points.duplicate()
		cut.normals = p.normals.duplicate()
		cut.colors = p.colors.duplicate()
		cut.uvs = p.uvs.duplicate()
		cut.custom0 = p.custom0.duplicate()
		cut.custom1 = p.custom1.duplicate()
		cut.index = p.index.duplicate()
		split(cut, EDGE[kind])
		out.append(bend(cut, how))
	var mound: Part = null
	if rubble_too:
		out = heap(out, pile, kind, seed_)
		var lit: PackedByteArray = (parts[0] as Part).custom1
		var light := lit.slice(0, 4)
		for k in 4: # an average of how the spot is lit
			var sum := 0
			for n in range(k, lit.size(), 4):
				sum += lit[n]
			light[k] = sum / maxi(lit.size() / 4, 1)
		mound = rubble(pile, kind, seed_, light)
	return {"parts": out, "mound": mound, "how": how}


## How one vehicle gets bent out of shape.
class Bend:
	var level := 1
	var low := Vector3.ZERO
	var high := Vector3.ZERO
	var big := 1.0
	var spots: Array[Vector4] = [] ## dents: where, and how far around
	var deep: PackedFloat32Array = []
	var noise := FastNoiseLite.new()
	var lean := 1.0

	func _init(room: AABB, kind: int, seed_: int, level_: int) -> void:
		level = level_
		low = room.position
		high = room.end
		big = 1.0 if kind < MapVehicles.Kind.TRUCK else (1.3 if kind == MapVehicles.Kind.TRUCK else 1.6)
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.seed = seed_
		noise.frequency = 1.6 / (big * big) # big flat sides would show their panels through each other
		var dice := RandomNumberGenerator.new()
		dice.seed = seed_ * 131 + 7
		lean = 1.0 if dice.randf() < 0.5 else -1.0
		# The second level has all the dents of the first, and more.
		for i in (6 if level == 1 else 15):
			var side := 1.0 if i % 2 == 0 else -1.0
			var at := Vector3(high.x * side * dice.randf_range(0.75, 1.0), dice.randf_range(0.45, high.y * 0.8), dice.randf_range(low.z * 0.95, high.z * 0.95))
			spots.append(Vector4(at.x, at.y, at.z, dice.randf_range(0.45, 0.8) * big))
			deep.append(dice.randf_range(0.14, 0.24) * (1.0 if i < 6 else 1.3))

	func move(p: Vector3) -> Vector3:
		var q := p
		for i in spots.size():
			var s := spots[i]
			var c := Vector3(s.x, s.y, s.z)
			var d := p.distance_squared_to(c)
			if d < s.w * s.w:
				var f := 1.0 - d / (s.w * s.w)
				q += (Vector3(0.0, high.y * 0.35, c.z) - c).normalized() * deep[i] * f * f
		var rough := 0.035 if level == 1 else 0.075
		q += Vector3(noise.get_noise_3d(p.x, p.y, p.z), noise.get_noise_3d(p.x + 31.0, p.y, p.z), noise.get_noise_3d(p.x, p.y + 57.0, p.z)) * rough * 2.0
		var solid := smoothstep(0.1, 0.5, p.y) # the wheels stay on the ground
		# The hood buckles.
		var front := clampf((p.z - (high.z - 1.2 * big)) / (1.2 * big), 0.0, 1.0)
		if p.y > 0.6 and p.y < 1.35:
			q.y += sin(front * PI) * (0.13 if level == 1 else 0.2) * (0.6 + 0.4 * sin(p.x * 3.0))
		if level > 1:
			# The roof caves in, the tires burst, one end droops and the whole thing twists.
			var along := 1.0 - clampf(absf(p.z - (low.z + high.z) * 0.5) / ((high.z - low.z) * 0.5), 0.0, 1.0)
			q.y -= 0.3 * smoothstep(high.y * 0.55, high.y * 0.95, p.y) * sqrt(along)
			q.y -= 0.11 * solid
			q.y -= 0.14 * smoothstep(low.z + 1.1 * big, low.z, p.z) * solid
			q.x += sin(p.z * 1.9 / big) * 0.07 * solid * lean
			q.y += p.x * 0.05 * lean * solid
		q.y = maxf(q.y, 0.005)
		return q


## Bends all of a part, normals too.
static func bend(p: Part, how: Bend) -> Part:
	var out := Part.new()
	out.colors = p.colors
	out.uvs = p.uvs
	out.custom0 = p.custom0
	out.custom1 = p.custom1
	out.index = p.index
	out.points.resize(p.points.size())
	out.normals.resize(p.points.size())
	const E := 0.03
	for i in p.points.size():
		var at := p.points[i]
		var n := p.normals[i]
		var t := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		var moved := how.move(at)
		# Windows sit just proud of the body. They're bent with fewer corners, so give them a bit more room.
		if p.custom0[i * 4 + 1] > 250 and p.custom0[i * 4 + 2] == 0 and p.colors[i].r < 0.12:
			moved += n * 0.012 * how.big
		out.points[i] = moved
		var turned := (how.move(at + t * E) - moved).cross(how.move(at + n.cross(t) * E) - moved)
		out.normals[i] = turned.normalized() if turned.length_squared() > 0.0000001 else n
	return out


## Breaks the bent parts into pieces and throws them in a heap no bigger than "pile".
static func heap(parts: Array, pile: AABB, kind: int, seed_: int) -> Array:
	var out: Array = []
	var high := pile.size.y
	var middle := pile.get_center()
	var half := pile.size * 0.5
	var cell := PIECE[kind]
	var throws := {} ## cell -> [turned, from, to]: the same for every mesh, so that a piece stays together
	for p: Part in parts:
		var piles := {} ## cell -> triangles
		for t in range(0, p.index.size(), 3):
			var c := (p.points[p.index[t]] + p.points[p.index[t + 1]] + p.points[p.index[t + 2]]) / 3.0
			var key := Vector3i(floori(c.x / cell), floori(c.y / (cell * 0.9)), floori((c.z - middle.z) / cell))
			if not piles.has(key):
				piles[key] = PackedInt32Array()
			var list: PackedInt32Array = piles[key]
			list.append_array([p.index[t], p.index[t + 1], p.index[t + 2]])
			piles[key] = list
		var made := Part.new()
		for key: Vector3i in piles:
			var from := (Vector3(key) + Vector3(0.5, 0.5, 0.5)) * Vector3(cell, cell * 0.9, cell) + Vector3(0, 0, middle.z)
			if not throws.has(key):
				var dice := RandomNumberGenerator.new()
				dice.seed = hash([seed_, key])
				var turned := Basis.from_euler(Vector3(dice.randf_range(-1.5, 1.5), dice.randf_range(-PI, PI), dice.randf_range(-1.5, 1.5)))
				var to := Vector3(clampf(from.x * dice.randf_range(0.5, 1.0) + dice.randf_range(-0.35, 0.35), -half.x * 0.85, half.x * 0.85), 0.0,
					middle.z + clampf((from.z - middle.z) * dice.randf_range(0.7, 1.0) + dice.randf_range(-0.45, 0.45), -half.z * 0.9, half.z * 0.9))
				# Higher toward the middle.
				var room := (1.0 - 0.5 * absf(to.x) / half.x) * (1.0 - 0.45 * absf(to.z - middle.z) / half.z)
				to.y = dice.randf_range(0.2, 0.92) * high * room
				throws[key] = [turned, from, to]
			var how: Array = throws[key]
			var number := {}
			var noise_at := Vector3(key) * 3.7
			for v: int in piles[key]:
				if not number.has(v):
					var n := p.copy_corner(v, made)
					number[v] = n
					var off: Vector3 = (how[0] as Basis) * (made.points[n] - (how[1] as Vector3))
					off.y *= 0.5 # pressed flat
					var at: Vector3 = (how[2] as Vector3) + off
					var w := at * 5.0 + noise_at
					at += Vector3(sin(w.z * 1.3 + w.y), sin(w.x * 1.7 + w.z), sin(w.y * 1.1 + w.x)) * 0.06
					at.y = absf(at.y - 0.02) + 0.02
					if at.y > high:
						at.y = high + (at.y - high) * 0.25
					made.points[n] = at
					made.normals[n] = ((how[0] as Basis) * made.normals[n]).normalized()
				made.index.append(number[v])
		out.append(made)
	return out


## What lies under and between the pieces: a low mound of burnt stuff, bent bars and what's left of the wheels.
## "light" is how the spot was lit, taken from the vehicle's own corners.
static func rubble(pile: AABB, kind: int, seed_: int, light: PackedByteArray) -> Part:
	var out := Part.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_ * 53 + 11
	var half := pile.size * 0.5
	var middle := pile.get_center()
	var high := pile.size.y
	var across := maxi(6, roundi(pile.size.x / 0.24))
	var along := maxi(8, roundi(pile.size.z / 0.26))
	var grid := PackedVector3Array()
	for j in along + 1:
		for i in across + 1:
			var u := i * 2.0 / across - 1.0
			var v := j * 2.0 / along - 1.0
			var edge := pow(maxf(1.0 - u * u, 0.0), 0.5) * pow(maxf(1.0 - pow(v, 4.0), 0.0), 0.7)
			var y := high * edge * dice.randf_range(0.4, 0.85) - 0.02
			grid.append(Vector3(middle.x + u * half.x * 1.04 + dice.randf_range(-0.09, 0.09), maxf(y, -0.02), middle.z + v * half.z * 1.04 + dice.randf_range(-0.09, 0.09)))
	const ASH: Array[Color] = [Color(0.19, 0.175, 0.165), Color(0.30, 0.28, 0.265), Color(0.12, 0.115, 0.115), Color(0.40, 0.23, 0.13), Color(0.46, 0.46, 0.48), Color(0.25, 0.17, 0.13)]
	for j in along:
		for i in across:
			var a := j * (across + 1) + i
			var b := a + 1
			var c := a + across + 1
			var d := c + 1
			_triangle(out, grid[a], grid[c], grid[b], ASH[dice.randi() % ASH.size()], light)
			_triangle(out, grid[b], grid[c], grid[d], ASH[dice.randi() % ASH.size()], light)
	# Bent bars and bits of plate that stick out.
	var bits := 26 if kind < MapVehicles.Kind.TRUCK else 60
	for k in bits:
		var at := middle + Vector3(dice.randf_range(-0.8, 0.8) * half.x, 0.0, dice.randf_range(-0.85, 0.85) * half.z)
		at.y = dice.randf_range(0.45, 1.0) * high * (1.0 - 0.4 * absf(at.x - middle.x) / half.x)
		var turn := Basis.from_euler(Vector3(dice.randf_range(-0.7, 0.7), dice.randf_range(-PI, PI), dice.randf_range(-0.7, 0.7)))
		var bar := k % 3 != 0
		var size := Vector3(dice.randf_range(0.04, 0.07), dice.randf_range(0.03, 0.06), dice.randf_range(0.4, 1.0)) if bar else Vector3(dice.randf_range(0.2, 0.5), 0.02, dice.randf_range(0.2, 0.45))
		_box(out, Transform3D(turn, at), size, ASH[dice.randi() % ASH.size()].lightened(0.06), light)
	# A tire or two that came off.
	var wheel := 0.34 if kind < MapVehicles.Kind.TRUCK else 0.45
	for k in 2:
		var at := middle + Vector3((half.x * 0.85) * (1.0 if k == 0 else -1.0) * dice.randf_range(0.7, 1.0), 0.0, half.z * dice.randf_range(-0.75, 0.75))
		at.y = dice.randf_range(0.12, 0.3)
		_ring(out, Transform3D(Basis.from_euler(Vector3(dice.randf_range(-0.55, 0.55), dice.randf() * TAU, dice.randf_range(-0.55, 0.55))), at), wheel * 0.72, wheel * 0.3, Color(0.075, 0.075, 0.08), light)
	return out


static func _corner(p: Part, at: Vector3, n: Vector3, color: Color, light: PackedByteArray) -> void:
	p.points.append(at)
	p.normals.append(n)
	p.colors.append(color)
	p.uvs.append(Vector2(at.x + at.y * 0.3, at.z) * 0.5)
	p.custom0.append_array([0, 46, 0, 0]) # plain, hardly any shine
	p.custom1.append_array(light)
	p.index.append(p.points.size() - 1)


## Seen from the front, the corners go clockwise.
static func _triangle(p: Part, a: Vector3, b: Vector3, c: Vector3, color: Color, light: PackedByteArray) -> void:
	var n := (c - a).cross(b - a).normalized()
	for at: Vector3 in [a, b, c]:
		_corner(p, at, n, color, light)


static func _box(p: Part, xf: Transform3D, size: Vector3, color: Color, light: PackedByteArray) -> void:
	var h := size * 0.5
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var u := (axis + 1) % 3
			var v := (axis + 2) % 3
			var q: Array[Vector3] = []
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var at := Vector3.ZERO
				at[axis] = h[axis] * side
				at[u] = h[u] * c.x * side
				at[v] = h[v] * c.y
				q.append(xf * at)
			_triangle(p, q[0], q[2], q[1], color, light)
			_triangle(p, q[0], q[3], q[2], color, light)


static func _ring(p: Part, xf: Transform3D, radius: float, thick: float, color: Color, light: PackedByteArray) -> void:
	const ROUND := 14
	const SIDE := 6
	var at := func(i: int, j: int) -> Vector3:
		var a := i * TAU / ROUND
		var b := j * TAU / SIDE
		var way := Vector3(cos(a), 0.0, sin(a))
		return xf * (way * (radius + cos(b) * thick) + Vector3(0.0, sin(b) * thick * 0.8, 0.0))
	for i in ROUND:
		for j in SIDE:
			_triangle(p, at.call(i, j), at.call(i, j + 1), at.call(i + 1, j), color, light)
			_triangle(p, at.call(i + 1, j), at.call(i, j + 1), at.call(i + 1, j + 1), color, light)
