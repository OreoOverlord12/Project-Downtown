class_name DoorModel
extends RefCounted
## Builds the moving part of a door.

const MODELS: Array[String] = ["door_wood", "door_front", "door_glass", "door_swing", "door_metal"]


static func build(frame: Node3D, info: MapDoor) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var leaves := 2 if info.double else 1
	var w := info.width / leaves
	var mat := Things.material(info.color)
	for i in leaves:
		var left := (i == 0) != (info.hinge_right and not info.double)
		var hinge := Node3D.new()
		hinge.position = Vector3(-info.width * 0.5 * (1.0 if left else -1.0), 0, 0)
		frame.add_child(hinge)
		# The models are 1 m wide and 2.1 m high, with the hinge on the left.
		var leaf := Node3D.new()
		leaf.position.y = 0.012
		leaf.rotation.y = 0.0 if left else PI
		leaf.scale = Vector3(w - 0.012, (info.height - 0.02) / 2.1, 1.0)
		hinge.add_child(leaf)
		Things.add(leaf, MODELS[info.style], mat)
		if info.style == MapDoor.Style.GLASS:
			var pane := Things.add(leaf, "glass_pane", load("res://textures/glass.tres"))
			pane.name = "Glass"
			pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.append(hinge)
	return out


## What splinters look like when it breaks.
static func splinter_color(info: MapDoor) -> Color:
	match info.style:
		MapDoor.Style.GLASS: return Color(0.80, 0.90, 0.94)
		MapDoor.Style.METAL, MapDoor.Style.SWING: return info.color.lerp(Color(0.6, 0.62, 0.64), 0.6)
	return info.color.lerp(Color(0.62, 0.46, 0.30), 0.55)
