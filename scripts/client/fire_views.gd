class_name FireViews
extends Node3D
## Draws the floor that Carl's Molotov set on fire. The server says which spots burn.

class View:
	var id := 0
	var since := 0
	var until := 0
	var middle := Vector3.ZERO
	var spots := PackedVector3Array()
	var node: MultiMeshInstance3D
	var mat: ShaderMaterial
	var light: OmniLight3D
	var sound: AudioStreamPlayer3D
	var smoke := 0.0


var _views: Array[View] = []
var _effects: Effects
var _shader: Shader


func setup(effects: Effects) -> void:
	_effects = effects
	_shader = load("res://shaders/flame.gdshader")


func on_fire(b: StreamPeerBuffer) -> void:
	var v := View.new()
	v.id = b.get_u16()
	b.get_u8() # whose
	b.get_u8() # which team
	v.since = b.get_u32()
	v.until = b.get_u32()
	v.middle = Wire.get_vec3(b)
	var count := b.get_u8()
	if b.get_available_bytes() < count * 3 or count == 0:
		return
	for i in count:
		v.spots.append(v.middle + Vector3(b.get_8(), b.get_8(), b.get_8()) / 20.0)
	_build(v)
	_views.append(v)


func _build(v: View) -> void:
	var square := QuadMesh.new()
	square.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = square
	var each := 2 if _effects.amount > 0.6 else 1 # flames per spot
	mm.instance_count = v.spots.size() * each
	mm.custom_aabb = AABB(Vector3(-5, -2, -5), Vector3(10, 5, 10))
	for i in mm.instance_count:
		var at := v.spots[i / each] - v.middle
		var away := Vector2(at.x, at.z).length()
		var off := Vector3(randf_range(-0.32, 0.32), -0.03, randf_range(-0.32, 0.32))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at + off))
		mm.set_instance_custom_data(i, Color(randf(), randf_range(0.55, 1.55) * (1.1 - away * 0.10), randf_range(0.65, 1.15), away))
	v.mat = ShaderMaterial.new()
	v.mat.shader = _shader
	v.node = MultiMeshInstance3D.new()
	v.node.multimesh = mm
	v.node.material_override = v.mat
	v.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v.node.position = v.middle
	v.node.visible = false
	add_child(v.node)
	v.light = OmniLight3D.new()
	v.light.light_color = Color(1.0, 0.52, 0.18)
	v.light.omni_range = 7.5
	v.light.shadow_enabled = false
	v.light.position = Vector3(0, 0.9, 0)
	v.node.add_child(v.light)
	v.sound = AudioStreamPlayer3D.new()
	v.sound.stream = Sfx.looping("fire")
	v.sound.bus = Sfx.world_bus()
	v.sound.unit_size = 7.0
	v.sound.max_distance = 60.0
	v.node.add_child(v.sound)


## Something broke: what burned on top of it goes on burning on the floor.
func let_go(p: SimWorld.Prop, world: SimWorld) -> void:
	for v in _views:
		var each := v.node.multimesh.instance_count / v.spots.size()
		for i in v.spots.size():
			var at := world.sunk(p, v.spots[i])
			if at.is_equal_approx(v.spots[i]):
				continue
			for k in range(i * each, i * each + each):
				var t := v.node.multimesh.get_instance_transform(k)
				v.node.multimesh.set_instance_transform(k, t.translated(at - v.spots[i]))
			v.spots[i] = at


func forget() -> void:
	for v in _views:
		v.node.queue_free()
	_views.clear()


## Is this place on fire right now?
func burns(feet: Vector3) -> bool:
	for v in _views:
		if v.node.visible and absf(feet.x - v.middle.x) < 5.0 and absf(feet.z - v.middle.z) < 5.0:
			for at in v.spots:
				if absf(at.y - feet.y) < 0.9 and Vector2(at.x - feet.x, at.z - feet.z).length_squared() < 0.40:
					return true
	return false


func update(dt: float, view: float) -> void:
	for i in range(_views.size() - 1, -1, -1):
		var v := _views[i]
		var age := (view - v.since) * GameConst.DT
		var left := (v.until - view) * GameConst.DT
		if left < -0.2:
			v.node.queue_free()
			_views.remove_at(i)
			continue
		if age < 0.0:
			continue
		if not v.node.visible:
			v.node.visible = true
			for at in v.spots:
				if at.is_equal_approx(v.middle) or (randf() < 0.28 and _effects.amount > 0.7):
					_effects.scorch(at, randf_range(1.1, 1.7))
			if v.sound.stream != null:
				v.sound.play()
		v.mat.set_shader_parameter("age", age)
		v.mat.set_shader_parameter("left", left)
		var strong := smoothstep(0.0, 0.4, age) * smoothstep(0.0, 0.6, left)
		var t := ViewClock.now()
		v.light.light_energy = strong * (2.2 + 0.5 * sin(t * 17.0) + 0.4 * sin(t * 29.0 + 1.0))
		v.sound.volume_db = linear_to_db(maxf(strong * Settings.num("effects_volume"), 0.0001)) + 1.0
		v.smoke -= dt
		if v.smoke <= 0.0 and left > 0.5:
			v.smoke = 0.10
			_effects.fire_smoke(v.spots[randi() % v.spots.size()])
