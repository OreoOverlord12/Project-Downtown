class_name PlayerCode
extends RefCounted
## A random code for this copy of the game. The logbook uses it to tell players apart without
## knowing who they are: it isn't made from anything personal, it stays the same when somebody
## changes their nickname, and it never shows up during a match.

const FILE := "user://player_code.txt"
const SIGNS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789" ## without the ones that look alike
const LENGTH := 8

static var _mine := ""


static func mine() -> String:
	if _mine == "":
		if FileAccess.file_exists(FILE):
			_mine = clean(FileAccess.get_file_as_string(FILE).strip_edges())
		if _mine == "":
			_mine = fresh()
			var f := FileAccess.open(FILE, FileAccess.WRITE)
			if f != null:
				f.store_string(_mine)
	return _mine


static func fresh() -> String:
	var out := ""
	for n in Crypto.new().generate_random_bytes(LENGTH):
		out += SIGNS[n % SIGNS.length()]
	return out


## Codes come from other people's computers, so anything that doesn't look like one is dropped.
static func clean(text: String) -> String:
	if text.length() != LENGTH:
		return ""
	for i in LENGTH:
		if text[i] not in SIGNS:
			return ""
	return text


## Easier to read: K7QM-2XPA.
static func pretty(code: String) -> String:
	return code.left(4) + "-" + code.substr(4)
