class_name News
extends RefCounted
## What changed in each version, oldest first. The texts are in whats_new.json, and the page on
## GitHub uses the same ones.

const FILE := "res://whats_new.json"
const BEFORE := "0.5.5" ## who comes from a version that didn't keep track of this

static var _all: Array[Dictionary] = []


static func all() -> Array[Dictionary]:
	if _all.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if data is Array:
			_all.assign(data)
	return _all


## The oldest page that this player hasn't seen, or -1.
static func first_unseen() -> int:
	var seen := Settings.text("news_seen")
	if seen == "":
		return -1
	if Updater.is_newer(seen, Updater.mine()):
		# They went back from a beta. What comes after this version is new to them again.
		mark_seen()
		return -1
	var list := all()
	for i in list.size():
		if Updater.is_newer(str(list[i].version), seen):
			return i
	return -1


static func mark_seen() -> void:
	if Settings.text("news_seen") != Updater.mine():
		Settings.put("news_seen", Updater.mine())
		Settings.save_file()
