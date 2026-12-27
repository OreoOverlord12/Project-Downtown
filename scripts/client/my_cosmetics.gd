class_name MyCosmetics
extends RefCounted
## The camos and weapon skins this player has put on. Saved by name, like the sights. One only counts while it's
## unlocked, see Progress.

static var _bodies: Array[String] = [] ## of the classes, in their order


static func _saved() -> Dictionary:
	var v: Variant = Settings.values.cosmetics
	return v if v is Dictionary else {}


static func bodies() -> Array[String]:
	if _bodies.is_empty():
		for d in ClassDef.load_all():
			_bodies.append(d.body)
	return _bodies


## 0 for none, or which one out of Cosmetics.CAMOS, counted from 1.
static func camo_of(body: String) -> int:
	var which := Cosmetics.CAMOS.find(str(_saved().get("camo/" + body, ""))) + 1
	return which if which == 0 or Progress.owns(Cosmetics.camo_id(body, which)) else 0


static func skin_of(gun: String) -> int:
	var which := Cosmetics.SKINS.find(str(_saved().get("skin/" + gun, ""))) + 1
	return which if which == 0 or Progress.owns(Cosmetics.skin_id(gun, which)) else 0


static func pick_camo(body: String, which: int) -> void:
	_put("camo/" + body, Cosmetics.CAMOS[which - 1] if which > 0 else "")


static func pick_skin(gun: String, which: int) -> void:
	_put("skin/" + gun, Cosmetics.SKINS[which - 1] if which > 0 else "")


static func _put(key: String, value: String) -> void:
	var all := _saved().duplicate()
	if value == "":
		all.erase(key)
	else:
		all[key] = value
	Settings.put("cosmetics", all)


## Everything that's on, the way it goes to the host and onto our own body, see Cosmetics.
static func all() -> PackedByteArray:
	var worn := PackedByteArray()
	var names := bodies()
	for c in Cosmetics.CLASSES:
		worn.append(camo_of(names[c]) if c < names.size() else 0)
	for gun in Cosmetics.GUNS:
		worn.append(skin_of(gun))
	return worn


## Writes down what really counts right now, so that something picked long ago doesn't jump on the moment
## it gets unlocked again after a reset.
static func settle() -> void:
	for body in bodies():
		if str(_saved().get("camo/" + body, "")) != "" and camo_of(body) == 0:
			pick_camo(body, 0)
	for gun in Cosmetics.GUNS:
		if str(_saved().get("skin/" + gun, "")) != "" and skin_of(gun) == 0:
			pick_skin(gun, 0)
