class_name MySights
extends RefCounted
## What this player has put on their guns. Saved by name, so that new sights can be added
## anywhere in the lists later.


static func _saved(gun: String) -> Dictionary:
	var v: Variant = (Settings.values.sights as Dictionary).get(gun)
	return v if v is Dictionary else {}


static func of(gun: String) -> int:
	var id := str(_saved(gun).get("sight", ""))
	for i in Sights.list(gun).size():
		if Sights.list(gun)[i][0] == id:
			return i
	return 0


static func shape(gun: String) -> int:
	return clampi(int(str(_saved(gun).get("shape", 0))), 0, Sights.SHAPES.size() - 1)


static func color(gun: String) -> int:
	return clampi(int(str(_saved(gun).get("color", 0))), 0, Sights.COLORS.size() - 1)


static func all() -> PackedByteArray:
	var picked := PackedByteArray()
	for gun in Sights.GUNS:
		picked.append(of(gun))
	return picked


static func pick(gun: String, sight: int) -> void:
	_put(gun, "sight", str(Sights.entry(gun, sight)[0]))


static func pick_shape(gun: String, shape: int) -> void:
	_put(gun, "shape", shape)


static func pick_color(gun: String, color: int) -> void:
	_put(gun, "color", color)


static func _put(gun: String, key: String, value: Variant) -> void:
	var all := (Settings.values.sights as Dictionary).duplicate(true)
	var one := _saved(gun).duplicate()
	one[key] = value
	all[gun] = one
	Settings.put("sights", all)
