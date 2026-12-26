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


static func second(defs: Array[ClassDef]) -> int:
	return _find("second", _models(defs[0].secondaries))


static func nade(defs: Array[ClassDef]) -> int:
	return _find("grenade", _nades(defs[0]))


static func pick_main(d: ClassDef, i: int) -> void:
	_put("main_" + d.body, d.primaries[i].model)


static func pick_second(defs: Array[ClassDef], i: int) -> void:
	_put("second", defs[0].secondaries[i].model)


static func pick_nade(defs: Array[ClassDef], i: int) -> void:
	_put("grenade", defs[0].grenades[i].model)


static func all(defs: Array[ClassDef]) -> Gear:
	var g := Gear.new()
	for i in defs.size():
		g.set_main(i, main_of(defs[i]))
	g.second = second(defs)
	g.nade = nade(defs)
	return g


## This class with the picked guns in its hands.
static func outfit(defs: Array[ClassDef], class_index: int) -> ClassDef:
	return all(defs).outfit(defs[class_index], class_index)
