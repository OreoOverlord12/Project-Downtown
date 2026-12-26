class_name MyGear
extends RefCounted
## The guns this player has picked on the Weapons page. Saved by name, so that new guns can be
## added anywhere in the lists later. See Gear for what goes to the host.


static func _saved() -> Dictionary:
	var v: Variant = Settings.values.gear
	return v if v is Dictionary else {}


## Which one of "names" is saved under this key, or the first one.
static func _find(key: String, names: Array[String]) -> int:
	return maxi(names.find(str(_saved().get(key, ""))), 0)


static func _put(key: String, value: String) -> void:
	var all := _saved().duplicate()
	all[key] = value
	Settings.put("gear", all)


static func _models(guns: Array[WeaponDef]) -> Array[String]:
	var out: Array[String] = []
	for g in guns:
		out.append(g.model)
	return out


static func _nades(d: ClassDef) -> Array[String]:
	var out: Array[String] = []
	for g in d.grenades:
		out.append(g.model)
	return out


static func main_of(d: ClassDef) -> int:
	return _find("main_" + d.body, _models(d.primaries))


static func second_of(d: ClassDef) -> int:
	return _find(_key("second", d), _models(d.secondaries))


static func nade_of(d: ClassDef) -> int:
	return _find(_key("grenade", d), _nades(d))


## Up to 0.7.1 the second weapon and the grenade were the same for everybody. That pick still counts
## until there's one for this class. Carl had no choice of second weapons then.
static func _key(what: String, d: ClassDef) -> String:
	var own := what + "_" + d.body
	return own if _saved().has(own) or (what == "second" and d.body == "carl") else what


static func pick_main(d: ClassDef, i: int) -> void:
	_put("main_" + d.body, d.primaries[i].model)


static func pick_second(d: ClassDef, i: int) -> void:
	_put("second_" + d.body, d.secondaries[i].model)


static func pick_nade(d: ClassDef, i: int) -> void:
	_put("grenade_" + d.body, d.grenades[i].model)


static func all(defs: Array[ClassDef]) -> Gear:
	var g := Gear.new()
	for i in defs.size():
		g.put(i, main_of(defs[i]), second_of(defs[i]), nade_of(defs[i]))
	return g


## This class with the picked guns in its hands.
static func outfit(defs: Array[ClassDef], class_index: int) -> ClassDef:
	return all(defs).outfit(defs[class_index], class_index)
