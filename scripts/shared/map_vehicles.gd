class_name MapVehicles
extends Resource
## The parked cars, the truck and the bus of a map: what and where they are, which hit boxes are theirs, and which
## corners and triangles of the map's big meshes show them. Written by extras/tests/import_vehicles.gd.

enum Kind { SEDAN, HATCH, SUV, PICKUP, TRUCK, BUS, MOVER, SCHOOL, CAMPER }

## The room each kind takes, standing on the ground and looking along its own z: from and to.
const LOW: Array[Vector3] = [Vector3(-1.08, 0, -2.34), Vector3(-1.06, 0, -2.02), Vector3(-1.14, 0, -2.34), Vector3(-1.14, 0, -2.73), Vector3(-1.2, 0, -3.3), Vector3(-1.6, 0, -5.65), Vector3(-1.28, 0, -5.06), Vector3(-1.34, 0, -5.56), Vector3(-1.3, 0, -3.8)]
const HIGH: Array[Vector3] = [Vector3(1.08, 1.75, 2.34), Vector3(1.06, 1.68, 2.07), Vector3(1.14, 1.82, 2.40), Vector3(1.14, 1.82, 2.68), Vector3(1.2, 3.1, 3.18), Vector3(1.6, 3.2, 5.65), Vector3(1.28, 3.26, 3.58), Vector3(1.34, 3.0, 5.42), Vector3(1.3, 3.32, 3.77)]

## How high the pile of rubble is that's left of each kind, and how much of its width and length that covers. The same
## numbers for what you see and for what stops you and your bullets.
const WRECK_HIGH: Array[float] = [0.55, 0.55, 0.6, 0.6, 1.05, 1.1, 1.05, 1.1, 1.05]
## How much bigger than a car the dents and the flames are.
const BIG: Array[float] = [1.0, 1.0, 1.0, 1.0, 1.3, 1.6, 1.4, 1.6, 1.4]
const WRECK_WIDE := 0.88
const WRECK_LONG := 0.8

@export var kinds := PackedByteArray()
@export var places := PackedFloat32Array() ## for each: x, y, z and which way it looks
@export var solids: Array[PackedInt32Array] = [] ## for each: its boxes, as numbers in MapSolids
@export var panes: Array[PackedInt32Array] = [] ## for each: its windows that can be shot out, by their number. Empty for maps without any
@export var surfaces := PackedStringArray() ## the meshes they're part of, as "node/surface"
## For each vehicle and mesh: which vehicle, which mesh, the runs of corners it has there (from, how many, ...) and its
## triangles, counted in those runs.
@export var parts: Array[Dictionary] = []


func count() -> int:
	return kinds.size()


func place(i: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, places[i * 4 + 3]), Vector3(places[i * 4], places[i * 4 + 1], places[i * 4 + 2]))


## In the vehicle's own measures.
func room(i: int) -> AABB:
	return AABB(LOW[kinds[i]], HIGH[kinds[i]] - LOW[kinds[i]])


## The room a wreck of it takes, in the vehicle's own measures.
func wreck_room(i: int) -> AABB:
	var box := room(i)
	var size := Vector3(box.size.x * WRECK_WIDE, WRECK_HIGH[kinds[i]], box.size.z * WRECK_LONG)
	return AABB(Vector3(-size.x * 0.5, 0.0, box.get_center().z - size.z * 0.5), size)


## The middle of it, about where its engine or seats are.
func middle(i: int) -> Vector3:
	var box := room(i)
	return place(i) * Vector3(box.get_center().x, minf(box.get_center().y, 1.1), box.get_center().z)


## How far a point is from the vehicle's room: 0 inside of it.
func distance(i: int, point: Vector3) -> float:
	var xf := place(i)
	var box := room(i)
	var at := xf.affine_inverse() * point
	return at.distance_to(at.clamp(box.position, box.end))
