class_name VehicleViews
extends Node3D
## Shows the parked cars, the truck and the bus when they get hurt: smoke, then fire, then a flare-up, then the wreck
## after the bang. The server decides all of it.
##
## As long as nothing burns, they're part of the big meshes of the city and cost nothing. A burning one gets its
## corners collapsed in there and is drawn by itself instead, so it can char and jump when it blows up. A new match
## puts everything back.

const BURN := CarFires.BURN_TICKS * GameConst.DT ## seconds
const HOP := 0.9 ## seconds the wreck is in the air after the bang
const DIE := 12.0 ## seconds the flames of a wreck take to go out
const SMOKE := 35.0 ## and its smoke

class Car:
	var state := Protocol.CarState.WHOLE ## what's on screen
	var next := Protocol.CarState.WHOLE ## what the server said, from "since" on
	var since := 0
	var body: MeshInstance3D ## its own picture, once it came out of the big meshes
	var paint: Array[ShaderMaterial] = []
	var flames: MultiMeshInstance3D
	var fire: ShaderMaterial
	var light: OmniLight3D
	var loop: AudioStreamPlayer3D
	var smoke := 0.0 ## until the next puff
	var boom := -100.0 ## when it blew up in front of us, or long ago
	var spots := PackedVector3Array() ## where flames and smoke come from

var _data: MapVehicles
var _effects: Effects
var _cars: Array[Car] = []
var _surfaces: Array[Array] = [] ## for each name in the data: [mesh, surface, arrays, material texture]
var _shader: Shader
var _flame: Shader
var _visible := false ## nothing to draw on a server without a screen


func setup(map: GameMap, effects: Effects) -> void:
	_data = map.vehicles
	_effects = effects
	if _data == null:
		return
	for i in _data.count():
		_cars.append(Car.new())
	if DisplayServer.get_name() == "headless":
		return
	var look: MapLook
	for n in map.get_children():
		if n is MapLook:
			look = n
	if look == null:
		return
	for name_ in _data.surfaces:
		var node := look.get_node_or_null(name_.get_slice("/", 0)) as MeshInstance3D
		if node == null:
			return
		var mesh := node.mesh as ArrayMesh
		var s := int(name_.get_slice("/", 1))
		var mat := mesh.surface_get_material(s) as ShaderMaterial
		_surfaces.append([mesh.get_rid(), s, mesh.surface_get_arrays(s), mat.get_shader_parameter("surfaces")])
	_shader = load("res://shaders/burnt.gdshader")
	_flame = load("res://shaders/flame.gdshader")
	_visible = true


func _exit_tree() -> void:
	# The meshes may be used again for the next match.
	for i in _cars.size():
		_restore(i)


## The state of one, also without a screen. For bots and tests.
func state_of(i: int) -> int:
	return _cars[i].next if i < _cars.size() else Protocol.CarState.WHOLE


func on_message(b: StreamPeerBuffer) -> void:
	var whole := b.get_u8() != 0
	var said := {}
	for k in b.get_u8():
		var i := b.get_u8()
		var state := b.get_u8()
		var since := b.get_u32()
		if i < _cars.size() and state <= Protocol.CarState.WRECK:
			said[i] = true
			_cars[i].next = state as Protocol.CarState
			_cars[i].since = since
	if whole:
		for i in _cars.size():
			if not said.has(i):
				_cars[i].next = Protocol.CarState.WHOLE
				_change(i, Protocol.CarState.WHOLE, 0.0)


## "view" is the moment of the match that's on screen.
func update(dt: float, view: float) -> void:
	var now := ViewClock.now()
	for i in _cars.size():
		var c := _cars[i]
		if c.state != c.next and view >= c.since:
			_change(i, c.next, (view - c.since) * GameConst.DT)
		if c.state == Protocol.CarState.WHOLE or not _visible:
			continue
		_animate(i, dt, maxf((view - c.since) * GameConst.DT, 0.0), now)


func _change(i: int, to: Protocol.CarState, age: float) -> void:
	var c := _cars[i]
	var from := c.state
	c.state = to
	if not _visible:
		return
	if to == Protocol.CarState.WHOLE:
		_restore(i)
		return
	if c.spots.is_empty():
		c.spots = _find_spots(i)
	if to >= Protocol.CarState.BURNING and c.body == null:
		_carve(i)
		_light_up(i)
	var middle := _data.middle(i)
	if to == Protocol.CarState.BURNING and age < 2.0:
		Sfx.play_at("car_ignite", middle, 2.0)
	elif to == Protocol.CarState.FLARING and age < 1.5:
		Sfx.play_at("car_flare", middle, 4.0, 1.0, 0.0)
	elif to == Protocol.CarState.WRECK:
		c.boom = ViewClock.now() - age if from != Protocol.CarState.WHOLE and age < HOP else -100.0
		# A black patch on the ground under it, not on top of it.
		_effects.scorch(Vector3(middle.x, _data.place(i).origin.y, middle.z), _data.room(i).size.z + 2.4)


func _animate(i: int, dt: float, age: float, now: float) -> void:
	var c := _cars[i]
	var middle := _data.middle(i)
	c.smoke -= dt
	match c.state:
		Protocol.CarState.SMOKING:
			if c.smoke <= 0.0:
				c.smoke = 0.09
				_effects.black_smoke(c.spots[0], 0.9, 0.9, 0.6) # thick, from under the hood
			return
		Protocol.CarState.BURNING:
			var part := clampf(age / BURN, 0.0, 1.0)
			_look_of(c, 0.12 + part * 0.55, 0.7, 1.0 + part * 0.25, 9.0, age)
			if c.smoke <= 0.0:
				c.smoke = lerpf(0.11, 0.07, part)
				_effects.black_smoke(c.spots[randi() % c.spots.size()], 0.8)
				if randf() < 0.05: # something pops in there
					_effects.sparks(c.spots[randi() % c.spots.size()], 8)
		Protocol.CarState.FLARING:
			var part := clampf(age / (CarFires.FLARE_TICKS * GameConst.DT), 0.0, 1.0)
			_look_of(c, 0.67 + part * 0.2, 1.0 + part, 1.6 + part * 0.7, 9.0, BURN + age)
			if c.smoke <= 0.0:
				c.smoke = 0.035
				_effects.black_smoke(c.spots[randi() % c.spots.size()], 1.3)
				if randf() < 0.3:
					_effects.sparks(c.spots[randi() % c.spots.size()], 14)
			if c.body != null: # it shakes, more and more
				c.body.position = Vector3(randf() - 0.5, randf() * 0.4, randf() - 0.5) * 0.035 * part * part
		Protocol.CarState.WRECK:
			var left := DIE - age
			_look_of(c, 1.0, maxf(left / DIE, 0.0) * 0.8, maxf(left / DIE, 0.0) * 0.6 + 0.45, left, BURN + age)
			if c.smoke <= 0.0 and age < SMOKE:
				c.smoke = 0.08 if age < DIE else 0.2 + (age - DIE) * 0.015
				_effects.black_smoke(c.spots[randi() % c.spots.size()], 1.2 if age < 3.0 else 0.8)
			# The bang lifts it off the ground for a moment.
			var t := (now - c.boom) / HOP
			if t >= 0.0 and t < 1.0 and c.body != null:
				var lift := sin(PI * t) * (1.0 if _data.kinds[i] < MapVehicles.Kind.TRUCK else 0.45)
				var side := _data.place(i).basis.z
				var turn := Basis(side.normalized(), sin(PI * t) * 0.16 * (1.0 if i % 2 == 0 else -1.0))
				c.body.transform = Transform3D(turn, middle - turn * middle + Vector3(0, lift, 0))
			elif c.body != null:
				c.body.transform = Transform3D.IDENTITY
	if c.light != null:
		var strong := c.flames.visible if c.flames != null else false
		c.light.visible = strong


## How it looks while burning: how charred, how big the flames are and how strong the light.
func _look_of(c: Car, scorch: float, strength: float, size: float, left: float, age: float) -> void:
	for mat in c.paint:
		mat.set_shader_parameter("scorch", scorch)
		mat.set_shader_parameter("heat", strength)
	if c.flames == null:
		return
	var on := left > 0.0 and strength > 0.0
	c.flames.visible = on
	c.fire.set_shader_parameter("age", age)
	c.fire.set_shader_parameter("left", left)
	c.fire.set_shader_parameter("grow", size)
	var t := ViewClock.now()
	c.light.light_energy = strength * (2.4 + 0.5 * sin(t * 17.0) + 0.4 * sin(t * 29.0 + 1.0)) * minf(age * 0.8, 1.0)
	c.light.omni_range = 6.0 + size * 2.5
	if c.loop != null:
		if on and not c.loop.playing:
			c.loop.play()
		elif not on and c.loop.playing:
			c.loop.stop()
		c.loop.volume_db = linear_to_db(maxf(minf(strength, 1.2) * Settings.num("effects_volume"), 0.0001)) + 2.0


## Takes it out of the city's meshes and gives it a picture of its own.
func _carve(i: int) -> void:
	var c := _cars[i]
	var mesh := ArrayMesh.new()
	c.paint.clear()
	var hide := _data.place(i).origin + Vector3(0, 0.05, 0)
	for part in _data.parts:
		if part.car != i:
			continue
		var s: Array = _surfaces[part.surface]
		var arrays: Array = s[2]
		var own := []
		own.resize(Mesh.ARRAY_MAX)
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var tangents := PackedFloat32Array()
		var colors := PackedColorArray()
		var uvs := PackedVector2Array()
		var custom0 := PackedByteArray()
		var custom1 := PackedByteArray()
		var runs: PackedInt32Array = part.runs
		for r in range(0, runs.size(), 2):
			var a := runs[r]
			var b := a + runs[r + 1]
			points.append_array((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).slice(a, b))
			normals.append_array((arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).slice(a, b))
			tangents.append_array((arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array).slice(a * 4, b * 4))
			colors.append_array((arrays[Mesh.ARRAY_COLOR] as PackedColorArray).slice(a, b))
			uvs.append_array((arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array).slice(a, b))
			custom0.append_array((arrays[Mesh.ARRAY_CUSTOM0] as PackedByteArray).slice(a * 4, b * 4))
			custom1.append_array((arrays[Mesh.ARRAY_CUSTOM1] as PackedByteArray).slice(a * 4, b * 4))
			var gone := PackedVector3Array()
			gone.resize(b - a)
			gone.fill(hide)
			RenderingServer.mesh_surface_update_vertex_region(s[0], s[1], a * 12, gone.to_byte_array())
		own[Mesh.ARRAY_VERTEX] = points
		own[Mesh.ARRAY_NORMAL] = normals
		own[Mesh.ARRAY_TANGENT] = tangents
		own[Mesh.ARRAY_COLOR] = colors
		own[Mesh.ARRAY_TEX_UV] = uvs
		own[Mesh.ARRAY_CUSTOM0] = custom0
		own[Mesh.ARRAY_CUSTOM1] = custom1
		own[Mesh.ARRAY_INDEX] = part.index
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, own)
		var mat := ShaderMaterial.new()
		mat.shader = _shader
		mat.set_shader_parameter("surfaces", s[3])
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
		c.paint.append(mat)
	c.body = MeshInstance3D.new()
	c.body.mesh = mesh
	add_child(c.body)


## Flames on the hood, the roof and whatever else faces up, a light and the crackle.
func _light_up(i: int) -> void:
	var c := _cars[i]
	var square := QuadMesh.new()
	square.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = square
	var each := 2 if _effects.amount > 0.6 else 1
	mm.instance_count = c.spots.size() * each
	var middle := _data.middle(i)
	mm.custom_aabb = AABB(Vector3(-7, -2, -7), Vector3(14, 8, 14))
	for k in mm.instance_count:
		var at := c.spots[k / each] - middle
		var off := Vector3(randf_range(-0.18, 0.18), -0.12, randf_range(-0.18, 0.18))
		mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, at + off))
		# Bigger ones burn with bigger flames.
		var big := 1.0 if _data.kinds[i] < MapVehicles.Kind.TRUCK else (1.3 if _data.kinds[i] == MapVehicles.Kind.TRUCK else 1.55)
		mm.set_instance_custom_data(k, Color(randf(), randf_range(0.55, 1.15) * big, randf_range(0.5, 0.9) * big, at.length() * 0.6 / big))
	c.fire = ShaderMaterial.new()
	c.fire.shader = _flame
	c.flames = MultiMeshInstance3D.new()
	c.flames.multimesh = mm
	c.flames.material_override = c.fire
	c.flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.flames.position = middle
	c.flames.visible = false
	add_child(c.flames)
	c.light = OmniLight3D.new()
	c.light.light_color = Color(1.0, 0.52, 0.18)
	c.light.shadow_enabled = false
	c.light.position = middle + Vector3(0, 1.4, 0)
	add_child(c.light)
	c.loop = AudioStreamPlayer3D.new()
	c.loop.stream = Sfx.looping("fire")
	c.loop.bus = Sfx.world_bus()
	c.loop.unit_size = 9.0
	c.loop.max_distance = 70.0
	c.loop.pitch_scale = 0.82
	c.loop.position = middle
	add_child(c.loop)


## Places on top of it, spread out, where flames can stand.
func _find_spots(i: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var room := _data.room(i)
	var xf := _data.place(i)
	var want := 26 if _data.kinds[i] == MapVehicles.Kind.BUS else (18 if _data.kinds[i] == MapVehicles.Kind.TRUCK else 12)
	# The smoke of a hurt one comes from the front, where the engine is.
	out.append(xf * Vector3(0, 1.05 if _data.kinds[i] < MapVehicles.Kind.TRUCK else 1.6, room.end.z - 0.7))
	var found: PackedVector3Array = PackedVector3Array()
	for part in _data.parts:
		if part.car != i or _surfaces.is_empty():
			continue
		var arrays: Array = _surfaces[part.surface][2]
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var runs: PackedInt32Array = part.runs
		for r in range(0, runs.size(), 2):
			for k in range(runs[r], runs[r] + runs[r + 1], 7):
				if normals[k].y > 0.55 and points[k].y > xf.origin.y + 0.55:
					found.append(points[k])
	var dice := RandomNumberGenerator.new()
	dice.seed = i * 977 + 5 # the same on every computer
	for attempt in 500:
		if out.size() >= want or found.is_empty():
			break
		var p := found[dice.randi() % found.size()]
		var far := true
		for q in out:
			far = far and p.distance_to(q) > 0.45
		if far:
			out.append(p)
	return out


func _restore(i: int) -> void:
	var c := _cars[i]
	c.state = Protocol.CarState.WHOLE
	c.boom = -100.0
	if c.body == null:
		return
	for part in _data.parts:
		if part.car != i:
			continue
		var s: Array = _surfaces[part.surface]
		var points: PackedVector3Array = (s[2] as Array)[Mesh.ARRAY_VERTEX]
		var runs: PackedInt32Array = part.runs
		for r in range(0, runs.size(), 2):
			RenderingServer.mesh_surface_update_vertex_region(s[0], s[1], runs[r] * 12, points.slice(runs[r], runs[r] + runs[r + 1]).to_byte_array())
	for node: Node in [c.body, c.flames, c.light, c.loop]:
		if node != null:
			node.queue_free()
	c.body = null
	c.flames = null
	c.light = null
	c.loop = null
	c.paint.clear()
