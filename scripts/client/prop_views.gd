class_name PropViews
extends Node3D
## Shows what happens to fences, lamps, crates and all the other things that break. The server decides
## what breaks and when; everything here is only for the eyes and ears.
##
## As long as nothing happens to them, these things are part of the big meshes of the city and cost
## nothing. A damaged one gets its corners moved a bit in there. When it breaks, its corners all go to
## one point, so it's gone from the big mesh, and a copy of its pieces flies or tips over for a while.

const SHARDS: Array[int] = [14, 30, 48] ## most pieces lying around at once, for low, medium and high details
const TOPPLED: Array[int] = [5, 9, 14] ## and most things that tipped over
const STAY: Array[float] = [3.0, 5.0, 7.0] ## seconds until they go away
const PARTS := 6 ## something falls into this many pieces at most
const BAYS := 5 ## a bridge falls apart in as many as it has pairs of posts, and each of those in four
const SWIMS := 0.62 ## that much of a piece of wood stays below the water
const SINK := 0.05 ## meters a second it goes down, soaking wet
const AT_ONCE := 3000 ## microseconds per picture for making pieces

class Change:
	var tick := 0
	var id := 0
	var stage := 0
	var dir := Vector3.FORWARD
	var force := 0.0

## Worked out in the background once: into which pieces something falls.
class Plan:
	var triangles: Array[Array] = [] ## for each piece: the triangles for each of the three materials
	var middles := PackedVector3Array()
	var sizes := PackedVector3Array()
	var part_of := PackedInt32Array() ## which part each corner belongs to
	var centers := PackedVector3Array() ## the middle of every part
	var spans := PackedFloat32Array() ## and how big it is
	var color := Color(0.6, 0.5, 0.4)
	var meshes: Array[ArrayMesh] = []
	var swapped := false

class Shard:
	var node: MeshInstance3D
	var middle := Vector3.ZERO
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var spin := Vector3.ZERO
	var turn := Basis.IDENTITY
	var tip := Basis.IDENTITY ## puts it on its widest side
	var yaw := 0.0 ## and which way it points, lying there
	var flat := Basis.IDENTITY ## how it comes to rest: both together
	var half := 0.05 ## half its thickness, lying flat
	var reach := Vector2.ZERO ## half its length and width, lying flat
	var tall := 0.0 ## half its height, still standing
	var push := Vector3.ZERO ## it still moves this far, to lie clear of the walls
	var looks := 2 ## how often it may look for room
	var floor_y := -99.0
	var squash := 1.0
	var down := false
	var left := 5.0
	var wet := false ## it falls into water, and swims there
	var bob := 0.0

class Topple:
	var node: MeshInstance3D
	var id := 0
	var pivot := Vector3.ZERO
	var axis := Vector3.RIGHT
	var angle := 0.0
	var speed := 0.0
	var pull := 5.0
	var most := PI * 0.5
	var hops := 0
	var left := 6.0
	var sunk := 0.0

## Shows it broken from now on. Whatever lay on it has nothing to lie on any more.
signal broke(p: SimWorld.Prop)

var grenades: GrenadeViews
var water: WaterViews
var shown_broken := 0 ## for tests
var _world: SimWorld
var _effects: Effects
var _pieces: MapPieces
var _links: LinkViews ## chain-link fences look after themselves
var _look: MapLook
var _meshes: Array[Array] = [] ## for each surface: the meshes that have it, two for the houses' gardens
var _surface := PackedInt32Array()
var _plans: Array[Plan] = []
var _job := -1
var _stage := PackedByteArray() ## what each thing looks like right now
var _waiting: Array[Change] = []
var _to_make: Array[Change] = []
var _shards: Array[Shard] = []
var _toppled: Array[Topple] = []
var _materials: Array[Material] = []
var _quality := 2
var _bare: MapBareLight
var _bare_meshes: Array[Array] = [] ## for each of its surfaces: [mesh, surface, offset, stride]
var _gone: Image ## which spots of the light map come from the bare one
var _gone_map: ImageTexture
var _gone_changed := false
var _wall: ShaderMaterial
var _loud := 0


func setup(map: GameMap, world: SimWorld, effects: Effects) -> void:
	_world = world
	_effects = effects
	_stage.resize(world.props.size())
	if world.props.is_empty() or DisplayServer.get_name() == "headless" or map.pieces_path == "":
		return
	for n in map.get_children():
		if n is MapLook:
			_look = n
	if _look == null:
		return
	_pieces = load(map.pieces_path)
	for name_ in _pieces.surfaces:
		var node := _look.get_node_or_null(name_.get_slice("/", 0)) as MeshInstance3D
		var list: Array[RID] = []
		if node != null:
			list.append(node.mesh.get_rid())
			if _look.other_side.has(String(node.name)):
				list.append((_look.other_side[String(node.name)] as Mesh).get_rid())
		_meshes.append(list)
		_surface.append(int(name_.get_slice("/", 1)))
	_links = LinkViews.new()
	add_child(_links)
	_links.setup(world)
	_load_bare_light(map)
	for file: String in ["props", "signs", "leaves"]:
		_materials.append(load("res://textures/%s.tres" % file))
	for i in _pieces.things.size() / 4:
		_plans.append(Plan.new())
	_job = WorkerThreadPool.add_task(_plan_all, false, "pieces of breakable things")


func _exit_tree() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
	# The meshes may be used again for the next match.
	for i in _stage.size():
		if _stage[i] > 0:
			_shape(i, 0, Vector3.FORWARD)
	if _wall != null:
		_wall.set_shader_parameter("gone_map", null)


# --- Messages --------------------------------------------------------------------------------


func on_hit(b: StreamPeerBuffer) -> void:
	var tick := b.get_u32()
	var mine := b.get_u8() == 1
	for i in b.get_u8():
		var c := Change.new()
		c.tick = 0 if mine else tick
		c.id = b.get_u16()
		c.stage = mini(b.get_u8(), Breakable.BROKEN)
		var way := b.get_u8() / 255.0 * TAU
		c.dir = Vector3(sin(way), 0.0, cos(way))
		c.force = b.get_u8() / 255.0
		var p := _world.get_prop(c.id)
		if p == null:
			continue
		if c.stage == Breakable.BROKEN:
			# People and bullets get through right away, even if the pieces are still to fly.
			_world.set_prop(p, true, tick)
			p.broken_by = -1 if mine else 0
			if grenades != null:
				grenades.loosen(p)
		_waiting.append(c)


## The state of everything at once: a new match, or we just joined.
func on_all(b: StreamPeerBuffer) -> void:
	_waiting.clear()
	_to_make.clear()
	_forget_pieces()
	var now := {}
	for i in b.get_u16():
		var id := b.get_u16()
		now[id] = mini(b.get_u8(), Breakable.BROKEN)
	for p in _world.props:
		var stage: int = now.get(p.id, 0)
		if p.broken and stage != Breakable.BROKEN:
			_effects.clear_marks(mark_key(p.id))
		_world.set_prop(p, stage == Breakable.BROKEN)
		if _stage[p.id - 1] != stage:
			_shape(p.id - 1, stage, Vector3.FORWARD)


## How battered it is by the last news about it, even if that isn't on the screen yet.
func stage_of(i: int) -> int:
	var out := int(_stage[i]) if i < _stage.size() else 0
	for c in _waiting:
		if c.id == i + 1:
			out = maxi(out, c.stage)
	return out


## Bullet holes in something carry this number, so they can go together with it.
static func mark_key(id: int) -> int:
	return 1000 + id


func update(view_tick: float, dt: float) -> void:
	_quality = clampi(int(Settings.num("quality")), 0, 2)
	_loud = 0
	var i := 0
	while i < _waiting.size():
		var c := _waiting[i]
		if view_tick >= c.tick:
			_waiting.remove_at(i)
			_change(c)
		else:
			i += 1
	var until := Time.get_ticks_usec() + AT_ONCE
	while not _to_make.is_empty() and Time.get_ticks_usec() < until:
		_fall_apart(_to_make.pop_front())
	_move_shards(dt)
	_move_toppled(dt)
	if _gone_changed:
		_gone_changed = false
		_gone_map.update(_gone)


func _change(c: Change) -> void:
	var i := c.id - 1
	if c.stage <= _stage[i]:
		return
	var p := _world.get_prop(c.id)
	if c.stage < Breakable.BROKEN:
		_shape(i, c.stage, c.dir)
		_debris(p, c, 0.35)
		_noise(p, true)
		return
	shown_broken += 1
	_effects.clear_marks(mark_key(c.id))
	_shape(i, c.stage, c.dir)
	_let_go(p)
	_effects.let_go(p)
	broke.emit(p)
	_debris(p, c, 1.0)
	_noise(p, false)
	if _pieces != null:
		_to_make.append(c)


# --- In the big mesh ----------------------------------------------------------------------------


static func _random(a: int, b: int) -> float:
	return Ballistics._hash01(a * 7919 + b * 104729 + 17)


## Makes something look whole, battered or gone, by moving its corners in the city's mesh.
func _shape(i: int, stage: int, dir: Vector3) -> void:
	if _pieces == null or _world.props[i].def.sheer:
		_stage[i] = stage
		if _links != null:
			_links.show_stage(i, stage, dir)
		return
	if _stage[i] == Breakable.BROKEN and stage != Breakable.BROKEN:
		_show_light(i, false)
	_stage[i] = stage
	var first := _pieces.things[i * 4 + 2]
	var count := _pieces.things[i * 4 + 3]
	var corners := _pieces.corners.slice(first, first + count)
	if stage == Breakable.BROKEN:
		corners.fill(_world.props[i].place.origin)
		_show_light(i, true)
	elif stage > 0:
		_batter(i, stage, dir, corners)
	# Runs next to each other go in one piece.
	var run := _pieces.things[i * 4]
	var end := run + _pieces.things[i * 4 + 1]
	while run < end:
		var o := run * 5
		var surface := _pieces.runs[o]
		var from := _pieces.runs[o + 1]
		var long := _pieces.runs[o + 2]
		var here := _pieces.runs[o + 4] - first
		run += 1
		while run < end and _pieces.runs[run * 5] == surface and _pieces.runs[run * 5 + 1] == from + long:
			long += _pieces.runs[run * 5 + 2]
			run += 1
		var data := corners.slice(here, here + long).to_byte_array()
		for mesh: RID in _meshes[surface]:
			RenderingServer.mesh_surface_update_vertex_region(mesh, _surface[surface], from * 12, data)


## Crooked boards, missing slats, dents and a lean.
func _batter(i: int, stage: int, dir: Vector3, corners: PackedVector3Array) -> void:
	_wait_for_plans()
	var p := _world.props[i]
	var plan := _plans[i]
	var bad := float(stage)
	var lean := Basis(Vector3.UP.cross(dir).normalized(), deg_to_rad((2.0 if p.def.falls else 1.0) * bad * bad)) if not p.def.bridge else Basis.IDENTITY
	var base := p.place.origin
	var fence := p.def.group == "fences"
	var turns: Array[Basis] = []
	var moves := PackedVector3Array()
	var gone := PackedByteArray()
	var biggest := 0.001
	for s in plan.spans:
		biggest = maxf(biggest, s)
	for k in plan.centers.size():
		var luck := _random(i, k)
		var small := plan.spans[k] < biggest * 0.98 or fence
		var loose := not p.def.falls and luck < (0.22 if not p.def.bridge else 0.13) * bad and small
		gone.append(1 if loose and stage == 2 and luck < 0.20 and (plan.spans[k] < biggest * 0.6 or fence) and plan.centers.size() > 4 else 0)
		if loose:
			var axis := p.place.basis.z if fence else Vector3(_random(i, k + 50) - 0.5, _random(i, k + 90) - 0.5, _random(i, k + 130) - 0.5).normalized()
			turns.append(Basis(axis, deg_to_rad((_random(i, k + 170) - 0.5) * 14.0 * bad)))
			moves.append(dir * 0.02 * bad)
		else:
			turns.append(Basis.IDENTITY)
			moves.append(Vector3.ZERO)
	var dent := 0.022 * bad if p.def.stuff == Breakable.Stuff.METAL and p.size > 0.35 and p.bounds.size.y < 2.2 else 0.0
	for c in corners.size():
		var k := plan.part_of[c]
		var v := corners[c]
		if gone[k]:
			corners[c] = plan.centers[k]
			continue
		v = plan.centers[k] + turns[k] * (v - plan.centers[k]) + moves[k]
		if dent > 0.0:
			# The same push for corners that share a place, so nothing tears open.
			var q := Vector3i((corners[c] * 6.0).round())
			v += (p.middle - v) * dent * 6.0 * maxf(_random(q.x * 31 + q.z, q.y) - 0.35, 0.0)
		corners[c] = base + lean * (v - base)


# --- The light behind it ------------------------------------------------------------------------


func _load_bare_light(map: GameMap) -> void:
	if map.bare_path == "":
		return
	_bare = load(map.bare_path)
	_gone = Image.create(_bare.cells_across, _bare.cells_down, false, Image.FORMAT_RG8)
	_gone_map = ImageTexture.create_from_image(_gone)
	for name_ in _bare.surfaces:
		var node := _look.get_node_or_null(name_.get_slice("/", 0)) as MeshInstance3D
		var k := int(name_.get_slice("/", 1))
		var list: Array = []
		if node != null:
			var both: Array[ArrayMesh] = [node.mesh]
			if _look.other_side.has(String(node.name)):
				both.append(_look.other_side[String(node.name)])
			for m in both:
				var format := m.surface_get_format(k)
				var count := m.surface_get_array_len(k)
				list.append([m.get_rid(), k, RenderingServer.mesh_surface_get_format_offset(format, count, Mesh.ARRAY_CUSTOM1), RenderingServer.mesh_surface_get_format_attribute_stride(format, count)])
		_bare_meshes.append(list)
	for n in _look.get_children():
		if n is MeshInstance3D and _wall == null:
			var mesh := (n as MeshInstance3D).mesh
			for k in mesh.get_surface_count():
				var m := mesh.surface_get_material(k) as ShaderMaterial
				if m != null and m.shader.resource_path.ends_with("world.gdshader"):
					_wall = m
	if _wall != null:
		_wall.set_shader_parameter("bare_map", _bare.light)
		_wall.set_shader_parameter("dark_map", _bare.dark)
		_wall.set_shader_parameter("gone_map", _gone_map)


## Takes the shadow of something off the floor and the wall behind it, or puts it back. If it was a lamp,
## its light goes out too.
func _show_light(i: int, gone: bool) -> void:
	if _bare == null:
		return
	for c in range(_bare.first_cell[i], _bare.first_cell[i + 1]):
		_mark_gone(_bare.cells[c], 0, gone)
	for c in range(_bare.first_lamp_cell[i], _bare.first_lamp_cell[i + 1]):
		_mark_gone(_bare.lamp_cells[c], 1, gone)
	var data := PackedByteArray()
	data.resize(4)
	for k in range(_bare.first_corner[i], _bare.first_corner[i + 1], 4):
		data.encode_s32(0, _bare.corners[k + (3 if gone else 2)])
		for m: Array in _bare_meshes[_bare.corners[k]]:
			RenderingServer.mesh_surface_update_attribute_region(m[0], m[1], _bare.corners[k + 1] * int(m[3]) + int(m[2]), data)


func _mark_gone(cell: int, channel: int, gone: bool) -> void:
	var at := Vector2i(cell % _bare.cells_across, cell / _bare.cells_across)
	var now := _gone.get_pixelv(at)
	now[channel] = 1.0 if gone else 0.0
	_gone.set_pixelv(at, now)
	_gone_changed = true


# --- Pieces -----------------------------------------------------------------------------------------


func _wait_for_plans() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1


func _plan_all() -> void:
	for i in _plans.size():
		_plan(i, _plans[i])


## Runs in the background, so it only touches its own plan.
func _plan(i: int, plan: Plan) -> void:
	var first := _pieces.things[i * 4 + 2]
	var count := _pieces.things[i * 4 + 3]
	plan.part_of.resize(count)
	var run := _pieces.things[i * 4]
	var parts := 0
	for r in range(run, run + _pieces.things[i * 4 + 1]):
		var part := _pieces.runs[r * 5 + 3]
		parts = maxi(parts, part + 1)
		var here := _pieces.runs[r * 5 + 4] - first
		for c in range(here, here + _pieces.runs[r * 5 + 2]):
			plan.part_of[c] = part
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	low.resize(parts)
	high.resize(parts)
	low.fill(Vector3.INF)
	high.fill(-Vector3.INF)
	for c in count:
		var k := plan.part_of[c]
		var v := _pieces.corners[first + c]
		low[k] = low[k].min(v)
		high[k] = high[k].max(v)
	plan.color = Color8(_pieces.colors[first * 4], _pieces.colors[first * 4 + 1], _pieces.colors[first * 4 + 2])
	var all := AABB(low[0], Vector3.ZERO)
	for k in parts:
		plan.centers.append((low[k] + high[k]) * 0.5)
		plan.spans.append((high[k] - low[k]).length())
		all = all.expand(low[k]).expand(high[k])
	# Parts next to each other stay together: sorted along the longest side and cut into equal shares.
	var p := _world.props[i]
	var group := PackedInt32Array()
	group.resize(parts)
	var pieces := 1
	if not p.def.falls:
		pieces = clampi(mini(parts, PARTS), 1, maxi(1, 9000 / maxi(count, 1)))
		var along := all.size.max_axis_index()
		if p.def.group == "fences":
			var side := p.place.basis.x
			along = Vector3.AXIS_X if absf(side.x) > absf(side.z) else Vector3.AXIS_Z
		if p.def.bridge: # bay by bay: the deck, both sides and the roof each for themselves
			pieces = BAYS * 4
			for k in parts:
				var q := p.to_local * plan.centers[k]
				var bay := clampi(int((q.x - p.bounds.position.x) / p.bounds.size.x * BAYS), 0, BAYS - 1)
				group[k] = bay * 4 + (0 if q.y < 0.2 else (3 if q.y > 2.25 else (1 if q.z < 0.0 else 2)))
		var order := range(parts) if not p.def.bridge else []
		order.sort_custom(func(a: int, b: int) -> bool: return plan.centers[a][along] < plan.centers[b][along])
		for n in order.size():
			group[order[n]] = mini(n * pieces / parts, pieces - 1)
	for g in pieces:
		plan.triangles.append([PackedInt32Array(), PackedInt32Array(), PackedInt32Array()])
	# Which material each corner has: they come in that order.
	var ends: Array[int] = [0, 0, 0]
	for r in range(run, run + _pieces.things[i * 4 + 1]):
		var look := _pieces.looks[_pieces.runs[r * 5]]
		ends[look] = maxi(ends[look], _pieces.runs[r * 5 + 4] - first + _pieces.runs[r * 5 + 2])
	ends[1] = maxi(ends[1], ends[0])
	for t in range(_pieces.first_triangle[i], _pieces.first_triangle[i + 1], 3):
		var a := _pieces.triangles[t] - first
		var look := 0 if a < ends[0] else (1 if a < ends[1] else 2)
		if p.def.name == "crate" and plan.spans[plan.part_of[a]] > p.size * 1.6 and parts > 4:
			continue # the dark box inside a crate: only its boards fly around
		var list: PackedInt32Array = plan.triangles[group[plan.part_of[a]]][look]
		list.append(a)
		list.append(_pieces.triangles[t + 1] - first)
		list.append(_pieces.triangles[t + 2] - first)
	for g in pieces:
		var box := AABB()
		var any := false
		for k in parts:
			if group[k] == g:
				box = AABB(low[k], high[k] - low[k]) if not any else box.merge(AABB(low[k], high[k] - low[k]))
				any = true
		plan.middles.append(box.get_center())
		plan.sizes.append(box.size)


func _mesh_of(i: int, g: int) -> ArrayMesh:
	var plan := _plans[i]
	var swap: bool = _look._swapped
	if plan.meshes.is_empty() or plan.swapped != swap:
		plan.meshes.clear()
		plan.meshes.resize(plan.middles.size())
		plan.swapped = swap
	if plan.meshes[g] == null:
		var first := _pieces.things[i * 4 + 2]
		var last := first + _pieces.things[i * 4 + 3]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _pieces.corners.slice(first, last)
		a[Mesh.ARRAY_NORMAL] = _pieces.normals.slice(first, last)
		a[Mesh.ARRAY_TEX_UV] = _pieces.uvs.slice(first, last)
		var raw := (_pieces.other_colors if swap else _pieces.colors).slice(first * 4, last * 4)
		var colors := PackedColorArray()
		for c in range(0, raw.size(), 4):
			colors.append(Color8(raw[c], raw[c + 1], raw[c + 2], raw[c + 3]))
		a[Mesh.ARRAY_COLOR] = colors
		var info := _pieces.info.slice(first * 4, last * 4)
		if _world.props[i].def.group == "lights": # it goes out
			for c in range(2, info.size(), 4):
				info[c] = 0
		a[Mesh.ARRAY_CUSTOM0] = info
		a[Mesh.ARRAY_CUSTOM1] = _pieces.light.slice(first * 4, last * 4)
		var m := ArrayMesh.new()
		for look in 3:
			var t: PackedInt32Array = plan.triangles[g][look]
			if not t.is_empty():
				a[Mesh.ARRAY_INDEX] = t
				m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
				m.surface_set_material(m.get_surface_count() - 1, _materials[look])
		plan.meshes[g] = m
	return plan.meshes[g]


func _node(i: int, g: int) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = _mesh_of(i, g)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(n)
	return n


func _fall_apart(c: Change) -> void:
	_wait_for_plans()
	var i := c.id - 1
	var p := _world.props[i]
	if p.def.falls:
		_tip_over(p, c)
		return
	var plan := _plans[i]
	for g in plan.middles.size():
		if _quality == 0 and g % 2 == 1:
			continue
		if plan.triangles[g][0].is_empty() and plan.triangles[g][1].is_empty() and plan.triangles[g][2].is_empty():
			continue
		var s := Shard.new()
		s.node = _node(i, g)
		s.middle = plan.middles[g]
		s.pos = s.middle
		var size := plan.sizes[g]
		if p.def.name in ["dumpster", "ac_unit"] and size.y > p.bounds.size.y * 0.5:
			s.squash = 0.45 # nearly flat
		var heavy := 1.0 + size.x * size.y * size.z * 14.0 if not p.def.bridge else randf_range(2.0, 4.0)
		s.vel = (c.dir * lerpf(1.0, 6.5, c.force) * randf_range(0.7, 1.3) + (s.middle - p.middle) * randf_range(1.0, 2.5) + Vector3(randf_range(-0.8, 0.8), randf_range(0.6, 2.4) + 2.0 * c.force, randf_range(-0.8, 0.8))) / heavy
		s.spin = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * lerpf(2.0, 9.0, c.force) / heavy
		# Next to a wall it falls away from it, without much tumbling.
		for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			if _world.ray_fixed(s.pos, s.pos + side * size.length() * 0.5):
				var out := _world.ray_normal
				s.spin *= 0.4
				s.vel += out * (maxf(-s.vel.dot(out), 0.0) + minf(2.2 * (size.length() * 0.5 - s.pos.distance_to(_world.ray_pos)), 2.0))
		# The thinnest side ends up at the top.
		var thin := size.min_axis_index()
		s.half = size[thin] * 0.5
		if s.squash < 1.0:
			thin = Vector3.AXIS_Y
			s.half = size.y * 0.5 * s.squash
		s.reach = Vector2(size.x, size.z) * 0.5
		s.tall = size.y * 0.5
		if thin == Vector3.AXIS_X:
			s.tip = Basis(Vector3.BACK, PI * 0.5)
			s.reach.x = size.y * 0.5
		elif thin == Vector3.AXIS_Z:
			s.tip = Basis(Vector3.RIGHT, PI * 0.5)
			s.reach.y = size.y * 0.5
		s.yaw = randf_range(-0.7, 0.7)
		s.flat = Basis(Vector3.UP, s.yaw) * s.tip
		s.floor_y = _effects._floor_y(s.pos + Vector3(0, 0.1, 0), 9.0)
		s.left = STAY[_quality] * randf_range(0.8, 1.2)
		var level := _world.water_at(Vector3(s.pos.x, s.floor_y, s.pos.z))
		if level > s.floor_y + 0.25 and p.def.stuff != Breakable.Stuff.METAL:
			s.wet = true
			s.floor_y = level - s.half * 2.0 * SWIMS
			s.left += 4.0
		_place(s)
		_shards.append(s)
	for k in _shards.size() - SHARDS[_quality]:
		_shards[k].left = minf(_shards[k].left, 0.4)
	while _shards.size() > SHARDS[_quality] * 2:
		_shards.pop_front().node.queue_free()


func _place(s: Shard) -> void:
	var size := clampf(s.left / 0.4, 0.01, 1.0)
	s.node.transform = Transform3D(s.turn.scaled_local(Vector3(1.0, s.squash, 1.0) * size), s.pos) * Transform3D(Basis.IDENTITY, -s.middle)


func _move_shards(dt: float) -> void:
	var i := 0
	while i < _shards.size():
		var s := _shards[i]
		s.left -= dt
		if s.left <= 0.0:
			s.node.queue_free()
			_shards.remove_at(i)
			continue
		if not s.down:
			s.vel.y -= 14.0 * dt
			var next := s.pos + s.vel * dt
			if _world.ray_world(s.pos, next + s.vel.normalized() * 0.08) and absf(_world.ray_normal.y) < 0.6:
				s.vel = s.vel.bounce(_world.ray_normal) * 0.3 # a wall
			else:
				s.pos = next
			s.turn = (Basis.from_euler(s.spin * dt) * s.turn).orthonormalized()
			if s.vel.y < 0.0 and s.pos.y < s.floor_y + maxf(s.tall, s.half + 0.05):
				# A tall one tips over, it doesn't sink into the floor.
				if s.looks == 2:
					_find_room(s)
				s.turn = s.turn.slerp(s.flat, minf(dt * 9.0, 1.0))
			if s.push != Vector3.ZERO:
				var step := s.push if s.push.length_squared() < 0.0001 else s.push * minf(dt * 12.0, 1.0)
				s.pos += step
				s.push -= step
			if s.pos.y <= s.floor_y + s.half and s.vel.y < 0.0:
				s.pos.y = s.floor_y + s.half
				if s.wet:
					_into_water(s)
				if s.vel.y < -2.2:
					s.vel = Vector3(s.vel.x * 0.5, -s.vel.y * 0.22, s.vel.z * 0.5)
				else:
					s.vel = Vector3(s.vel.x * 0.6, 0.0, s.vel.z * 0.6)
					s.spin *= 0.4
					s.turn = s.turn.slerp(s.flat, minf(dt * 14.0, 1.0))
					if s.vel.length_squared() < 0.02 and s.push == Vector3.ZERO:
						if s.looks > 0:
							_find_room(s) # it may have slid along
						if s.push.length_squared() < 0.0004:
							s.down = true
							s.turn = s.flat
			_place(s)
		elif s.wet: # it bobs up and down, and gets heavier
			s.bob += dt
			s.pos.y += (cos(s.bob * 2.1) * 0.035 * maxf(1.0 - s.bob * 0.15, 0.2) - SINK * minf(s.bob * 0.4, 1.6)) * dt
			_place(s)
		elif s.left < 0.4:
			_place(s)
		i += 1


func _into_water(s: Shard) -> void:
	if water != null and s.vel.y < -1.2 and s.bob <= 0.0:
		s.bob = 0.01
		water.splash(Vector3(s.pos.x, s.floor_y + s.half * 2.0 * SWIMS, s.pos.z), clampf(-s.vel.y * 0.07 * (0.5 + s.reach.length()), 0.15, 0.75))
	s.vel *= 0.35
	s.spin *= 0.5


## A piece comes to rest along a wall, not halfway through it: turns it and says how far it has to move.
func _find_room(s: Shard) -> void:
	s.looks -= 1
	var from := Vector3(s.pos.x, s.floor_y + maxf(s.half, 0.15), s.pos.z)
	var at := from
	var turned := false
	for look in 4:
		var deep := 0.02
		var wall := Vector3.ZERO
		var lie := Basis(Vector3.UP, s.yaw)
		for x in [-1.0, 0.0, 1.0]:
			for z in [-1.0, 0.0, 1.0]:
				var end := at + lie * Vector3(s.reach.x * x, 0.0, s.reach.y * z)
				if (x != 0.0 or z != 0.0) and _world.ray_fixed(at, end) and absf(_world.ray_normal.y) < 0.6:
					var out := Vector3(_world.ray_normal.x, 0.0, _world.ray_normal.z).normalized()
					var far := (_world.ray_pos - end).dot(out)
					if far > deep:
						deep = far
						wall = out
		if wall == Vector3.ZERO:
			break
		if not turned:
			turned = true
			var along := Vector3.UP.cross(wall)
			var yaw := atan2(-along.z, along.x) if s.reach.x >= s.reach.y else atan2(along.x, along.z)
			s.yaw += wrapf(yaw - s.yaw, -PI * 0.5, PI * 0.5) # both ends look the same
			continue
		at += wall * (deep + 0.01)
	s.flat = Basis(Vector3.UP, s.yaw) * s.tip
	s.push = at - from


## Lamps, signs and boxes that stand alone go down in one piece, away from whatever hit them.
func _tip_over(p: SimWorld.Prop, c: Change) -> void:
	var t := fall_of(p, c)
	t.node = _node(p.id - 1, 0) if not p.def.sheer else _links.loose(p.id - 1, c.dir)
	t.left = STAY[_quality] + 1.5
	_toppled.append(t)
	for k in _toppled.size() - TOPPLED[_quality]:
		_toppled[k].left = minf(_toppled[k].left, 0.5)
	while _toppled.size() > TOPPLED[_quality] * 2:
		_toppled.pop_front().node.queue_free()


## Where it stands when it falls, and how far it can go.
func fall_of(p: SimWorld.Prop, c: Change) -> Topple:
	var t := Topple.new()
	t.id = p.id
	t.axis = Vector3.UP.cross(c.dir).normalized()
	var tall := p.bounds.size.y
	var foot := 0.0
	if tall < 2.2: # over its edge
		var local := p.to_local.basis * c.dir
		foot = minf(p.bounds.size.x * 0.5 / maxf(absf(local.x), 0.01), p.bounds.size.z * 0.5 / maxf(absf(local.z), 0.01))
	t.pivot = Vector3(p.middle.x if tall < 2.2 else p.place.origin.x, p.place.origin.y, p.middle.z if tall < 2.2 else p.place.origin.z) + c.dir * foot
	t.pull = 13.0 / maxf(tall, 0.5)
	t.speed = lerpf(0.5, 3.0, c.force) * minf(1.5, 1.4 / maxf(tall * 0.5, 0.4))
	# Against a wall it stops halfway.
	var from := t.pivot + Vector3(0.0, 0.25, 0.0)
	var wide := minf(p.bounds.size.x, p.bounds.size.z) * 0.5 + 0.06
	var ends := _far_ends(p, t.pivot)
	for turn: float in [88.0, 74.0, 60.0, 46.0, 32.0, 18.0, 8.0, 1.0]:
		t.most = deg_to_rad(turn)
		var tip := from + (Vector3.UP * cos(t.most) + c.dir * sin(t.most)) * maxf(tall * 0.95 - 0.25, 0.2)
		if not _world.ray_world(from, tip) and not _world.ray_world(tip, tip + c.dir * wide) and _have_room(ends, t):
			break
	return t


## The outermost corners of what sticks out sideways, like the arm of a street lamp. Seen from the pivot.
func _far_ends(p: SimWorld.Prop, pivot: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for list: Array in [[p.boxes, p.halves], [p.part_boxes, p.part_halves]]:
		for i: int in list[0].size():
			var box: Transform3D = (list[0][i] as Transform3D).affine_inverse()
			for k in 8:
				var half: Vector3 = list[1][i]
				var v := box * (half * Vector3(1 if k & 1 else -1, 1 if k & 2 else -1, 1 if k & 4 else -1)) - pivot
				if v.y > 0.3 and Vector2(v.x, v.z).length() > 0.35:
					out.append(v)
	return out


func _have_room(ends: PackedVector3Array, t: Topple) -> bool:
	var tilt := Basis(t.axis, t.most)
	for v in ends:
		if _world.ray_fixed(t.pivot + tilt * Vector3(0.0, v.y, 0.0), t.pivot + tilt * v) and _world.ray_pos.distance_to(t.pivot + tilt * v) > 0.1:
			return false
	return true


func _move_toppled(dt: float) -> void:
	var i := 0
	while i < _toppled.size():
		var t := _toppled[i]
		t.left -= dt
		if t.left <= 0.0:
			t.node.queue_free()
			_toppled.remove_at(i)
			continue
		if t.angle < t.most or t.speed < 0.0:
			t.speed += t.pull * sin(maxf(t.angle, 0.08)) * dt
			t.angle += t.speed * dt
			if t.angle >= t.most:
				t.angle = t.most
				t.hops += 1
				if t.hops == 1:
					_land(t)
				t.speed = -t.speed * 0.22 if t.hops < 3 else 0.0
		if t.left < 0.8:
			t.sunk += dt * 0.9
		t.node.transform = Transform3D(Basis.IDENTITY, t.pivot - Vector3(0.0, t.sunk, 0.0)) * Transform3D(Basis(t.axis, t.angle), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -t.pivot)
		i += 1


func _land(t: Topple) -> void:
	var p := _world.get_prop(t.id)
	var tall := p.bounds.size.y
	var tip := t.pivot + (Vector3.UP * cos(t.most) + t.axis.cross(Vector3.UP) * sin(t.most)) * tall * 0.8
	_effects.dust(tip, 4, 0.3)
	if p.def.stuff == Breakable.Stuff.METAL:
		_effects.sparks(tip + Vector3(0, 0.05, 0), 6)
		Sfx.play_at("metal_fall", tip, -1.0 if tall > 2.0 else -6.0, clampf(1.5 - tall * 0.15, 0.75, 1.5), 0.08)
	else:
		Sfx.play_at("wood_break2", tip, -6.0, 0.8, 0.08)
	if p.def.group == "lights":
		Sfx.play_at("glass_break1", tip, -5.0, 1.2, 0.08)


## Pieces of other things that lay on it, or leaned against it, fall further.
func _let_go(p: SimWorld.Prop) -> void:
	for s in _shards:
		var y := _world.sunk(p, Vector3(s.pos.x, s.floor_y, s.pos.z)).y
		if y < s.floor_y - 0.02:
			s.floor_y = y
			s.down = false
			s.looks = maxi(s.looks, 1)
	for t in _toppled:
		var up := Vector3.UP * cos(t.most) + t.axis.cross(Vector3.UP) * sin(t.most)
		var tall := _world.get_prop(t.id).bounds.size.y
		for k in range(1, 9):
			if t.id != p.id and p.distance_to(t.pivot + up * tall * k / 8.0) < 0.3:
				var c := Change.new()
				c.dir = t.axis.cross(Vector3.UP)
				var most := fall_of(_world.get_prop(t.id), c).most
				if most > t.most:
					t.most = most
					t.hops = 0
				break


func _forget_pieces() -> void:
	for s in _shards:
		s.node.queue_free()
	_shards.clear()
	for t in _toppled:
		t.node.queue_free()
	_toppled.clear()


# --- Chips, dust and noise ---------------------------------------------------------------------------


func _debris(p: SimWorld.Prop, c: Change, much: float) -> void:
	var color := Color(0.62, 0.47, 0.30)
	if _pieces != null and _job < 0 and not p.def.sheer:
		color = _plans[p.id - 1].color
	match p.def.stuff:
		Breakable.Stuff.METAL:
			color = color.lerp(Color(0.60, 0.61, 0.63), 0.4)
		Breakable.Stuff.PLANT:
			color = Color(0.45, 0.62, 0.30)
	_effects.break_up(p.place, p.bounds, c.dir, color, p.def.stuff, much * clampf(0.35 + p.size * 0.6, 0.4, 1.3), c.force)
	if p.def.group == "lights" and c.stage == Breakable.BROKEN:
		_effects.sparks(p.place * Vector3(0.0, p.bounds.end.y * 0.95, 0.0), 10)
		_effects.flash(p.place * Vector3(0.0, p.bounds.end.y * 0.95, 0.0), Color(1.0, 0.93, 0.75), 3.0, 6.0, 0.12)


func _noise(p: SimWorld.Prop, only_damaged: bool) -> void:
	_loud += 1
	if _loud > 4: # a big blast: nobody hears single crates in that
		return
	var quiet := -9.0 if only_damaged else 0.0
	var pitch := clampf(1.35 - p.size * 0.3, 0.7, 1.35)
	if p.def.sheer:
		Sfx.play_at("chain_hit" if only_damaged else "chain_break", p.middle, -3.0 if only_damaged else 0.0, 1.0, 0.08)
		return
	match p.def.stuff:
		Breakable.Stuff.TIMBER: # a bridge gives way: heavy, and in more than one place
			for k in (1 if only_damaged else 4):
				Sfx.play_at("wood_break%d" % (1 + k % 2), p.place * Vector3((k - 1.5) * p.bounds.size.x * 0.22, 0.5, 0.0) if not only_damaged else p.middle, quiet * 0.5 + 3.0, 0.62 + 0.07 * k, 0.1)
		Breakable.Stuff.WOOD:
			Sfx.play_at("wood_break%d" % randi_range(1, 2), p.middle, quiet, pitch, 0.08)
		Breakable.Stuff.METAL:
			Sfx.play_at("metal_break", p.middle, quiet - 1.0, pitch, 0.08)
		_:
			Sfx.play_at("soft_break", p.middle, quiet - 2.0, pitch, 0.1)


## Shows one of each behind the loading screen, so that the first broken fence doesn't cause a hitch.
func warm_up(at: Vector3) -> void:
	if _pieces == null:
		return
	_wait_for_plans()
	var seen := {}
	for p in _world.props:
		var what: int = p.def.stuff if not p.def.sheer else -1
		if not seen.has(what):
			seen[what] = true
			var n := _node(p.id - 1, 0) if not p.def.sheer else _links.loose(p.id - 1, Vector3.FORWARD)
			n.position = at - (_plans[p.id - 1].middles[0] if not p.def.sheer else p.middle)
			get_tree().create_timer(1.0).timeout.connect(n.queue_free)
