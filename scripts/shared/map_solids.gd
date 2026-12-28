class_name MapSolids
extends Resource
## All the solid boxes of a generated map, stored in one list so a whole city loads quickly.
## Ten numbers per box: middle x y z, half size x y z, turn (yaw), tilt (pitch), layer, surface.
## Ground with bends and sloping banks doesn't fit into boxes. It's made of pieces, see below.

const STRIDE := 10

## What a box sounds and looks like when it's walked on or shot.
enum Surface { CONCRETE, WOOD, TILE, CARPET, GRASS, METAL, GLASS, DIRT, SOFT, WATER }

@export var boxes := PackedFloat32Array()

## All the windows. Twelve numbers each: middle x y z, the way it faces, width, height, bars
## across and up, kind (0 = window with bars, 1 = shop window, 2 = small one up high), and the
## color of the bars.
@export var panes := PackedFloat32Array()

const PANE := 12

## Solid pieces of any straight-edged shape without dents: all their corners in one list, and four numbers
## each: the first corner, how many, layer, surface. They are counted on after the boxes.
@export var corners := PackedVector3Array()
@export var pieces := PackedInt32Array()

const PIECE := 4


func count() -> int:
	return boxes.size() / STRIDE


func transform_of(i: int) -> Transform3D:
	var o := i * STRIDE
	var basis := Basis(Vector3.UP, boxes[o + 6]) * Basis(Vector3.RIGHT, boxes[o + 7])
	return Transform3D(basis, Vector3(boxes[o], boxes[o + 1], boxes[o + 2]))


func half_of(i: int) -> Vector3:
	var o := i * STRIDE
	return Vector3(boxes[o + 3], boxes[o + 4], boxes[o + 5])


func layer_of(i: int) -> int:
	return int(boxes[i * STRIDE + 8])


func surface_of(i: int) -> int:
	return int(boxes[i * STRIDE + 9]) if i < count() else pieces[(i - count()) * PIECE + 3]


func piece_count() -> int:
	return pieces.size() / PIECE


func corners_of(k: int) -> PackedVector3Array:
	return corners.slice(pieces[k * PIECE], pieces[k * PIECE] + pieces[k * PIECE + 1])


func layer_of_piece(k: int) -> int:
	return pieces[k * PIECE + 2]


func pane_count() -> int:
	return panes.size() / PANE
