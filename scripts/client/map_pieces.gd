class_name MapPieces
extends Resource
## How the breakable things of a map look. They are part of the big city meshes until something
## happens to them, so that a whole street stays one draw call. This says which corners of which mesh
## belong to what, and has a copy of them for the pieces that fly around. Servers don't need it.

## Which mesh and surface: "street0/0".
@export var surfaces: PackedStringArray
## Which material that is: 0 = props, 1 = signs, 2 = leaves.
@export var looks: PackedInt32Array
## Five numbers per run of corners: surface, first corner there, how many, the part it belongs to
## (a board, a leg, a lid...), and the first corner in the lists below.
@export var runs: PackedInt32Array
## Four numbers per thing: its first run, how many, its first corner and how many.
@export var things: PackedInt32Array
@export var corners: PackedVector3Array
@export var normals: PackedVector3Array
@export var uvs: PackedVector2Array
@export var colors: PackedByteArray
@export var other_colors: PackedByteArray ## when the houses swap colors
@export var info: PackedByteArray
@export var light: PackedByteArray
## Triangles, as numbers in the lists above; and where those of each thing start, with the end of the
## last one added.
@export var triangles: PackedInt32Array
@export var first_triangle: PackedInt32Array
