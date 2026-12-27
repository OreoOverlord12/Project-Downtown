class_name OldPlayers
extends RefCounted
## Has somebody played on this PC before there was anything to unlock? Up to 0.7.5 everything was free,
## so those players keep all of it. The logbook of the Stats page knows about every match since 0.5.0.
## Whoever only played before that, or never stayed for long, left traces in the settings.

const FIRST := "0.8.0" ## the first version with progress
const LONG_ENOUGH := 300.0 ## seconds in a match, for those who never stayed until the end


## The version they played last, or "" if there's nothing. Only looked at once, see Progress.
static func last_version() -> String:
	var mine := PlayerCode.mine()
	var files := LogBook.files()
	files.reverse() # the newest first: one match is enough
	for path in files:
		var page := LogBook.read(path)
		if page != null and is_proof(page, mine):
			return page.version.get_slice(",", 0)
	var seen := Settings.text("news_seen") # a new player has this version in there
	return seen if Updater.is_newer(FIRST, seen) and has_traces(Settings.values) else ""


## A character was picked, a gun or sight chosen, or a friend joined.
static func has_traces(values: Dictionary) -> bool:
	return int(values.class_index) != 0 or not values.gear.is_empty() or not values.sights.is_empty() or values.join_address != ""


static func is_proof(page: LogPage, mine: String) -> bool:
	if not Updater.is_newer(FIRST, page.version.get_slice(",", 0)) or not (page.over or page.seconds >= LONG_ENOUGH):
		return false
	# Somebody of flesh and blood was in there and not only watching. It's this PC's own logbook; the
	# code is only different if its file got lost in the meantime.
	var people := {}
	for i in range(0, page.lives.size(), LogPage.LIFE):
		if page.codes[page.lives[i]] != "":
			people[page.codes[page.lives[i]]] = true
	return people.has(mine) or (not people.is_empty() and not page.codes.has(mine))
