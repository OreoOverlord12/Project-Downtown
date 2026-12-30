class_name WaterViews
extends Node3D
## What people and things do to the water: rings around whoever wades or swims, and splashes.

const MAX_RINGS := 90
const LIGHT := 0.85 ## how bright the rings are. The creek has few dark corners

class Ring:
	var at := Vector3.ZERO
	var size := 1.0
	var age := 0.0
	var time := 1.0
	var strength := 1.0

class Swimmer:
	var deep := 0.0
	var wait := 0.0 ## until the next ring
	var seen := 0

var _world: SimWorld ## knows how high the water stands at every place
var _effects: Effects
var _rings: Array[Ring] = []
var _next := 0
var _mesh := MultiMesh.new()
var _people := {}
var _frame := 0


func setup(effects: Effects, world: SimWorld) -> void:
	_effects = effects
	_world = world
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ripple.gdshader")
	m.render_priority = 1 # on top of the water
	var flat := PlaneMesh.new()
	flat.size = Vector2.ONE
	_mesh.transform_format = MultiMesh.TRANSFORM_3D
	_mesh.use_custom_data = true
	_mesh.mesh = flat
	_mesh.instance_count = MAX_RINGS
	_mesh.visible_instance_count = 0
	_mesh.custom_aabb = Effects.EVERYWHERE
	var node := MultiMeshInstance3D.new()
	node.multimesh = _mesh
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func is_wet(at: Vector3) -> bool:
	return at.y < _world.water_at(at) - 0.02


## Every frame for everybody who can be seen. "who" is any number of their own.
func follow(who: int, feet: Vector3, vel: Vector3, dt: float) -> void:
	var level := _world.water_at(feet)
	var deep := level - feet.y
	if deep < -0.5 and not _people.has(who):
		return
	var s: Swimmer = _people.get(who)
	if s == null:
		s = Swimmer.new()
		s.deep = deep
		_people[who] = s
	s.seen = _frame
	if deep > 0.25 and s.deep <= 0.25 and vel.y < -3.0:
		splash(Vector3(feet.x, level, feet.z), clampf(-vel.y / 9.0, 0.3, 1.0))
	s.deep = deep
	if deep < 0.06:
		s.wait = 0.0
		return
	var speed := Vector2(vel.x, vel.z).length()
	s.wait -= dt * (0.55 + minf(speed, 4.0) * 0.85)
	if s.wait <= 0.0:
		s.wait = 1.0
		var quick := clampf(speed / 3.0, 0.0, 1.0)
		ring(Vector3(feet.x, level, feet.z) + Vector3(vel.x, 0.0, vel.z) * 0.06, lerpf(1.3, 2.4, quick), lerpf(0.30, 0.62, quick) * clampf(deep * 3.0, 0.3, 1.0), lerpf(1.5, 1.1, quick))


func splash(at: Vector3, strength: float) -> void:
	_effects.splash(at, strength)
	ring(at, 1.6 + strength * 2.6, 0.75, 1.0)
	ring(at, 0.9 + strength * 1.4, 0.75, 0.6)
	Sfx.play_at("splash", at, lerpf(-14.0, 0.0, strength), lerpf(1.25, 0.95, strength), 0.08)


## A bullet, or something else that is small.
func plop(at: Vector3, loud := -9.0, strength := 0.12) -> void:
	_effects.splash(at, strength)
	ring(at, 0.9 + strength * 2.0, 0.6, 0.7)
	Sfx.play_at("plop%d" % randi_range(1, 2), at, loud, 1.0, 0.18)


## Something blows up below the surface.
func burst(at: Vector3, radius: float) -> void:
	var top := Vector3(at.x, _world.water_at(at), at.z)
	_effects.water_burst(top, radius)
	for i in 3:
		ring(top, radius * (1.0 + i * 0.5), 0.9, 0.8 + i * 0.35)
	Sfx.play_at("boom_wet", top, 5.0, 1.0, 0.06)


func ring(at: Vector3, size: float, strength: float, time: float) -> void:
	var r: Ring
	if _rings.size() < MAX_RINGS:
		r = Ring.new()
		_rings.append(r)
	else:
		r = _rings[_next]
		_next = (_next + 1) % MAX_RINGS
	r.at = at
	r.size = size
	r.age = 0.0
	r.time = time
	r.strength = strength


func update(dt: float) -> void:
	_frame += 1
	if not _people.is_empty() and _frame % 60 == 0:
		for who: int in _people.keys():
			if (_people[who] as Swimmer).seen < _frame - 60:
				_people.erase(who)
	var n := 0
	for i in range(_rings.size() - 1, -1, -1):
		var r := _rings[i]
		r.age += dt / r.time
		if r.age >= 1.0:
			_rings.remove_at(i)
			_next = 0
	for r in _rings:
		_mesh.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(r.size, 1.0, r.size)), r.at + Vector3(0.0, 0.012, 0.0)))
		_mesh.set_instance_custom_data(n, Color(r.age, r.strength, LIGHT, 0.0))
		n += 1
	_mesh.visible_instance_count = n
