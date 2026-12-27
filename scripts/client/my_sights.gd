class_name MySights
extends RefCounted
## What this player has put on their guns. Saved by name, so that new sights can be added
## anywhere in the lists later. A red dot and a scope each have their own shape and color.
##
## A sight only counts while it's unlocked, see Progress. Otherwise it's the one the gun comes with.


static func _saved(gun: String) -> Dictionary:
	var v: Variant = (Settings.values.sights as Dictionary).get(gun)
	return v if v is Dictionary else {}


static func of(gun: String) -> int:
	var id := str(_saved(gun).get("sight", ""))
	for i in Sights.list(gun).size():
		if Sights.list(gun)[i][0] == id:
			return i if Progress.owns_sight(gun, i) else 0
	return 0


## "shape", "color" or "own" for a red dot, the same with "mark_" in front for a scope.
static func _key(what: String, kind: Sights.Kind) -> String:
	return ("mark_" if kind == Sights.Kind.SCOPE else "") + what


## Out of Sights.SHAPES for a red dot, out of Sights.MARKS for a scope.
static func shape(gun: String, kind := Sights.Kind.DOT) -> int:
	var most := (Sights.MARKS if kind == Sights.Kind.SCOPE else Sights.SHAPES).size() - 1
	return clampi(int(str(_saved(gun).get(_key("shape", kind), 0))), 0, most)


## Which color is picked: one out of Sights.COLORS, or Sights.OWN.
static func color_pick(gun: String, kind := Sights.Kind.DOT) -> int:
	return clampi(int(str(_saved(gun).get(_key("color", kind), 0))), 0, Sights.OWN)


## The sixth color, from the color wheel.
static func own(gun: String, kind := Sights.Kind.DOT) -> Color:
	return Color.from_string(str(_saved(gun).get(_key("own", kind), "")), Color(1.0, 0.45, 0.95))


static func color(gun: String, kind := Sights.Kind.DOT) -> Color:
	var i := color_pick(gun, kind)
	return own(gun, kind) if i == Sights.OWN else Sights.COLORS[i]


static func all() -> PackedByteArray:
	var picked := PackedByteArray()
	for gun in Sights.GUNS:
		picked.append(of(gun))
	return picked


## See MyGear.settle().
static func settle() -> void:
	for gun in Sights.GUNS:
		if str(_saved(gun).get("sight", "")) not in ["", Sights.entry(gun, of(gun))[0]]:
			pick(gun, of(gun))


static func pick(gun: String, sight: int) -> void:
	_put(gun, {"sight": str(Sights.entry(gun, sight)[0])})


static func pick_shape(gun: String, kind: Sights.Kind, i: int) -> void:
	_put(gun, {_key("shape", kind): i})


static func pick_color(gun: String, kind: Sights.Kind, i: int) -> void:
	_put(gun, {_key("color", kind): i})


static func pick_own(gun: String, kind: Sights.Kind, c: Color) -> void:
	_put(gun, {_key("own", kind): c.to_html(false), _key("color", kind): Sights.OWN})


static func _put(gun: String, what: Dictionary) -> void:
	var everything := (Settings.values.sights as Dictionary).duplicate(true)
	var one := _saved(gun).duplicate()
	one.merge(what, true)
	everything[gun] = one
	Settings.put("sights", everything)
