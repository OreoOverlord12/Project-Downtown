class_name MapPlan
extends Resource
## What the logbook needs to know about a map: its floors, and what each looks like from above.

@export var title := "Map"
@export var floor_names := PackedStringArray(["Ground floor"])
## How high each floor is in meters, from the bottom up. Halfway between two floors is where one
## ends and the next begins, so the top half of a staircase belongs to the upper floor.
@export var floor_heights := PackedFloat32Array([0.0])
## A picture of every floor from above, and the part of the map they all show (x and z in meters).
@export var picture_paths := PackedStringArray()
@export var area := Rect2(-60, -32, 120, 64)


## The plan that belongs to a map, or null: maps/city.tscn has maps/city/plan.tres.
static func of(map_path: String) -> MapPlan:
	var path := map_path.trim_suffix(".tscn") + "/plan.tres"
	return load(path) as MapPlan if ResourceLoader.exists(path) else null


func floor_at(y: float) -> int:
	var f := 0
	for i in range(1, floor_heights.size()):
		if y >= (floor_heights[i - 1] + floor_heights[i]) * 0.5:
			f = i
	return f
