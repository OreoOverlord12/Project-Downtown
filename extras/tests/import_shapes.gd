extends SceneTree
# Gives the breakable things of a map hit boxes for bullets wherever there's something to see but nothing to hit: the head of a
# streetlight, the face of a sign, the back of a chair. Nobody bumps into those, see GameConst.LAYER_PART.
#   godot --headless --path . --script res://extras/tests/import_shapes.gd -- [--map=res://maps/city.tscn] [--dry=1]
# Shoots at every visible part from all around. Parts that let too many shots through get a box around them, turned the way the
# part lies. Then boxes that belong together become one. It can run again any time: the old ones go first.
const RAYS := 48 ## shots at each part
const LET_THROUGH := 0.12 ## a part may miss this share of them
const MOST := 14 ## boxes per thing
const FEWER := {"plant": 4, "record_bin": 6, "produce": 5} ## leaves and small stuff don't need their own ones
const THIN := 0.01 ## half as thick as the thinnest box
class Box:
	var at := Vector3.ZERO; var half := Vector3.ZERO; var yaw := 0.0; var pitch := 0.0; var full := 0.0 ## volume of what's really in it
	func place() -> Transform3D: return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch), at)
	func volume() -> float: return half.x * half.y * half.z * 8.0
func arg(k: String, d: String) -> String:
	for x in OS.get_cmdline_user_args(): if x.begins_with("--" + k + "="): return x.get_slice("=", 1)
	return d
static func passes(place: Transform3D, half: Vector3, from: Vector3, dir: Vector3) -> bool:
	var inv := place.affine_inverse(); return AABB(-half, half * 2.0).intersects_ray(inv * from, inv.basis * dir) != null
static func around(points: PackedVector3Array, yaw: float, pitch: float) -> Box:
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch); var inv := turn.inverse(); var low := Vector3.INF; var high := -Vector3.INF
	for p in points: var q := inv * p; low = low.min(q); high = high.max(q)
	var b := Box.new(); b.at = turn * ((low + high) * 0.5); b.half = ((high - low) * 0.5).max(Vector3.ONE * THIN); b.yaw = yaw; b.pitch = pitch; b.full = b.volume(); return b
## The smallest box around these points. Straight ones win unless a turned one is much smaller.
static func tight(points: PackedVector3Array) -> Box:
	var few := PackedVector3Array(); var had := {}
	for p in points: var k := Vector3i((p * 200.0).round()); if not had.has(k): had[k] = true; few.append(p)
	if few.size() > 160: var some := PackedVector3Array(); for i in 160: some.append(few[i * few.size() / 160]); few = some
	var best := around(few, 0.0, 0.0); var straight := best.volume()
	for y in range(0, 180, 15):
		for p in range(-60, 61, 5): var b := around(few, deg_to_rad(y), deg_to_rad(p)); if b.volume() < straight * 0.6 and b.volume() < best.volume() * 0.98: best = b
	return around(points, best.yaw, best.pitch)
## A lamp has a wide foot, a thin pole and a shade, a stop sign has corners cut off: so cut the box into slices along its
## longest side, each just as big as what's in it, wherever that saves a lot of air. Points all over the surface are needed.
static func slices(points: PackedVector3Array, whole: Box) -> Array[Box]:
	var out: Array[Box] = [whole]; var long := whole.half.max_axis_index(); var length := whole.half[long] * 2.0; var n := clampi(ceili(length / 0.05), 1, 40)
	if n < 3: return out
	var inv := whole.place().affine_inverse(); var low := PackedVector3Array(); var high := PackedVector3Array(); low.resize(n); high.resize(n); low.fill(Vector3.INF); high.fill(-Vector3.INF)
	for p in points: var q := inv * p; var k := clampi(int((q[long] + length * 0.5) / length * n), 0, n - 1); low[k] = low[k].min(q); high[k] = high[k].max(q)
	var list: Array[AABB] = []
	for k in n:
		if low[k].x > high[k].x: continue
		low[k][long] = (float(k) / n - 0.5) * length; high[k][long] = (float(k + 1) / n - 0.5) * length; list.append(AABB(low[k], high[k] - low[k]).abs())
	var thick := func(b: AABB) -> float: return maxf(b.size.x, THIN * 2.0) * maxf(b.size.y, THIN * 2.0) * maxf(b.size.z, THIN * 2.0)
	while list.size() > 1: # neighbours that are nearly alike go together again
		var best := 0.0; var at := -1
		for k in list.size() - 1: var fill: float = (thick.call(list[k]) + thick.call(list[k + 1])) / thick.call(list[k].merge(list[k + 1])); if fill > best: best = fill; at = k
		if best < 0.82 and list.size() <= 4: break
		list[at] = list[at].merge(list[at + 1]); list.remove_at(at + 1)
	var sum := 0.0
	for b in list: sum += thick.call(b)
	if sum > whole.volume() * 0.8: return out
	out.clear()
	for b in list: var one := Box.new(); one.at = whole.place() * b.get_center(); one.half = (b.size * 0.5).max(Vector3.ONE * THIN); one.yaw = whole.yaw; one.pitch = whole.pitch; one.full = one.volume(); out.append(one)
	return out
static func together(a: Box, b: Box) -> Box:
	var points := PackedVector3Array()
	for one in [a, b]:
		for i in 8: points.append(one.place() * (one.half * Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)))
	var out := around(points, a.yaw, a.pitch); out.full = minf(a.full + b.full, out.volume()); return out
func _initialize() -> void:
	var map: GameMap = load(arg("map", "res://maps/city.tscn")).instantiate(); var props := map.props; var look: MapPieces = load(map.pieces_path); var known := {}; var rng := RandomNumberGenerator.new(); var boxes := PackedFloat32Array(); var things := props.things.duplicate(); var added := {}; var S := MapSolids.STRIDE; var different := 0
	if look.things.size() / 4 != props.count(): print("the pictures are of %d things, the hit boxes of %d: nothing done. Build and import the whole map first" % [look.things.size() / 4, props.count()]); quit(1); return
	for i in props.count():
		var place := props.place_of(i); var inv := place.affine_inverse(); var mine: Array[Box] = []; var some := props.boxes_of(i); var o := i * MapProps.STRIDE; var kind := props.kind_of(i); var first := boxes.size() / S; var surface := 0.0; var body: Array[Array] = []
		if i >= look.things.size() / 4 or Breakable.kind(kind).bridge: # chain-link has its boxes already, see import_links.gd, and so do bridges
			boxes.append_array(props.boxes.slice(some.x * S, (some.x + some.y) * S)); things[o + 12] = first; continue
		for k in range(some.x, some.x + some.y):
			if props.box_layer(k) == GameConst.LAYER_PART: continue
			boxes.append_array(props.boxes.slice(k * S, k * S + S)); surface = props.boxes[k * S + 9]
			if props.box_layer(k) != GameConst.LAYER_CLIP: body.append([inv * props.box_transform(k), props.box_half(k)])
		# what it looks like, seen from where it stands
		var from := look.things[i * 4 + 2]; var count := look.things[i * 4 + 3]; var corner := PackedVector3Array(); var part_of := PackedInt32Array(); corner.resize(count); part_of.resize(count)
		for c in count: corner[c] = inv * look.corners[from + c]
		for r in range(look.things[i * 4], look.things[i * 4] + look.things[i * 4 + 1]):
			for c in range(look.runs[r * 5 + 4] - from, look.runs[r * 5 + 4] - from + look.runs[r * 5 + 2]): part_of[c] = look.runs[r * 5 + 3]
		# Every copy of the same thing gets exactly the same boxes, on both sides of the map.
		var key := "%s %d %d" % [kind, count, body.size()]; var same: Array = known.get_or_add(key, []); var twin: Variant = null
		for k: Array in same:
			var off := 0.0
			for c in range(0, count, 5): off = maxf(off, corner[c].distance_squared_to(k[0][c]))
			for b in body.size(): off = maxf(off, maxf(body[b][0].origin.distance_squared_to(k[1][b][0].origin), body[b][1].distance_squared_to(k[1][b][1])))
			if off < 0.0001: twin = k[2]; break
		if twin != null: mine.assign(twin)
		else:
			var parts := {}; rng.seed = kind.hash()
			for t in range(look.first_triangle[i], look.first_triangle[i + 1], 3):
				var a := look.triangles[t] - from; var one: Dictionary = parts.get_or_add(part_of[a], {"faces": PackedVector3Array(), "sums": PackedFloat32Array(), "area": 0.0}); var x := corner[a]; var y := corner[look.triangles[t + 1] - from]; var z := corner[look.triangles[t + 2] - from]
				one.faces.append_array(PackedVector3Array([x, y, z])); one.area += (y - x).cross(z - x).length() * 0.5; one.sums.append(one.area)
			for part: int in parts:
				var one: Dictionary = parts[part]; var missed := 0
				for n in RAYS:
					var k := mini(one.sums.bsearch(rng.randf() * one.area), one.sums.size() - 1); var u := rng.randf(); var v := rng.randf()
					if u + v > 1.0: u = 1.0 - u; v = 1.0 - v
					var at: Vector3 = one.faces[k * 3] + (one.faces[k * 3 + 1] - one.faces[k * 3]) * u + (one.faces[k * 3 + 2] - one.faces[k * 3]) * v; var way := rng.randf() * TAU; var eye := Vector3(at.x + sin(way) * 8.0, rng.randf_range(0.8, 3.0), at.z + cos(way) * 8.0); var dir := (at - eye).normalized()
					missed += int(not body.any(func(b: Array) -> bool: return passes(b[0], b[1], eye, dir)))
				if missed <= RAYS * LET_THROUGH: continue
				var dots := PackedVector3Array(one.faces)
				for n in 3000:
					var k := mini(one.sums.bsearch(rng.randf() * one.area), one.sums.size() - 1); var u := rng.randf(); var v := rng.randf()
					if u + v > 1.0: u = 1.0 - u; v = 1.0 - v
					dots.append(one.faces[k * 3] + (one.faces[k * 3 + 1] - one.faces[k * 3]) * u + (one.faces[k * 3 + 2] - one.faces[k * 3]) * v)
				for b in slices(dots, tight(one.faces)): # what's inside a solid one already isn't needed twice
					if not body.any(func(q: Array) -> bool: return AABB(-q[1], q[1] * 2.0).grow(0.012).encloses((q[0] as Transform3D).affine_inverse() * b.place() * AABB(-b.half, b.half * 2.0))): mine.append(b)
			# Boxes that are nearly the same, inside another one, or side by side without much air in between become one.
			var again := true
			while again:
				again = false; var best := 0.0; var pair := Vector2i(-1, -1); var both: Box
				for a in mine.size():
					for b in range(a + 1, mine.size()):
						var t := together(mine[a], mine[b]) if mine[a].volume() >= mine[b].volume() else together(mine[b], mine[a]); var fill := t.full / t.volume()
						if fill > best: best = fill; pair = Vector2i(a, b); both = t
				if pair.x >= 0 and (best > 0.55 or mine.size() > FEWER.get(kind, MOST)): mine.remove_at(pair.y); mine[pair.x] = both; again = true
			same.append([corner, body, mine]); different += 1
			if not mine.is_empty(): print("%-15s %2d boxes for bullets, e.g. on thing %d" % [kind, mine.size(), i + 1])
		for b in mine:
			var at := place * b.at; boxes.append_array(PackedFloat32Array([at.x, at.y, at.z, b.half.x, b.half.y, b.half.z, wrapf(things[o + 4] + b.yaw, -PI, PI), b.pitch, GameConst.LAYER_PART, surface])); added[kind] = added.get(kind, 0) + 1
		things[o + 12] = first; things[o + 13] = boxes.size() / S - first
	# What stands on two other things, like a crate on two crates
	var O := MapProps.STRIDE; var twice := 0
	for i in props.count():
		things[i * O + 14] = -1.0
		if things[i * O + 11] >= 0.0 and props.also_on(i) <= 0: continue
		var on: Array[int] = []; var a := props.place_of(i) * props.bounds_of(i)
		for j in props.count():
			if i == j or props.boxes_of(j).y == 0 or props.kind_of(j) in ["fence", "picket", "chain_link"]: continue
			var first_box := props.boxes_of(j).x; if props.box_layer(first_box) != GameConst.LAYER_WORLD: continue
			var b := props.box_transform(first_box) * AABB(-props.box_half(first_box), props.box_half(first_box) * 2.0)
			if absf(a.position.y - b.end.y) < 0.05 and minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x) > 0.08 and minf(a.end.z, b.end.z) - maxf(a.position.z, b.position.z) > 0.08: on.append(j)
		if on.size() >= 2: things[i * O + 11] = on[0]; things[i * O + 14] = on[1]; twice += 1; print("%s %d stands on %d and %d" % [props.kind_of(i), i + 1, on[0] + 1, on[1] + 1])
	print(twice, " things on two others")
	var sum := 0
	for k in added: sum += added[k]
	print("%d boxes before, %d now, %d of them only for bullets; %d different things" % [props.boxes.size() / S, boxes.size() / S, sum, different])
	if arg("dry", "") == "": props.things = things; props.boxes = boxes; print("saved: ", ResourceSaver.save(props, props.resource_path, ResourceSaver.FLAG_COMPRESS) == OK)
	map.free(); quit()
