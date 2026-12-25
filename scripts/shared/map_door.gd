@tool
class_name MapDoor
extends Marker3D
## A door. Put it in the middle of a doorway, on the floor. The blue arrow points through
## the doorway. It opens by itself when someone walks up to it.

enum Style { WOOD, FRONT, GLASS, SWING, METAL }

@export_range(0.5, 6.0, 0.05) var width := 1.0
@export_range(1.5, 4.0, 0.05) var height := 2.1
@export var style := Style.WOOD
## Two halves that open away from each other.
@export var double := false
## Hangs on the other side. For doors that would otherwise cover something when they stand open,
## like the stairs next to them.
@export var hinge_right := false
@export var color := Color(1, 1, 1)
## Stays shut for this team (0 = red, 1 = blue, -1 = open to everyone). For the houses.
@export_range(-1, 1, 1) var keeps_out := -1
