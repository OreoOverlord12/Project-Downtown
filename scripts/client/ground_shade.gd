class_name GroundShade
extends MultiMeshInstance3D
## Soft dark patches on the floor under everybody and everything that moves. The sun's own
## shadows are separate; these also work indoors and in the shade.

const MOST := 64
const FAR := 38.0 ## nobody notices them farther away
const SIZE := 1.9
const LIFT := 0.026 ## above the floor, and above rugs
const REACH := 0.34 ## how far around someone the floor gets checked for edges
const DIRS: Array[Vector3] = [Vector3(REACH, 0, 0), Vector3(-REACH, 0, 0), Vector3(0, 0, REACH), Vector3(0, 0, -REACH)]
const NO_FEET := Color(9, 9, 9, 9)

var _world: SimWorld
var _edges: Dictionary[int, Vector2] = {} ## by player: where the floor ends around them
var _turn := 0
var _count := 0
var _eye := Vector3.ZERO


func setup(world: SimWorld) -> void:
	_world = world
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = plane
	mm.instance_count = MOST
	mm.visible_instance_count = 0
	mm.custom_aabb = Effects.EVERYWHERE
	multimesh = mm
	material_override = load("res://shaders/ready/ground_shade.tres")
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func begin(eye: Vector3) -> void:
	_eye = eye
	_count = 0
	_turn += 1


func finish() -> void:
	multimesh.visible_instance_count = _count


## Under a person. "feet" is where they stand; both soles are measured from there.
func person(id: int, feet: Vector3, on_ground: bool, left: Vector3, right: Vector3, part := 1.0) -> void:
	var far := feet.distance_to(_eye)
	if far > FAR:
		return
	if feet.y < _world.water_at(feet) - 0.1:
		return # nobody sees the bed of a creek that well
	var floor_y := feet.y
	if not on_ground:
		if not _world.ray_floor(feet + Vector3(0, 0.3, 0), feet - Vector3(0, 2.6, 0)):
			return
		floor_y = _world.ray_pos.y
		part *= clampf(1.0 - (feet.y - floor_y) / 2.6, 0.0, 1.0)
	elif far < 16.0 and (posmod(_turn + id, 4) == 0 or not _edges.has(id)):
		_edges[id] = _look_around(feet)
	var ends: Vector2 = _edges.get(id, Vector2.ZERO) if on_ground and far < 16.0 else Vector2.ZERO
	var up_l := clampf((feet.y + left.y - floor_y - 0.02) / 0.30, 0.0, 1.0)
	var up_r := clampf((feet.y + right.y - floor_y - 0.02) / 0.30, 0.0, 1.0)
	_put(Vector3(feet.x, floor_y, feet.z), SIZE, part, Color(left.x, left.z, right.x, right.z), Color(ends.x, ends.y, up_l, up_r))


## Under anything else: the RC car, a first aid kit, somebody lying on the ground.
func thing(spot: Vector3, size: float, part: float, drop := 0.0) -> void:
	if spot.distance_to(_eye) > FAR:
		return
	if drop > 0.0:
		if not _world.ray_floor(spot + Vector3(0, 0.15, 0), spot - Vector3(0, drop, 0)):
			return
		part *= clampf(1.0 - (spot.y - _world.ray_pos.y) / drop, 0.0, 1.0)
		spot = _world.ray_pos
	_put(spot, size, part, NO_FEET, Color(0, 0, 0, 0))


func _put(spot: Vector3, size: float, part: float, feet: Color, edge: Color) -> void:
	if _count >= MOST or part < 0.02 or spot.y < _world.water_at(spot) - 0.1:
		return
	part *= 1.0 - smoothstep(FAR * 0.75, FAR, spot.distance_to(_eye))
	multimesh.set_instance_transform(_count, Transform3D(Basis(Vector3(size, 0, 0), Vector3(0, maxf(part, 0.01), 0), Vector3(0, 0, size)), spot + Vector3(0, LIFT, 0)))
	multimesh.set_instance_custom_data(_count, feet)
	multimesh.set_instance_color(_count, edge)
	_count += 1


## On a curb or on stairs the patch mustn't hang in the air: finds the sides where the floor
## drops away.
func _look_around(feet: Vector3) -> Vector2:
	var open: Array[float] = [0.0, 0.0, 0.0, 0.0]
	for i in 4:
		var from := feet + DIRS[i] + Vector3(0, 0.25, 0)
		if not _world.ray_floor(from, from - Vector3(0, 0.32, 0)):
			open[i] = 1.0
	return Vector2(open[0] - open[1], open[2] - open[3])


func forget(id: int) -> void:
	_edges.erase(id)
