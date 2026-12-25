class_name PersonData
extends Resource
## How one of the players looks: the dressed body, its paint sheet, and where the joints
## are while standing still with the arms half down. The first 21 bones are the body; after
## them come 15 finger bones per hand, thumb first.

const BONES: PackedStringArray = ["hips", "spine", "chest", "neck", "head", "clav_l", "arm_l", "fore_l", "hand_l", "clav_r", "arm_r", "fore_r", "hand_r", "thigh_l", "shin_l", "foot_l", "toe_l", "thigh_r", "shin_r", "foot_r", "toe_r"]
const PARENTS: PackedInt32Array = [-1, 0, 1, 2, 3, 2, 5, 6, 7, 2, 9, 10, 11, 0, 13, 14, 15, 0, 17, 18, 19]
const BODY := 21
const FINGERS := 15
enum Bone {HIPS, SPINE, CHEST, NECK, HEAD, CLAV_L, ARM_L, FORE_L, HAND_L, CLAV_R, ARM_R, FORE_R, HAND_R, THIGH_L, SHIN_L, FOOT_L, TOE_L, THIGH_R, SHIN_R, FOOT_R, TOE_R}

@export var body: ArrayMesh
@export var arms: ArrayMesh ## the two arms again, finer, for the first person view
@export var sheet: Texture2D
@export var joints := PackedVector3Array()
## Where the shirt number goes, chest and back: sideways, up from the floor, and how tall (meters).
@export var number_front := Vector3(0.0, 1.25, 0.20)
@export var number_back := Vector3(0.0, 1.28, 0.24)
## How the hands hold everything, worked out in advance so that fingers touch the gun without
## sinking in. "rifle/l" is the left hand on the rifle, "rifle_mag/l" on its magazine. Each is
## 72 numbers: the hand's direction (9), the wrist (3), and 15 finger joints (4 each).
@export var holds: Dictionary[String, PackedFloat32Array] = {}
@export var hold_size := Vector2.ONE ## length of the hands those were made for (left, right)

## One hand on one thing, as seen from the gun.
class Hold:
	var wrist := Transform3D.IDENTITY
	var fingers: Array[Quaternion] = []

static var _loaded := {}
var _holds := {}


static func parent_of(i: int) -> int:
	if i < BODY:
		return PARENTS[i]
	var k := (i - BODY) % FINGERS
	return i - 1 if k % 3 != 0 else (Bone.HAND_L if i < BODY + FINGERS else Bone.HAND_R)


static func bone_name(i: int) -> String:
	return BONES[i] if i < BODY else "finger%d" % (i - BODY)


func hold(key: String) -> Hold:
	if key == "fist/l" and not _holds.has(key):
		# Like holding the SMG's front grip, only that nothing is in the way of the fingers.
		var grip := hold("smg/l")
		var fist := Hold.new()
		fist.wrist = grip.wrist
		for i in FINGERS:
			# All four fingers bend like the middle one, which wraps around it best.
			var q := grip.fingers[i if i < 3 else 6 + i % 3]
			var angle := wrapf(q.get_angle(), -PI, PI)
			var least := 0.3 if i < 3 else 1.25
			fist.fingers.append(Quaternion(q.get_axis(), clampf(angle * 1.4, -1.6, 1.6) if absf(angle) > least else least * signf(angle)) if absf(angle) > 0.02 else q)
		_holds[key] = fist
	if not _holds.has(key):
		var h := Hold.new()
		var v: PackedFloat32Array = holds.get(key, PackedFloat32Array())
		if v.size() < 72:
			for i in FINGERS:
				h.fingers.append(Quaternion.IDENTITY)
		else:
			var turn := Basis(Vector3(v[0], v[3], v[6]), Vector3(v[1], v[4], v[7]), Vector3(v[2], v[5], v[8]))
			# Bigger or smaller hands than the ones it was made for keep the palm in place.
			var s := 0 if key.ends_with("/l") else 1
			var wrist: int = Bone.HAND_L if s == 0 else Bone.HAND_R
			var knuckle := joints[BODY + FINGERS * s + 6] - joints[wrist]
			var palm := turn * knuckle * 0.75
			h.wrist = Transform3D(turn, Vector3(v[9], v[10], v[11]) + palm * (hold_size[s] / knuckle.length() - 1.0))
			for i in FINGERS:
				h.fingers.append(Quaternion(v[12 + i * 4], v[13 + i * 4], v[14 + i * 4], v[15 + i * 4]).normalized())
		_holds[key] = h
	return _holds[key]


static func of(d: ClassDef, older := false) -> PersonData:
	# the name comes from the host, so only ever use it to pick one of our own characters
	var who := d.body if d.body.is_valid_ascii_identifier() else "jim"
	if older:
		who += "_old"
	if not _loaded.has(who):
		var path := "res://models/%s.res" % who
		_loaded[who] = (load(path) as PersonData) if ResourceLoader.exists(path) else null
	if _loaded[who] == null:
		return of(d) if older else load("res://models/jim.res") as PersonData
	return _loaded[who]


func skin() -> Skin:
	var s := Skin.new()
	for i in joints.size():
		s.add_bind(i, Transform3D(Basis.IDENTITY, -joints[i]))
	return s


func skeleton() -> Skeleton3D:
	var k := Skeleton3D.new()
	for i in joints.size():
		k.add_bone(bone_name(i))
	for i in joints.size():
		var up := parent_of(i)
		if up >= 0:
			k.set_bone_parent(i, up)
		k.set_bone_rest(i, Transform3D(Basis.IDENTITY, joints[i] - (joints[up] if up >= 0 else Vector3.ZERO)))
	k.reset_bone_poses()
	return k
