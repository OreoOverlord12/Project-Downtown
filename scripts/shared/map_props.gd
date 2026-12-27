class_name MapProps
extends Resource
## Everything on a generated map that can break: what it is, where it stands and its hit boxes.
## Made by extras/map/breakables.py. What each kind can take is in Breakable.

const STRIDE := 15

## The names of the kinds, see Breakable.KINDS.
@export var kinds: PackedStringArray
## Fifteen numbers per thing: kind, where it stands x y z, turn (yaw), its lowest corner x y z and its
## highest x y z (seen from where it stands), the thing it stands on (or -1), its first box and how
## many, and a second thing it stands on (or -1).
@export var things := PackedFloat32Array()
## Hit boxes, with the same ten numbers as in MapSolids.
@export var boxes := PackedFloat32Array()


func count() -> int:
	return things.size() / STRIDE


func kind_of(i: int) -> String:
	return kinds[int(things[i * STRIDE])]


func place_of(i: int) -> Transform3D:
	var o := i * STRIDE
	return Transform3D(Basis(Vector3.UP, things[o + 4]), Vector3(things[o + 1], things[o + 2], things[o + 3]))


func bounds_of(i: int) -> AABB:
	var o := i * STRIDE
	var low := Vector3(things[o + 5], things[o + 6], things[o + 7])
	return AABB(low, Vector3(things[o + 8], things[o + 9], things[o + 10]) - low)


## The number of the thing below it, counted like the others from 0, or -1.
func stands_on(i: int) -> int:
	return int(things[i * STRIDE + 11])


## A crate on two others needs both of them.
func also_on(i: int) -> int:
	return int(things[i * STRIDE + 14])


func boxes_of(i: int) -> Vector2i:
	return Vector2i(int(things[i * STRIDE + 12]), int(things[i * STRIDE + 13]))


func box_transform(k: int) -> Transform3D:
	var o := k * MapSolids.STRIDE
	return Transform3D(Basis(Vector3.UP, boxes[o + 6]) * Basis(Vector3.RIGHT, boxes[o + 7]), Vector3(boxes[o], boxes[o + 1], boxes[o + 2]))


func box_half(k: int) -> Vector3:
	var o := k * MapSolids.STRIDE
	return Vector3(boxes[o + 3], boxes[o + 4], boxes[o + 5])


func box_layer(k: int) -> int:
	return int(boxes[k * MapSolids.STRIDE + 8])
