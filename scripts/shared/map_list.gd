class_name MapList
extends RefCounted
## The maps people can pick, and the game modes. The menu shows the first map in the background.

const MODES: Array[String] = ["Team Deathmatch"]

class Entry:
	var id := ""
	var path := ""
	var title := ""
	var about := "" ## one line for the menu
	var most := 8 ## people per team, at most
	var usual := 6 ## bots fill a team up to this many, if nobody says otherwise
	var goal := 50 ## kills to win, if nobody says otherwise
	var big_goal := 50 ## and with more people than usual

	func _init(p_id: String, p_title: String, p_about: String, p_most: int, p_usual: int, p_goal: int, p_big_goal: int) -> void:
		id = p_id
		path = "res://maps/%s.tscn" % p_id
		title = p_title
		about = p_about
		most = p_most
		usual = p_usual
		goal = p_goal
		big_goal = p_big_goal

	func goal_for(per_team: int) -> int:
		return big_goal if per_team > usual else goal

	func picture() -> Texture2D:
		var p := "res://textures/map_%s.webp" % id
		return load(p) if ResourceLoader.exists(p) else null

	## Some settings are kept for each map. The city uses the names from before there was a second one.
	func setting(name: String) -> String:
		return name if path == GameConst.CITY else "%s_%s" % [name, id]

static var _all: Array[Entry] = []


static func all() -> Array[Entry]:
	if _all.is_empty():
		_all = [
			Entry.new("city", "City", "Main Street and the houses at both ends.", 8, 6, 50, 50),
			Entry.new("creekside", "Creekside", "A suburb on both sides of a creek. Five times as big.", 16, 12, 100, 150),
		]
	return _all


## The one after "last", so that they take turns.
static func after(list: Array[Entry], last: String) -> Entry:
	for i in list.size():
		if list[i].id == last:
			return list[(i + 1) % list.size()]
	return list[0]


## The map with that path or that name, or the first one.
static func of(path_or_id: String) -> Entry:
	for e in all():
		if e.path == path_or_id or e.id == path_or_id:
			return e
	return all()[0]


static func has(path: String) -> bool:
	return all().any(func(e: Entry) -> bool: return e.path == path) and ResourceLoader.exists(path)


## The same number for everybody who has the same maps to choose from. Games only find each other if it matches.
## Whether both really have the same version of a map comes out when somebody joins, see GameMap.fingerprint().
static func check() -> int:
	return "|".join(all().map(func(e: Entry) -> String: return e.path)).hash() & 0x7FFFFFFF
