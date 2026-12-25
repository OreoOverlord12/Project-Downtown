@tool
class_name MapBlock
extends CSGBox3D
## A building block for maps. Drag the orange dots in the 3D view to resize it, move or
## rotate it like anything else, and pick a Style in the Inspector.
## When the game starts, every block becomes solid automatically.

enum Style { FLOOR, WALL, RED, BLUE, ACCENT, CRATE, INVISIBLE }

const MATERIALS: Array[String] = [
	"res://textures/floor.tres",
	"res://textures/wall.tres",
	"res://textures/red.tres",
	"res://textures/blue.tres",
	"res://textures/accent.tres",
	"res://textures/crate.tres",
	"res://textures/invisible.tres",
]

## Invisible blocks stop players, but bullets and grenades fly through them.
@export var style := Style.WALL:
	set(value):
		style = value
		_apply()


func _ready() -> void:
	_apply()


func _apply() -> void:
	if ResourceLoader.exists(MATERIALS[style]):
		material = load(MATERIALS[style])
