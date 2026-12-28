class_name Effects
extends Node3D
## Smoke, fire, sparks, tracers, bullet holes, empty shells and flying bits. Everything is
## created once at the start and reused, so a big fight doesn't cause stutter.

## One per MapSolids.Surface: concrete, wood, tile, carpet, grass, metal, glass, dirt, soft.
const SURFACE_COLORS: Array[Color] = [Color(0.74, 0.73, 0.70), Color(0.62, 0.45, 0.28), Color(0.90, 0.88, 0.84), Color(0.55, 0.42, 0.38),
	Color(0.36, 0.42, 0.20), Color(0.55, 0.56, 0.58), Color(0.85, 0.93, 0.97), Color(0.48, 0.38, 0.27), Color(0.80, 0.76, 0.70)]
const MARK_KINDS: Array[int] = [0, 1, 4, 6, -1, 2, 3, -1, 6]
const WET := Color(0.78, 0.86, 0.89)
## Room for everything that flies around, on the largest map.
const EVERYWHERE := AABB(Vector3(-190, -20, -140), Vector3(380, 100, 280))
const MAX_BITS := 260
const MAX_PUFFS := 150
const MAX_STREAKS := 160
const MAX_MARKS := 200
const MAX_SHELLS := 40
const MAX_BODIES := 7

class Bit:
	var pos: Vector3
	var vel: Vector3
	var spin: Vector3
	var angle: Vector3
	var size: Vector3
	var life: float
	var total: float
	var gravity: float
	var floor_y := -99.0
	var color: Color

class Puff:
	var pos: Vector3
	var vel: Vector3
	var size: float
	var grow: float
	var life: float
	var total: float
	var turn: float
	var spin: float
	var picture: float
	var heat: float
	var slow := 2.5
	var color: Color

class Streak:
	var from: Vector3
	var to: Vector3
	var vel := Vector3.ZERO ## sparks move, tracers run from "from" to "to"
	var life: float
	var total: float
	var width: float
	var color: Color

class Flash:
	var light: OmniLight3D
	var age := 9.0
	var time := 0.1
	var energy := 1.0

class Muzzle:
	var node: MeshInstance3D
	var left := 0.0

var world: SimWorld ## to let shells and big bits land on the floor
var amount := 1.0 ## less of everything on low settings
var _bits: Array[Bit] = []
var _bit_mesh: MultiMesh
var _shells: Array[Bit] = []
var _shell_mesh: MultiMesh
var _puffs: Array[Puff] = []
var _puff_mesh: MultiMesh
var _streaks: Array[Streak] = []
var _streak_mesh: MultiMesh
var _marks: MultiMesh
var _mark_next := 0
var _mark_count := 0
var _mark_pane := PackedInt32Array() ## which window or breakable thing a mark is on, 0 = none
var _floor_key := 0 ## the same for the floor that was found last
var _flashes: Array[Flash] = []
var _flash_next := 0
var _muzzles: Array[Muzzle] = []
var _muzzle_next := 0
var _bodies: Array[FallenBody] = []


func _ready() -> void:
	_bit_mesh = _multi(_chip(), _shader("bits"), MAX_BITS, true, true, false)
	_shell_mesh = _multi(load("res://models/shell.res"), _shader("bits"), MAX_SHELLS, false, true, false)
	var puff := _shader("puff")
	puff.set_shader_parameter("puffs", load("res://textures/puffs.png"))
	_puff_mesh = _multi(_square(), puff, MAX_PUFFS, false, true, true)
	_streak_mesh = _multi(_square(), _shader("streak"), MAX_STREAKS, false, true, false)
	var mark := _shader("marks")
	mark.set_shader_parameter("marks", load("res://textures/marks.png"))
	mark.render_priority = -1
	_marks = _multi(_square(), mark, MAX_MARKS, false, false, true)
	_mark_pane.resize(MAX_MARKS)
	for i in 6:
		var f := Flash.new()
		f.light = OmniLight3D.new()
		f.light.visible = false
		f.light.shadow_enabled = false
		add_child(f.light)
		_flashes.append(f)
	var glare := _shader("flash")
	for i in 10:
		var m := Muzzle.new()
		m.node = MeshInstance3D.new()
		m.node.mesh = _square()
		m.node.material_override = glare
		m.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.node.visible = false
		add_child(m.node)
		_muzzles.append(m)


func _shader(file: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % file)
	return m


func _square() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	return q


## A rough little splinter: a box with uneven corners.
func _chip() -> ArrayMesh:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var a := box.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size():
		var p := v[i]
		v[i] = p * Vector3(1.0 - 0.35 * absf(p.y + 0.3), 1.0 - 0.3 * absf(p.x - 0.2), 1.0 - 0.4 * absf(p.x + p.y) * 0.7)
	a[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _multi(mesh: Mesh, mat: Material, count: int, shadows: bool, colors: bool, extra: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.use_custom_data = extra
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	mm.custom_aabb = EVERYWHERE
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return mm


## Everybody lying on the ground right now.
func fallen() -> Array[FallenBody]:
	_forget_bodies()
	return _bodies


## They go away by themselves after a while.
func _forget_bodies() -> void:
	for i in range(_bodies.size() - 1, -1, -1):
		if not is_instance_valid(_bodies[i]) or _bodies[i].is_queued_for_deletion():
			_bodies.remove_at(i)


# --- Things the game asks for -----------------------------------------------------------

func tracer(from: Vector3, to: Vector3, heavy := false, thin := false, fire := false) -> void:
	var length := from.distance_to(to)
	if length < 1.0:
		return
	var color := Color(1.0, 0.80, 0.42, 1.0 if not thin else 0.45) if not fire else Color(1.0, 0.34, 0.08)
	var s := _streak(color, clampf(length / 280.0, 0.05, 0.2) * (1.0 if not fire else 1.8), 0.09 if fire else (0.045 if heavy else (0.016 if thin else 0.026)))
	if s != null:
		s.from = from
		s.to = to


## Bullet hitting a wall.
func impact(pos: Vector3, normal: Vector3, surface := 0, full := true, on_door := false, pane := 0) -> void:
	surface = clampi(surface, 0, SURFACE_COLORS.size() - 1)
	var color := SURFACE_COLORS[surface]
	var hard := surface in [MapSolids.Surface.CONCRETE, MapSolids.Surface.TILE, MapSolids.Surface.METAL, MapSolids.Surface.GLASS]
	var metal := surface == MapSolids.Surface.METAL
	for i in _n(4 if full else 1):
		_bit(pos + normal * 0.03, normal * randf_range(1.5, 4.0) + _scatter(1.6), Vector3(1, randf_range(0.5, 1), randf_range(0.4, 0.8)) * randf_range(0.014, 0.034), color.darkened(randf() * 0.35), randf_range(0.25, 0.5))
	if full:
		# Small and quickly gone, so a long burst doesn't end up in a cloud.
		_puff(pos + normal * 0.05, normal * randf_range(0.4, 0.8), 0.12, 0.45, Color(color.lightened(0.1), 0.38), randf_range(0.20, 0.32))
	if hard:
		for i in _n((5 if metal else 2) if full else 1):
			_spark(pos + normal * 0.02, normal * randf_range(2.0, 6.0) + _scatter(3.0), randf_range(0.08, 0.2))
	var kind := MARK_KINDS[surface]
	if kind >= 0 and not on_door:
		var up := Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT
		var turn := 0.0 if surface == MapSolids.Surface.WOOD else randf() * TAU
		_mark(Transform3D(Basis.looking_at(-normal, up) * Basis(Vector3.BACK, turn), pos + normal * 0.006), randf_range(0.085, 0.12) * (1.7 if surface == MapSolids.Surface.GLASS else 1.0), kind, 1.0, pane)


## Where a bullet comes out at the back of something thin.
func exit_hole(pos: Vector3, dir: Vector3, surface: int, full := true) -> void:
	var color := SURFACE_COLORS[clampi(surface, 0, SURFACE_COLORS.size() - 1)]
	for i in _n(4 if full else 1):
		_bit(pos, dir * randf_range(2.0, 6.0) + _scatter(1.2), Vector3(0.6, randf_range(1.0, 2.6), 0.5) * randf_range(0.012, 0.026) if surface == MapSolids.Surface.WOOD else Vector3.ONE * randf_range(0.012, 0.024), color.darkened(randf() * 0.3), randf_range(0.25, 0.5))
	if surface == MapSolids.Surface.METAL:
		for i in _n(3 if full else 1):
			_spark(pos, dir * randf_range(3.0, 8.0) + _scatter(1.5), randf_range(0.08, 0.2))


## Something falls into the water: a crown of drops and a bit of spray. "strength" 1 is a person.
func splash(at: Vector3, strength: float) -> void:
	for i in _n(roundi(lerpf(4.0, 34.0, strength))):
		var a := randf() * TAU
		var out := Vector3(cos(a), 0.0, sin(a))
		_bit(at + out * randf_range(0.04, 0.38) * strength, out * randf_range(0.3, 2.4) * lerpf(0.7, 1.3, strength) + Vector3(0.0, randf_range(1.6, 4.8) * lerpf(0.75, 1.1, strength), 0.0),
			Vector3.ONE * randf_range(0.011, 0.028) * lerpf(0.9, 1.5, strength), WET.darkened(randf() * 0.25), randf_range(0.3, 0.75))
	for i in _n(roundi(lerpf(1.0, 7.0, strength))):
		_puff(at + _scatter(0.25 * strength) + Vector3(0.0, 0.08, 0.0), Vector3(randf_range(-0.8, 0.8), randf_range(1.0, 2.8), randf_range(-0.8, 0.8)) * lerpf(0.6, 1.2, strength), lerpf(0.12, 0.42, strength), lerpf(0.3, 0.9, strength), Color(WET, 0.42), randf_range(0.22, 0.45))


## Something went off under water: a column of it goes up and comes down again.
func water_burst(at: Vector3, radius: float) -> void:
	var k := radius / 4.2
	flash(at + Vector3(0.0, 0.4, 0.0), Color(1.0, 0.85, 0.65), 3.0, radius * 2.0, 0.15)
	for i in _n(14):
		var v := _scatter(1.0)
		_puff(at + Vector3(v.x, 0.0, v.z) * 0.5 * k, Vector3(v.x * 1.6, randf_range(4.0, 9.5), v.z * 1.6) * k, randf_range(0.7, 1.3) * k, 1.4 * k, Color(WET, 0.72), randf_range(0.45, 0.85), 0.0, 3.0)
	for i in _n(8):
		var a := randf() * TAU
		_puff(at + Vector3(0.0, 0.1, 0.0), Vector3(cos(a), 0.25, sin(a)) * randf_range(3.0, 6.0) * k, 0.8 * k, 1.3 * k, Color(WET, 0.45), randf_range(0.4, 0.7), 0.0, 4.0)
	for i in _n(46):
		var a := randf() * TAU
		_bit(at, Vector3(cos(a) * randf_range(0.4, 3.6), randf_range(4.0, 11.0), sin(a) * randf_range(0.4, 3.6)) * k, Vector3.ONE * randf_range(0.02, 0.05), WET.darkened(randf() * 0.25), randf_range(0.8, 1.7))


## Chips and dust from something that got battered or broke. "box" is its size, seen from "place".
func break_up(place: Transform3D, box: AABB, dir: Vector3, color: Color, stuff: int, much: float, force: float) -> void:
	var wood := stuff == Breakable.Stuff.WOOD or stuff == Breakable.Stuff.TIMBER
	var push := lerpf(1.0, 6.0, force)
	for i in _n(roundi(15.0 * much)):
		var at := place * (box.position + box.size * Vector3(randf(), randf(), randf()))
		var size := Vector3(randf_range(0.02, 0.05), randf_range(0.08, 0.26), 0.018) if wood else Vector3(1, randf_range(0.5, 1), randf_range(0.2, 0.6)) * randf_range(0.025, 0.07)
		_bit(at, dir * push * randf_range(0.4, 1.3) + _scatter(1.5) + Vector3(0, 1.4, 0), size, color.darkened(randf() * 0.35), randf_range(0.7, 1.5))
	if stuff == Breakable.Stuff.METAL:
		sparks(place * box.get_center(), roundi(7.0 * much))
	for i in _n(roundi(4.0 * much)): # thin and quickly gone, so nobody can hide behind it
		_puff(place * (box.position + box.size * Vector3(randf(), randf() * 0.7, randf())), dir * push * 0.2 + _scatter(0.4), 0.35, 0.7, Color(0.78, 0.74, 0.68, 0.30), randf_range(0.35, 0.6))


func sparks(pos: Vector3, count: int) -> void:
	for i in _n(count):
		_spark(pos, _scatter(4.0) + Vector3(0, 1.5, 0), randf_range(0.12, 0.35))


## A window broke, so the bullet holes in it go too.
func clear_marks(pane: int) -> void:
	for i in _mark_count:
		if _mark_pane[i] == pane:
			_mark_pane[i] = 0
			_marks.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


## A car bent out of shape or fell apart: the holes in it would hang in the air.
func clear_marks_in(place: Transform3D, room: AABB) -> void:
	var back := place.affine_inverse()
	for i in _mark_count:
		var at := back * _marks.get_instance_transform(i).origin
		if room.has_point(at) and at.y > 0.15:
			_marks.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


func _mark(at: Transform3D, size: float, kind: int, strength: float, pane := 0) -> void:
	_mark_pane[_mark_next] = pane
	_marks.set_instance_transform(_mark_next, Transform3D(at.basis.scaled_local(Vector3(size, size, 1.0)), at.origin))
	_marks.set_instance_custom_data(_mark_next, Color((kind + 0.5) / 8.0, strength, 0, 0))
	_mark_next = (_mark_next + 1) % MAX_MARKS
	_mark_count = mini(_mark_count + 1, MAX_MARKS)
	_marks.visible_instance_count = _mark_count


## Bullet hitting a player: bits of cloth, not blood. No dust, because that would hide whoever
## you're shooting at.
func body_hit(pos: Vector3, dir: Vector3, team := -1) -> void:
	var color := GameConst.team_color(team) if team >= 0 else Color(0.75, 0.72, 0.68)
	for i in _n(5):
		_bit(pos, -dir * randf_range(0.5, 2.5) + _scatter(1.8) + Vector3(0, 1.2, 0), Vector3(1, 0.7, 0.25) * randf_range(0.02, 0.045), color.darkened(randf() * 0.3), randf_range(0.3, 0.6))


func explosion(pos: Vector3, radius: float, leaves_mark := true) -> void:
	var k := radius / 4.2
	flash(pos + Vector3(0, 0.6, 0), Color(1.0, 0.62, 0.28), 9.0, radius * 3.2, 0.35)
	for i in _n(9):
		var v := _scatter(1.0).normalized()
		v.y = absf(v.y) * 0.8
		_puff(pos + Vector3(0, 0.35, 0) + v * 0.35 * k, v * randf_range(1.5, 4.5) * k, randf_range(1.0, 1.7) * k, 1.6 * k, Color(0.20, 0.18, 0.17, 0.95), randf_range(0.55, 0.95), 1.0, 3.2)
	for i in _n(8): # dark smoke that hangs around
		_puff(pos + Vector3(0, 0.6, 0) + _scatter(0.6 * k), Vector3(randf_range(-0.6, 0.6), randf_range(0.9, 2.2), randf_range(-0.6, 0.6)), randf_range(0.9, 1.5) * k, 1.1 * k, Color(0.26, 0.25, 0.25, 0.55), randf_range(1.3, 2.2), 0.0, 1.2)
	for i in _n(12): # dust racing outward along the ground
		var a := TAU * i / 12.0 + randf() * 0.4
		var out := Vector3(cos(a), 0, sin(a))
		_puff(pos + out * 0.5 + Vector3(0, 0.15, 0), out * randf_range(5.0, 8.0) * k, 0.7 * k, 1.5 * k, Color(0.72, 0.68, 0.62, 0.42), randf_range(0.5, 0.8), 0.0, 4.0)
	for i in _n(26):
		var v := _scatter(1.0).normalized()
		v.y = absf(v.y) + 0.15
		_spark(pos + Vector3(0, 0.2, 0) + v * 0.2, v * randf_range(6.0, 15.0), randf_range(0.25, 0.6), 0.03)
	for i in _n(16):
		var v := _scatter(1.0).normalized()
		v.y = absf(v.y)
		_bit(pos + v * 0.2 + Vector3(0, 0.1, 0), v * randf_range(4.0, 10.0), Vector3(1, randf_range(0.4, 1), randf_range(0.3, 0.8)) * randf_range(0.04, 0.10), [Color(0.2, 0.2, 0.22), Color(0.45, 0.4, 0.35), Color(0.62, 0.58, 0.52)][randi() % 3], randf_range(0.7, 1.4))
	var y := _floor_y(pos + Vector3(0, 0.3, 0), 1.2) if leaves_mark else -99.0
	if y > -90.0:
		_mark(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.BACK, randf() * TAU), Vector3(pos.x, y + 0.022, pos.z)), radius * 0.85, 5, 1.0, _floor_key)


## A black spot on the floor.
func scorch(pos: Vector3, size: float) -> void:
	_floor_y(pos + Vector3(0, 0.1, 0), 0.4)
	_mark(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.BACK, randf() * TAU), pos + Vector3(0, 0.021, 0)), size, 5, 0.9, _floor_key)


## Smoke and sparks above a burning floor.
func fire_smoke(pos: Vector3) -> void:
	_puff(pos + Vector3(0, randf_range(0.5, 1.1), 0), Vector3(randf_range(-0.3, 0.3), randf_range(1.2, 2.2), randf_range(-0.3, 0.3)), 0.45, 0.9, Color(0.16, 0.15, 0.15, 0.34), randf_range(0.8, 1.4), 0.25, 0.8)
	if randf() < 0.6 * amount:
		_spark(pos + Vector3(0, 0.3, 0), Vector3(randf_range(-0.8, 0.8), randf_range(1.5, 3.6), randf_range(-0.8, 0.8)), randf_range(0.4, 0.8), 0.016)


## Thick dark smoke off something that burns.
func black_smoke(pos: Vector3, strength: float, thick := 0.5, rise := 1.0) -> void:
	_puff(pos + Vector3(randf_range(-0.25, 0.25), randf_range(0.1, 0.5), randf_range(-0.25, 0.25)), Vector3(randf_range(-0.3, 0.3), randf_range(1.4, 2.6) * rise, randf_range(-0.3, 0.3)),
		randf_range(0.55, 0.8) * strength, 1.1 * strength, Color(0.09, 0.085, 0.085, thick), randf_range(1.2, 2.3), 0.0, 0.6)


## The parked car, the truck or the bus goes up.
func vehicle_explosion(pos: Vector3, radius: float) -> void:
	explosion(pos, radius * 0.95, false) # the black patch goes under the wreck, see VehicleViews
	flash(pos + Vector3(0, 1.6, 0), Color(1.0, 0.7, 0.35), 14.0, radius * 4.0, 0.55)
	for i in _n(10): # a ball of fire that goes up
		var v := _scatter(1.0)
		_puff(pos + Vector3(0, 0.6, 0) + v * 0.6, Vector3(v.x * 2.0, randf_range(4.0, 8.0), v.z * 2.0), randf_range(1.2, 2.2), 2.2, Color(0.24, 0.18, 0.14, 0.95), randf_range(0.7, 1.1), 1.0, 2.6)
	for i in _n(10): # and a column of smoke
		_puff(pos + Vector3(0, 1.2 + i * 0.25, 0) + _scatter(0.7), Vector3(randf_range(-0.4, 0.4), randf_range(1.6, 3.4), randf_range(-0.4, 0.4)), randf_range(1.2, 2.0), 1.6, Color(0.11, 0.1, 0.1, 0.6), randf_range(2.0, 3.6), 0.0, 0.7)
	for i in _n(18): # bits of metal and glass
		var v := _scatter(1.0).normalized()
		v.y = absf(v.y) * 1.3 + 0.3
		_bit(pos + v * 0.6, v * randf_range(6.0, 14.0), Vector3(randf_range(0.10, 0.34), randf_range(0.02, 0.05), randf_range(0.06, 0.22)),
			[Color(0.07, 0.07, 0.08), Color(0.3, 0.31, 0.33), Color(0.16, 0.08, 0.05), Color(0.55, 0.62, 0.66)][randi() % 4], randf_range(1.2, 2.6))


## Carl's bottle breaks and the fire starts.
func bottle(pos: Vector3) -> void:
	flash(pos + Vector3(0, 0.5, 0), Color(1.0, 0.55, 0.2), 5.0, 7.0, 0.3)
	for i in _n(12):
		_bit(pos, _scatter(3.0) + Vector3(0, 2.2, 0), Vector3(1, 0.7, 0.2) * randf_range(0.02, 0.05), Color(0.45, 0.30, 0.12).lightened(randf() * 0.3), randf_range(0.5, 1.1))
	for i in _n(9):
		var v := _scatter(1.0).normalized()
		v.y = absf(v.y) * 0.7
		_puff(pos + Vector3(0, 0.2, 0) + v * 0.2, v * randf_range(1.5, 4.0), randf_range(0.5, 0.9), 1.0, Color(0.20, 0.17, 0.15, 0.9), randf_range(0.35, 0.6), 1.0, 3.0)
	for i in _n(12):
		_spark(pos + Vector3(0, 0.15, 0), _scatter(4.0) + Vector3(0, 3.0, 0), randf_range(0.2, 0.5), 0.02)


## A concussion grenade: a white flash, and a ring of dust that races outwards.
func concussion(pos: Vector3, radius: float) -> void:
	flash(pos + Vector3(0, 0.6, 0), Color(0.92, 0.96, 1.0), 12.0, radius * 2.0, 0.25)
	for i in _n(7):
		_puff(pos + Vector3(0, 0.4, 0) + _scatter(0.3), _scatter(2.0) + Vector3(0, 1.0, 0), 0.9, 1.6, Color(0.90, 0.92, 0.95, 0.75), randf_range(0.3, 0.55), 0.0, 3.0)
	for i in _n(20):
		var a := TAU * i / 20.0 + randf() * 0.2
		var out := Vector3(cos(a), 0, sin(a))
		_puff(pos + out * 0.4 + Vector3(0, 0.2, 0), out * radius * 2.6, 0.5, 1.1, Color(0.88, 0.89, 0.92, 0.45), randf_range(0.35, 0.55), 0.0, 3.6)
		var s := _streak(Color(0.90, 0.95, 1.0, 0.9), randf_range(0.15, 0.3), 0.03)
		if s != null:
			s.from = pos + Vector3(0, 0.3, 0) + out * 0.3
			s.vel = out * randf_range(12.0, 20.0) + Vector3(0, randf_range(0.0, 4.0), 0)


## A ping grenade: rings that race outwards along the floor and through the air.
func ping(pos: Vector3, radius: float, color: Color) -> void:
	flash(pos + Vector3(0, 0.5, 0), color, 4.0, 9.0, 0.3)
	for ring in 2:
		for i in 40:
			var a := TAU * (i + 0.5 * ring) / 40.0
			var out := Vector3(cos(a), 0.0, sin(a))
			var s := _streak(Color(color.lightened(0.2), 0.95), 0.55, 0.035)
			if s != null:
				s.from = pos + Vector3(0, 0.15 + 0.9 * ring, 0) + out * 0.3
				s.vel = out * radius * 1.7 + Vector3(0, 2.4, 0)


## Someone going down. Takes a copy of the character and lets it fall.
func fall_down(model: CharacterModel, vel: Vector3, push: Vector3) -> void:
	if model == null or DisplayServer.get_name() == "headless":
		return
	var b := model.leave_body()
	add_child(b)
	b.global_transform = model.global_transform
	b.fall(vel, push)
	_forget_bodies()
	_bodies.append(b)
	var most := MAX_BODIES if amount > 0.7 else 4
	for i in _bodies.size() - most:
		_bodies[i].hurry()


## A door flying to pieces.
func door_burst(pos: Vector3, yaw: float, width: float, height: float, away: Vector3, color := Color(0.55, 0.40, 0.26)) -> void:
	var basis := Basis(Vector3.UP, yaw)
	for i in _n(34):
		var at := pos + basis * Vector3(randf_range(-width, width) * 0.5, randf_range(0.1, height), 0)
		_bit(at, away * randf_range(3.0, 9.0) + _scatter(1.8) + Vector3(0, 1.5, 0), Vector3(randf_range(0.03, 0.09), randf_range(0.10, 0.42), 0.025), color.darkened(randf() * 0.35), randf_range(1.0, 2.0))
	for i in _n(8):
		_puff(pos + basis * Vector3(randf_range(-width, width) * 0.5, randf_range(0.2, height), 0), away * randf_range(1.0, 3.0) + _scatter(0.5), 0.6, 1.2, Color(0.80, 0.76, 0.70, 0.45), randf_range(0.6, 1.1))


## A window bursting. Bits of the frame's bars fly along if it had any.
func glass_burst(pos: Vector3, yaw: float, width: float, height: float, away: Vector3, bars: Color) -> void:
	var basis := Basis(Vector3.UP, yaw)
	for i in _n(clampi(roundi(width * height * 16.0), 10, 38)):
		var at := pos + basis * Vector3(randf_range(-width, width) * 0.5, randf_range(-height, height) * 0.5, 0)
		var wide := randf_range(0.025, 0.10)
		_bit(at, away * randf_range(0.4, 4.5) + _scatter(0.9) + Vector3(0, randf_range(-0.5, 0.9), 0), Vector3(wide, wide * randf_range(0.5, 1.6), 0.004), Color(0.82, 0.92, 0.97).lerp(Color.WHITE, randf() * 0.7), randf_range(0.9, 1.9))
	if bars.a > 0.0:
		for i in _n(7):
			var at := pos + basis * Vector3(randf_range(-width, width) * 0.4, randf_range(-height, height) * 0.4, 0)
			_bit(at, away * randf_range(1.0, 4.0) + _scatter(1.0), Vector3(0.03, randf_range(0.10, 0.34), 0.03), bars.darkened(randf() * 0.25), randf_range(1.0, 1.9))
	for i in _n(9): # glints
		var s := _streak(Color(0.92, 0.97, 1.0, 0.9), randf_range(0.12, 0.35), 0.010)
		if s != null:
			s.from = pos + basis * Vector3(randf_range(-width, width) * 0.5, randf_range(-height, height) * 0.5, 0)
			s.vel = away * randf_range(1.0, 5.0) + _scatter(1.6)
	for i in _n(3):
		_puff(pos + basis * Vector3(randf_range(-width, width) * 0.4, randf_range(-height, height) * 0.4, 0), away * randf_range(0.5, 1.5), 0.35, 0.8, Color(0.92, 0.95, 0.98, 0.22), randf_range(0.3, 0.55))


## Bob running into somebody.
func slam(pos: Vector3) -> void:
	for i in _n(7):
		_spark(pos, _scatter(5.0) + Vector3(0, 1.0, 0), 0.16)
	for i in _n(6):
		_puff(pos, _scatter(2.2), 0.35, 1.8, Color(0.92, 0.90, 0.86, 0.55), 0.35)


## A decoy appearing or fading away.
func shimmer(pos: Vector3, height: float) -> void:
	for i in _n(24):
		var s := _streak(Color(0.45, 0.85, 1.0, 0.8), randf_range(0.3, 0.7), 0.02)
		if s != null:
			s.from = pos + Vector3(randf_range(-0.35, 0.35), randf_range(0.05, height), randf_range(-0.35, 0.35))
			s.vel = Vector3(0, randf_range(0.8, 2.6), 0)
	for i in _n(5):
		_puff(pos + Vector3(randf_range(-0.2, 0.2), randf_range(0.2, height), randf_range(-0.2, 0.2)), Vector3(0, 0.6, 0), 0.5, 0.8, Color(0.70, 0.88, 1.0, 0.35), 0.5)


## The RC car shot to pieces.
func fizzle(pos: Vector3) -> void:
	for i in _n(14):
		_bit(pos, _scatter(2.5) + Vector3(0, 2.5, 0), Vector3(1, 0.6, 0.8) * randf_range(0.03, 0.08), [Color(0.13, 0.14, 0.16), Color(0.36, 0.38, 0.42), Color(0.75, 0.2, 0.15)][i % 3], randf_range(0.8, 1.6))
	for i in _n(6):
		_puff(pos, _scatter(0.5) + Vector3(0, 1.0, 0), 0.4, 0.9, Color(0.35, 0.35, 0.36, 0.6), randf_range(0.7, 1.2), 0.35 if i < 2 else 0.0)
	for i in _n(9):
		_spark(pos, _scatter(4.0) + Vector3(0, 2.0, 0), randf_range(0.15, 0.4))
	flash(pos, Color(1.0, 0.8, 0.5), 2.0, 3.0, 0.1)


## Somebody else's gun going off.
func muzzle_flash(pos: Vector3, dir: Vector3, big := false) -> void:
	var m := _muzzles[_muzzle_next]
	_muzzle_next = (_muzzle_next + 1) % _muzzles.size()
	m.left = 0.05
	m.node.visible = true
	var cam := get_viewport().get_camera_3d()
	var at := pos + dir * 0.06
	if cam != null and cam.global_position.distance_squared_to(at) > 0.01:
		m.node.global_transform = Transform3D(Basis.looking_at(at - cam.global_position, Vector3.UP) * Basis(Vector3.BACK, randf() * TAU), at).scaled_local(Vector3.ONE * randf_range(0.5, 0.8) * (1.5 if big else 1.0))
	flash(pos + dir * 0.3, Color(1.0, 0.78, 0.45), 2.0, 5.0, 0.05)


## An empty shell flying out of a gun.
func shell(pos: Vector3, side: Vector3, big: bool) -> void:
	if _shells.size() >= MAX_SHELLS:
		_shells.pop_front()
	var b := Bit.new()
	b.pos = pos
	b.vel = side * randf_range(1.6, 2.6) + Vector3(0, randf_range(1.2, 2.0), 0) + _scatter(0.25)
	b.spin = _scatter(22.0)
	b.angle = _scatter(3.0)
	b.size = Vector3(1.0, 1.0, 1.0) * (1.0 if not big else 2.0)
	b.life = 2.4
	b.total = b.life
	b.gravity = 12.0
	b.color = Color(0.95, 0.78, 0.42) if not big else Color(0.86, 0.30, 0.24)
	b.floor_y = _floor_y(pos, 5.0)
	_shells.append(b)


const CASES := {"double": [Vector3(0.0104, 0.064, 0.0104), Color(0.80, 0.26, 0.20)], "sawedoff": [Vector3(0.0104, 0.064, 0.0104), Color(0.80, 0.26, 0.20)], "launcher": [Vector3(0.0200, 0.050, 0.0200), Color(0.80, 0.64, 0.34)], "revolver": [Vector3(0.0052, 0.026, 0.0052), Color(0.80, 0.66, 0.36)]}


## An empty casing of a gun that gets opened to load it: half its width, its length, and its color.
func casing(pos: Vector3, vel: Vector3, model: String, scale := 1.0) -> void:
	if not CASES.has(model):
		return
	if _shells.size() >= MAX_SHELLS:
		_shells.pop_front()
	var b := Bit.new()
	b.pos = pos
	b.vel = vel + _scatter(0.22)
	b.spin = _scatter(13.0)
	b.angle = _scatter(3.0)
	var box := _shell_mesh.mesh.get_aabb().size
	var real: Vector3 = CASES[model][0]
	b.size = Vector3(real.x * 2.0 / box.x, real.y / box.y, real.z * 2.0 / box.z) * scale
	b.life = 4.0
	b.total = b.life
	b.gravity = 10.0
	b.color = CASES[model][1]
	b.floor_y = _floor_y(pos, 5.0)
	_shells.append(b)


func dust(pos: Vector3, count := 4, size := 0.35) -> void:
	for i in _n(count):
		_puff(pos + _scatter(0.25) * Vector3(1, 0, 1) + Vector3(0, 0.08, 0), _scatter(1.2) * Vector3(1, 0.1, 1) + Vector3(0, 0.25, 0), size, size * 1.6, Color(0.80, 0.77, 0.72, 0.30), randf_range(0.4, 0.65))


func smoke_trail(pos: Vector3, burning := false) -> void:
	if burning:
		_puff(pos, Vector3(0, 0.5, 0), 0.16, 0.22, Color(0.25, 0.22, 0.20, 0.6), 0.28, 0.9)
	else:
		_puff(pos, Vector3(0, 0.2, 0), 0.16, 0.3, Color(0.8, 0.8, 0.8, 0.28), 0.4)


func sparkle(pos: Vector3, color: Color, count := 14) -> void:
	for i in _n(count):
		var s := _streak(Color(color, 0.9), randf_range(0.35, 0.75), 0.022)
		if s != null:
			s.from = pos + Vector3(randf_range(-0.4, 0.4), randf_range(0.1, 1.5), randf_range(-0.4, 0.4))
			s.vel = Vector3(0, randf_range(1.2, 2.6), 0)


func flash(pos: Vector3, color: Color, energy: float, reach: float, time: float) -> void:
	var f := _flashes[_flash_next]
	_flash_next = (_flash_next + 1) % _flashes.size()
	f.light.position = pos
	f.light.light_color = color
	f.light.omni_range = reach
	f.light.visible = true
	f.energy = energy
	f.time = time
	f.age = 0.0


# --- Inner workings ------------------------------------------------------------------------

## Something broke: casings and splinters on top of it fall down, and so does whoever lay there.
func let_go(p: SimWorld.Prop) -> void:
	for list: Array[Bit] in [_bits, _shells]:
		for b in list:
			if b.floor_y > -90.0:
				b.floor_y = world.sunk(p, Vector3(b.pos.x, b.floor_y, b.pos.z)).y
	for body in _bodies:
		if is_instance_valid(body) and p.distance_to(body.middle()) < 1.2:
			body.wake()


## Height of the floor below a point. Leaves the results of the last bullet ray alone.
func _floor_y(pos: Vector3, reach: float) -> float:
	_floor_key = 0
	if world == null:
		return -99.0
	var old_pos := world.ray_pos
	var old_normal := world.ray_normal
	var old_door := world.ray_door
	var old_pane := world.ray_pane
	var old_prop := world.ray_prop
	var y := world.ray_pos.y if world.ray_floor(pos, pos - Vector3(0, reach, 0)) else -99.0
	if world.ray_prop != 0:
		_floor_key = PropViews.mark_key(world.ray_prop)
	world.ray_pos = old_pos
	world.ray_normal = old_normal
	world.ray_door = old_door
	world.ray_pane = old_pane
	world.ray_prop = old_prop
	return y


## Fewer pieces on low settings, but never none.
func _n(count: int) -> int:
	return maxi(1, roundi(count * amount))


func _scatter(size: float) -> Vector3:
	return Vector3(randf_range(-size, size), randf_range(-size, size), randf_range(-size, size))


func _bit(pos: Vector3, vel: Vector3, size: Vector3, color: Color, life: float, gravity := 14.0) -> void:
	if _bits.size() >= MAX_BITS:
		return
	var b := Bit.new()
	b.pos = pos
	b.vel = vel
	b.spin = _scatter(12.0)
	b.angle = _scatter(3.0)
	b.size = size
	b.color = color
	b.life = life
	b.total = life
	b.gravity = gravity
	if life > 0.65:
		b.floor_y = _floor_y(pos, 4.0)
	_bits.append(b)


func _puff(pos: Vector3, vel: Vector3, size: float, grow: float, color: Color, life: float, heat := 0.0, slow := 2.5) -> void:
	if _puffs.size() >= MAX_PUFFS:
		return
	var b := Puff.new()
	b.pos = pos
	b.vel = vel
	b.size = size
	b.grow = grow
	b.color = color
	b.life = life
	b.total = life
	b.turn = randf()
	b.spin = randf_range(-0.12, 0.12)
	b.picture = (randi() % 4 + 0.5) / 4.0
	b.heat = heat
	b.slow = slow
	_puffs.append(b)


func _streak(color: Color, life: float, width: float) -> Streak:
	if _streaks.size() >= MAX_STREAKS:
		return null
	var s := Streak.new()
	s.color = color
	s.life = life
	s.total = life
	s.width = width
	_streaks.append(s)
	return s


func _spark(pos: Vector3, vel: Vector3, life: float, width := 0.014) -> void:
	var s := _streak(Color(1.0, 0.72, 0.32, 1.0), life, width)
	if s != null:
		s.from = pos
		s.vel = vel


func _process(dt: float) -> void:
	_move_bits(_bits, _bit_mesh, dt)
	_move_bits(_shells, _shell_mesh, dt)
	_move_puffs(dt)
	_move_streaks(dt)
	for m in _muzzles:
		if m.left > 0.0:
			m.left -= dt
			m.node.visible = m.left > 0.0
	for f in _flashes:
		if f.light.visible:
			f.age += dt
			if f.age >= f.time:
				f.light.visible = false
			else:
				f.light.light_energy = f.energy * (1.0 - f.age / f.time)


func _move_bits(list: Array[Bit], mesh: MultiMesh, dt: float) -> void:
	var i := 0
	while i < list.size():
		var b := list[i]
		b.life -= dt
		if b.life <= 0.0:
			list[i] = list[-1]
			list.pop_back()
			continue
		b.vel.y -= b.gravity * dt
		b.pos += b.vel * dt
		b.angle += b.spin * dt
		if b.vel.y < 0.0 and b.pos.y < b.floor_y + 0.012:
			b.pos.y = b.floor_y + 0.012
			b.vel = Vector3(b.vel.x * 0.5, -b.vel.y * 0.32 if b.vel.y < -1.2 else 0.0, b.vel.z * 0.5)
			b.spin *= 0.35
			if b.vel.y == 0.0:
				b.angle.z = lerpf(b.angle.z, PI * 0.5, 0.5)
		var s := b.size * minf(1.0, b.life / b.total * 4.0)
		mesh.set_instance_transform(i, Transform3D(Basis.from_euler(b.angle).scaled_local(s), b.pos))
		mesh.set_instance_color(i, b.color)
		i += 1
	mesh.visible_instance_count = list.size()


func _move_puffs(dt: float) -> void:
	var i := 0
	while i < _puffs.size():
		var b := _puffs[i]
		b.life -= dt
		if b.life <= 0.0:
			_puffs[i] = _puffs[-1]
			_puffs.pop_back()
			continue
		b.pos += b.vel * dt
		b.vel *= 1.0 - minf(dt * b.slow, 1.0)
		b.turn += b.spin * dt
		var k := 1.0 - b.life / b.total
		var size := b.size + b.grow * (1.0 - (1.0 - k) * (1.0 - k))
		_puff_mesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), b.pos))
		_puff_mesh.set_instance_color(i, Color(b.color, b.color.a * minf(1.0, (1.0 - k) * 2.2) * minf(1.0, k * 14.0 + 0.35)))
		_puff_mesh.set_instance_custom_data(i, Color(b.picture, fposmod(b.turn, 1.0), b.heat * maxf(0.0, 1.0 - k * 1.9), k * 0.75))
		i += 1
	_puff_mesh.visible_instance_count = _puffs.size()


func _move_streaks(dt: float) -> void:
	var i := 0
	while i < _streaks.size():
		var s := _streaks[i]
		s.life -= dt
		if s.life <= 0.0:
			_streaks[i] = _streaks[-1]
			_streaks.pop_back()
			continue
		var k := 1.0 - s.life / s.total
		var a: Vector3
		var b: Vector3
		if s.vel == Vector3.ZERO:
			var total := s.from.distance_to(s.to)
			var head := minf(1.0, k + 0.10)
			a = s.from.lerp(s.to, maxf(0.0, head - clampf(10.0 / total, 0.15, 0.6)))
			b = s.from.lerp(s.to, head)
		else:
			s.vel.y -= 9.0 * dt
			s.from += s.vel * dt
			a = s.from
			b = s.from + s.vel * 0.028
		var along := b - a
		if along.length_squared() < 0.0001:
			along = Vector3(0, 0.01, 0)
		_streak_mesh.set_instance_transform(i, Transform3D(Basis(Vector3(s.width, 0, 0), Vector3(0, 1, 0), along), (a + b) * 0.5))
		_streak_mesh.set_instance_color(i, Color(s.color, s.color.a * (1.0 - k * k)))
		i += 1
	_streak_mesh.visible_instance_count = _streaks.size()


## Shows one of every effect. Used behind the loading screen (see GameClient.warm_up).
func show_everything(at: Vector3, side: Vector3) -> void:
	tracer(at - side, at + side)
	explosion(at, 1.0)
	impact(at, Vector3.UP)
	body_hit(at, Vector3.UP)
	sparkle(at, Color.GREEN, 2)
	shell(at, Vector3.RIGHT, false)
	muzzle_flash(at, Vector3.FORWARD)
	for f in _flashes:
		f.light.position = at
		f.light.omni_range = 5.0
		f.light.visible = true
		f.age = 0.0
		f.time = 0.5
		f.energy = 0.5


## Bullet holes and black patches, for a new match.
func clear_all_marks() -> void:
	_marks.visible_instance_count = 0
	_mark_next = 0
	_mark_count = 0


func clear() -> void:
	_bits.clear()
	_shells.clear()
	_puffs.clear()
	_streaks.clear()
	_marks.visible_instance_count = 0
	_mark_next = 0
	_mark_count = 0
	for m in _muzzles:
		m.left = 0.0
		m.node.visible = false
	for f in _flashes:
		f.light.visible = false
	for b in _bodies:
		if is_instance_valid(b):
			b.queue_free()
	_bodies.clear()
