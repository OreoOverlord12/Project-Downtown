class_name FallenBody
extends Node3D
## Somebody who was just knocked out. Falls over with real physics, only on this screen,
## and fades away after a few seconds. Never affects the game.

const LAYER := 1 << 20 ## fallen bodies only touch the map, never each other's owners
const STAY := 4.5
const FADE := 0.8

var _bones: Skeleton3D
var _mesh: MeshInstance3D
var _parts: Array[PhysicalBone3D] = []
var _sim: PhysicalBoneSimulator3D
var _push := Vector3.ZERO
var _vel := Vector3.ZERO
var _waited := 0
var _age := 0.0
var _started := false
var _mat: ShaderMaterial


static func create(from: Node3D, data: PersonData, pose: Skeleton3D, mat: ShaderMaterial) -> FallenBody:
	var f := FallenBody.new()
	f._build(data, pose, mat)
	f.transform = from.global_transform
	return f


func _build(data: PersonData, pose: Skeleton3D, mat: ShaderMaterial) -> void:
	var b := PersonData.Bone
	var j := data.joints
	_bones = data.skeleton()
	add_child(_bones)
	_mesh = MeshInstance3D.new()
	_mesh.mesh = data.body
	_mesh.skin = data.skin()
	_bones.add_child(_mesh)
	_mesh.skeleton = NodePath("..")
	_mesh.custom_aabb = AABB(Vector3(-2.5, -3, -2.5), Vector3(5, 6, 5))
	_mat = mat.duplicate()
	_mat.set_shader_parameter("shield", 0.0)
	_mat.set_shader_parameter("heat", 0.0)
	_mesh.material_override = _mat
	_sim = PhysicalBoneSimulator3D.new()
	_bones.add_child(_sim)
	# Made while the skeleton still rests, so every joint knows its natural position.
	_part(b.HIPS, -1, j[b.HIPS] + Vector3(0, -0.02, 0.01), j[b.CHEST], 0.125, 14.0, 0.0)
	_part(b.CHEST, b.HIPS, j[b.CHEST] + Vector3(0, 0.02, 0), j[b.NECK] + Vector3(0, -0.04, 0), 0.145, 16.0, 28.0)
	_part(b.HEAD, b.CHEST, j[b.HEAD] + Vector3(0, 0.02, -0.01), j[b.HEAD] + Vector3(0, 0.055, -0.012), 0.105, 5.0, 38.0)
	for s in 2:
		var arm := b.ARM_L if s == 0 else b.ARM_R
		var thigh := b.THIGH_L if s == 0 else b.THIGH_R
		_part(arm, b.CHEST, j[arm], j[arm + 1], 0.05, 2.6, 78.0)
		_hinge(arm + 1, arm, j[arm + 1], j[arm + 2] + (j[arm + 2] - j[arm + 1]) * 0.35, 0.042, 2.0, (j[arm + 1] - j[arm]).cross(j[arm + 2] - j[arm + 1]).normalized(), -40.0, 85.0)
		_part(thigh, b.HIPS, j[thigh], j[thigh + 1], 0.075, 7.0, 55.0)
		_hinge(thigh + 1, thigh, j[thigh + 1], j[thigh + 2], 0.055, 4.5, Vector3(-1, 0, 0), -125.0, 3.0)
		_part(thigh + 2, thigh + 1, j[thigh + 2] + Vector3(0, -0.03, 0.03), j[thigh + 3] + Vector3(0, 0.005, -0.03), 0.038, 1.2, 25.0)
	for i in _bones.get_bone_count():
		_bones.set_bone_pose_rotation(i, pose.get_bone_pose_rotation(i))
	_bones.set_bone_pose_position(0, pose.get_bone_pose_position(0))


func _body(bone: int, from: Vector3, to: Vector3, radius: float, mass: float, axis: Basis) -> PhysicalBone3D:
	var j := _bones.get_bone_global_rest(bone).origin
	var p := PhysicalBone3D.new()
	p.set("bone_name", PersonData.BONES[bone])
	p.mass = mass
	p.friction = 0.9
	p.collision_layer = LAYER
	p.collision_mask = GameConst.LAYER_SOLID | GameConst.LAYER_DOOR | GameConst.LAYER_GLASS_DOOR
	p.angular_damp = 2.2
	p.linear_damp = 0.05
	p.joint_offset = Transform3D(axis, Vector3.ZERO)
	var c := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = maxf(from.distance_to(to) + radius * 1.2, radius * 2.0)
	c.shape = shape
	var along := (to - from).normalized()
	var other := Vector3.RIGHT if absf(along.x) < 0.8 else Vector3.BACK
	var x := along.cross(other).normalized()
	c.transform = Transform3D(Basis(x, along, x.cross(along)), (from + to) * 0.5 - j)
	p.add_child(c)
	_parts.append(p)
	return p


func _part(bone: int, parent: int, from: Vector3, to: Vector3, radius: float, mass: float, swing: float) -> void:
	var along := (to - from).normalized()
	var other := Vector3.UP if absf(along.y) < 0.8 else Vector3.BACK
	var z := along.cross(other).normalized()
	var p := _body(bone, from, to, radius, mass, Basis(along, z.cross(along), z))
	if parent >= 0:
		p.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
		p.set("joint_constraints/swing_span", swing)
		p.set("joint_constraints/twist_span", 25.0)
	_sim.add_child(p)


func _hinge(bone: int, _parent: int, from: Vector3, to: Vector3, radius: float, mass: float, hinge: Vector3, low: float, high: float) -> void:
	var along := (to - from).normalized()
	var x := (along - hinge * along.dot(hinge)).normalized()
	var p := _body(bone, from, to, radius, mass, Basis(x, hinge.cross(x), hinge))
	p.joint_type = PhysicalBone3D.JOINT_TYPE_HINGE
	p.set("joint_constraints/angular_limit_enabled", true)
	p.set("joint_constraints/angular_limit_lower", low)
	p.set("joint_constraints/angular_limit_upper", high)
	_sim.add_child(p)


## Starts the fall. "vel" is how they were moving, "push" what hit them.
func fall(vel: Vector3, push: Vector3) -> void:
	_vel = vel
	_push = push


func _physics_process(_dt: float) -> void:
	# The physics copies the pose from the skeleton, which needs a moment to settle.
	_waited += 1
	if _started or _waited < 2:
		return
	_started = true
	_sim.physical_bones_start_simulation()
	var turn := Vector3.UP.cross(_push).limit_length(6.0) * 0.8
	for p in _parts:
		p.linear_velocity = _vel + _push * (0.55 if p.bone_name in ["chest", "head"] else 0.35)
		p.angular_velocity = turn + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))


func _process(dt: float) -> void:
	_age += dt
	if _age > STAY:
		if _mat.shader.resource_path.ends_with("person.gdshader"):
			_mat.shader = load("res://shaders/person_fading.gdshader")
			_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mat.set_shader_parameter("gone", (_age - STAY) / FADE)
	if _age > STAY + FADE:
		queue_free()


## The hips: about the middle of somebody lying down.
func middle() -> Vector3:
	return _bones.global_transform * _bones.get_bone_global_pose(PersonData.Bone.HIPS).origin


## 1, and less while fading away.
func still_there() -> float:
	return clampf(1.0 - (_age - STAY) / FADE, 0.0, 1.0)


## What it lay on is gone.
func wake() -> void:
	for part in _parts:
		PhysicsServer3D.body_set_state(part.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, false)


## Makes this body go away soon, to make room for newer ones.
func hurry() -> void:
	_age = maxf(_age, STAY - 0.1)
