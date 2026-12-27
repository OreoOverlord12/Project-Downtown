class_name MapBareLight
extends Resource
## The shadows of the breakable things are painted into the light of the map. This knows how the floor
## and the wall behind each of them look without it. Made by extras/map/bare.py, bare_light.py and whose.py.

## The whole light map without any breakable things, at half its size.
@export var light: Texture2D
## And without the light of the lamps that can break. Black wherever none of them shines.
@export var dark: Texture2D
## The light map is cut into cells: how many there are across and down.
@export var cells_across := 0
@export var cells_down := 0
## The cells that change with each thing, and where those of each thing start, with the end added.
@export var cells: PackedInt32Array
@export var first_cell: PackedInt32Array
## The same for the light of each lamp: the cells it shines on.
@export var lamp_cells: PackedInt32Array
@export var first_lamp_cell: PackedInt32Array
## Corners of other things whose light changes: surface, corner, light with it and without it.
@export var surfaces: PackedStringArray
@export var corners: PackedInt32Array
@export var first_corner: PackedInt32Array
