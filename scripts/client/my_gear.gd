class_name MyGear
extends RefCounted
## The guns this player has picked on the Weapons page. Saved by name, so that new guns can be
## added anywhere in the lists later. See Gear for what goes to the host.
##
## A pick only counts while that gun is unlocked, see Progress. Otherwise it's the usual one.


static func _saved() -> Dictionary:
	var v: Variant = Settings.values.gear
	return v if v is Dictionary else {}


## Which one of "names" is saved under this key, or the first one.
static func _find(key: String, names: Array[String]) -> int:
	return maxi(names.find(str(_saved().get(key, ""))), 0)


## The same for guns, but only among those that are unlocked.
static func _find_gun(key: String, guns: Array[WeaponDef]) -> int:
	var i := _find(key, _models(guns))
	if Progress.owns_gun(guns[i].model):
		return i
	for k in guns.size():
		if Progress.owns_gun(guns[k].model):
			return k
	return 0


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
	return _find_gun("main_" + d.body, d.primaries)


static func second_of(d: ClassDef) -> int:
	return _find_gun(_key("second", d), d.secondaries)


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
	g.classes_open = 0
	for i in defs.size():
		g.put(i, main_of(defs[i]), second_of(defs[i]), nade_of(defs[i]))
		g.classes_open |= int(Progress.has_character(defs[i])) << i
		g.mains_open[i] = _open(defs[i].primaries)
		g.seconds_open[i] = _open(defs[i].secondaries)
	return g


## One bit for every gun that is unlocked.
static func _open(guns: Array[WeaponDef]) -> int:
	var bits := 0
	for k in guns.size():
		bits |= int(Progress.owns_gun(guns[k].model)) << k
	return bits


## Writes down what really counts right now. Without this a gun that somebody picked long ago would
## jump into their hands the moment they buy it.
static func settle(defs: Array[ClassDef]) -> void:
	for d in defs:
		if _saved().has("main_" + d.body) and not Progress.owns_gun(str(_saved()["main_" + d.body])):
			pick_main(d, main_of(d))
		var second := str(_saved().get(_key("second", d), ""))
		if second != "" and not Progress.owns_gun(second):
			pick_second(d, second_of(d))


## This class with the picked guns in its hands.
static func outfit(defs: Array[ClassDef], class_index: int) -> ClassDef:
	return all(defs).outfit(defs[class_index], class_index)
