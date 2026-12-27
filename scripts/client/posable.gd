class_name Posable
extends Node3D
## A skeleton posed by code. Shared by the people you see and your own two arms.

const B := PersonData.Bone
const FIST := "smg/l" ## a hand that is closed around something thin

var _data: PersonData
var _bones: Skeleton3D
var _j: PackedVector3Array ## joints at rest
var _g: Array[Basis] = [] ## each bone's direction right now
var _p := PackedVector3Array() ## each joint's place right now
var _arm_rest: Array[Basis] = []
var _leg_rest: Array[Basis] = []
var _fingers_now := ["", ""] ## which finger pose each hand has right now


func _make_bones(data: PersonData) -> void:
	_data = data
	_j = data.joints
	_fingers_now = ["", ""]
	_g.resize(PersonData.BODY)
	_p.resize(PersonData.BODY)
	for i in PersonData.BODY:
		_g[i] = Basis.IDENTITY
		_p[i] = _j[i]
	_arm_rest.clear()
	_leg_rest.clear()
	for q: Array in [[B.ARM_L, B.FORE_L, B.HAND_L], [B.ARM_R, B.FORE_R, B.HAND_R]]:
		_rest(q[0], q[1], q[2], _arm_rest)
	for q: Array in [[B.THIGH_L, B.SHIN_L, B.FOOT_L], [B.THIGH_R, B.SHIN_R, B.FOOT_R]]:
		_rest(q[0], q[1], q[2], _leg_rest)
	_bones = data.skeleton()
	add_child(_bones)


## Two bone chains need to know how they were bent while resting.
func _rest(a: int, b: int, c: int, out: Array[Basis]) -> void:
	var dir := (_j[c] - _j[a]).normalized()
	var pole := _j[b] - _j[a]
	pole = (pole - dir * pole.dot(dir)).normalized()
	var hinge := pole.cross(dir)
	out.append(_frame((_j[b] - _j[a]).normalized(), hinge).transposed())
	out.append(_frame((_j[c] - _j[b]).normalized(), hinge).transposed())


static func _frame(along: Vector3, hinge: Vector3) -> Basis:
	return Basis(along, hinge, along.cross(hinge))


## Bends a chain so its end reaches a point. The middle joint bends towards "pole".
func _two_bones(a: int, b: int, c: int, target: Vector3, pole: Vector3, rest: Array[Basis], r: int) -> void:
	var from := _p[a]
	var l1 := _j[a].distance_to(_j[b])
	var l2 := _j[b].distance_to(_j[c])
	var to := target - from
	var d := clampf(to.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.998)
	var dir := to.normalized()
	var side := (pole - dir * pole.dot(dir)).normalized()
	var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(l1 * l1 - x * x, 0.0))
	var hinge := side.cross(dir)
	_p[b] = from + dir * x + side * h
	_p[c] = from + dir * d
	_g[a] = _frame((_p[b] - from) / l1, hinge) * rest[r]
	_g[b] = _frame((_p[c] - _p[b]) / l2, hinge) * rest[r + 1]


## Puts a hand somewhere and lets the arm follow. "at" is where the wrist goes and how the hand
## is turned; "chest" is what the shoulder hangs on.
func _reach(s: int, at: Transform3D, pole: Vector3, chest: Basis, help := 0.10) -> void:
	var clav := B.CLAV_L if s == 0 else B.CLAV_R
	var arm := clav + 1
	var fore := clav + 2
	var hand := clav + 3
	var turned := at.basis.orthonormalized()
	var wrist := at.origin
	# The shoulder helps a little when reaching far.
	var out := chest * (_j[arm] - _j[clav])
	if help > 0.0:
		var far := (wrist - _p[clav] - out).limit_length(0.6)
		_g[clav] = Basis(Quaternion(out.normalized(), (out + far * help).normalized())) * chest
	else:
		_g[clav] = chest
	_p[arm] = _p[clav] + _g[clav] * (_j[arm] - _j[clav])
	_two_bones(arm, fore, hand, wrist, pole, _arm_rest, s * 2)
	_g[hand] = turned
	# Half of the wrist's twist happens in the forearm.
	var along := (_p[hand] - _p[fore]).normalized()
	var q := (turned * _g[fore].transposed()).get_rotation_quaternion()
	var part := along.dot(Vector3(q.x, q.y, q.z))
	var twist := Quaternion(along.x * part, along.y * part, along.z * part, q.w)
	if twist.length_squared() > 0.0001:
		_g[fore] = Basis(Quaternion.IDENTITY.slerp(twist.normalized(), 0.55)) * _g[fore]


## Brass knuckles are wherever the hands ended up.
func _put_on_rings(w: WeaponModel) -> void:
	for s in w.rings.size():
		var hand := B.HAND_L if s == 0 else B.HAND_R
		var size := _j[PersonData.BODY + PersonData.FINGERS * s + 6].distance_to(_j[hand]) / _data.hold_size[s] # some have smaller hands when they're older
		w.rings[s].transform = w.transform.affine_inverse() * Transform3D(_g[hand], _p[hand]) * _data.hold("fists/l" if s == 0 else "fists/r").wrist.affine_inverse() * Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)


## The left hand as a fist at some place, with the forearm along "along".
func fist_at(place: Vector3, along: Vector3) -> Transform3D:
	var rest := (_j[B.HAND_L] - _j[B.FORE_L]).normalized()
	return Transform3D(Basis(Quaternion(rest, along.normalized())), place)


## Bends the fingers of one hand. While it moves from one hold to another it opens up on the way.
func _bend_fingers(s: int, g: WeaponModel.Grab) -> void:
	var now := "%s %s %d" % [g.from, g.to, roundi(g.part * 60.0)]
	if now == _fingers_now[s]:
		return
	_fingers_now[s] = now
	var a := _data.hold(g.from).fingers
	var b := _data.hold(g.to).fingers
	var open := sin(clampf(g.part, 0.0, 1.0) * PI) * 0.6 if g.from != g.to else 0.0
	var first := PersonData.BODY + PersonData.FINGERS * s
	for i in PersonData.FINGERS:
		var q := a[i].slerp(b[i], g.part) if g.part > 0.0 else a[i]
		_bones.set_bone_pose_rotation(first + i, q.slerp(Quaternion.IDENTITY, open) if open > 0.0 else q)


## Hands the pose to the engine.
func _show_pose() -> void:
	_bones.set_bone_pose_position(B.HIPS, _p[B.HIPS])
	_bones.set_bone_pose_rotation(B.HIPS, _g[B.HIPS].get_rotation_quaternion())
	for i in range(1, PersonData.BODY):
		_bones.set_bone_pose_rotation(i, (_g[PersonData.PARENTS[i]].transposed() * _g[i]).get_rotation_quaternion())
