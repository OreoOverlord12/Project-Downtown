class_name MyGear
extends RefCounted
## The weapons and grenades this player has picked on the Weapons page. Saved by name, so that new ones can
## be added anywhere in the lists later. See Gear for what goes to the host.
##
## A pick only counts while that thing is unlocked, see Progress. Otherwise it's the usual one.


static func _saved() -> Dictionary:
	var v: Variant = Settings.values.gear
	return v if v is Dictionary else {}


## Which one of "names" is saved under this key, as long as "has" says that it's unlocked. Otherwise the first
## one that is.
static func _find(key: String, names: Array[String], has: Callable) -> int:
	var i := maxi(names.find(str(_saved().get(key, ""))), 0)
	if has.call(names[i]):
		return i
	for k in names.size():
		if has.call(names[k]):
			return k
	return 0


static func _put(key: String, value: String) -> void:
	var all := _saved().duplicate()
	all[key] = value
	Settings.put("gear", all)


static func _models(things: Array) -> Array[String]:
	var out: Array[String] = []
	for g: Resource in things:
		out.append(String(g.get("model")))
	return out


static func main_of(d: ClassDef) -> int:
	return _find("main_" + d.body, _models(d.primaries), Progress.owns_gun)


static func second_of(d: ClassDef) -> int:
	return _find(_key("second", d), _models(d.secondaries), Progress.owns_gun)


## Up to 0.8.0 the bat was a second weapon. Whoever took it along then still does.
static func melee_of(d: ClassDef) -> int:
	var key := "melee_" + d.body
	if not _saved().has(key) and str(_saved().get(_key("second", d), "")) == "bat":
		key = _key("second", d)
	return _find(key, _models(d.melees), Progress.owns_gun)


static func nade_of(d: ClassDef) -> int:
	return _find(_key("grenade", d), _models(d.grenades), Progress.owns_grenade)


## Up to 0.7.1 the second weapon and the grenade were the same for everybody. That pick still counts
## until there's one for this class. Carl had no choice of second weapons then.
static func _key(what: String, d: ClassDef) -> String:
	var own := what + "_" + d.body
	return own if _saved().has(own) or (what == "second" and d.body == "carl") else what


static func pick_main(d: ClassDef, i: int) -> void:
	_put("main_" + d.body, d.primaries[i].model)


static func pick_second(d: ClassDef, i: int) -> void:
	pick_melee(d, melee_of(d)) # before a bat from back then gets lost
	_put("second_" + d.body, d.secondaries[i].model)


static func pick_melee(d: ClassDef, i: int) -> void:
	_put("melee_" + d.body, d.melees[i].model)


static func pick_nade(d: ClassDef, i: int) -> void:
	_put("grenade_" + d.body, d.grenades[i].model)


static func all(defs: Array[ClassDef]) -> Gear:
	var g := Gear.new()
	g.classes_open = 0
	for i in defs.size():
		var d := defs[i]
		g.put(i, main_of(d), second_of(d), nade_of(d), melee_of(d))
		g.classes_open |= int(Progress.has_character(d)) << i
		g.mains_open[i] = _open(d.primaries, Progress.owns_gun)
		g.seconds_open[i] = _open(d.secondaries, Progress.owns_gun)
		g.melees_open[i] = _open(d.melees, Progress.owns_gun)
		g.nades_open[i] = _open(d.grenades, Progress.owns_grenade)
	return g


## One bit for everything that is unlocked.
static func _open(things: Array, has: Callable) -> int:
	var bits := 0
	var names := _models(things)
	for k in names.size():
		bits |= int(has.call(names[k])) << k
	return bits


## Writes down what really counts right now. Without this something that was picked long ago would
## jump into their hands the moment they buy it.
static func settle(defs: Array[ClassDef]) -> void:
	for d in defs:
		if _saved().has("main_" + d.body) and not Progress.owns_gun(str(_saved()["main_" + d.body])):
			pick_main(d, main_of(d))
		var second := str(_saved().get(_key("second", d), ""))
		if second != "" and (second == "bat" or not Progress.owns_gun(second)):
			pick_second(d, second_of(d))
		if _saved().has("melee_" + d.body) and not Progress.owns_gun(str(_saved()["melee_" + d.body])):
			pick_melee(d, melee_of(d))
		var nade := str(_saved().get(_key("grenade", d), ""))
		if nade != "" and not Progress.owns_grenade(nade):
			pick_nade(d, nade_of(d))


## This class with what they picked.
static func outfit(defs: Array[ClassDef], class_index: int) -> ClassDef:
	return all(defs).outfit(defs[class_index], class_index)
