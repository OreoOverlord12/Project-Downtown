class_name ProgressFile
extends RefCounted
## Reads and writes the file with somebody's progress. Whatever happens to the PC in the meantime,
## there's always at least one whole copy on the disk:
##
##   progress.json          the latest one
##   progress.backup.json   the one before
##   progress.new.json      only there while a new one is being written, or if that was interrupted
##
## Every copy has a number that goes up (rev) and a sum that proves nothing in it got damaged (check).
## Reading takes the whole copy with the highest number. A damaged file is never thrown away: it moves
## aside, and what can still be read in it is used if there's nothing better.
##
## The sum finds accidents, not cheaters. Everything is on the player's own PC, so whoever really wants
## to can change it.

const FORMAT := 1 ## goes up when the file changes in a way that old copies have to be changed for
const MOST := 9_000_000_000_000_000 ## bigger whole numbers don't survive in a JSON file
const MATCHES_KEPT := 100 ## so many matches are remembered, so that none pays twice
const LONGEST := 4_000_000 ## bytes; more can't be right

enum State {
	NONE, ## there is no file: somebody new
	GOOD,
	BACKUP, ## the latest one was damaged or gone, so this is the one before
	MENDED, ## something in it couldn't be right, and was put in order
	SAVED_PARTS, ## only parts of a damaged file
	LOST, ## damaged, and nothing in it was of any use
}

## Tests use one of their own, see About.testing().
static var folder := "user://testing/progress" if About.testing() else "user://progress"

class Found:
	var state := State.NONE
	var data := {}
	var when := 0 ## that copy was written at this time


static func main_path() -> String:
	return folder.path_join("progress.json")


static func backup_path() -> String:
	return folder.path_join("progress.backup.json")


static func new_path() -> String:
	return folder.path_join("progress.new.json")


## Somebody new.
static func fresh() -> Dictionary:
	return {
		"format": FORMAT, "rev": 0,
		"earned": 0, "spent": 0, "balance": 0,
		"characters": false, ## all of them are unlocked
		"owned": {}, ## id -> {"how": "bought" or "gift", "price", "when"}
		"matches": 0, "matches_paid": 0, "best": 0, "seconds": 0, ## finished ones, what they paid together, the best one, time played
		"by_class": {}, ## body -> {"earned", "seconds"}
		"paid": [], ## see Progress._note_paid()
		"born": int(Time.get_unix_time_from_system()), "saved": 0, "version": "",
	}


# --- Reading ----------------------------------------------------------------------------------------


static func read() -> Found:
	var best := Found.new()
	var odd := Found.new()
	var parts := Found.new()
	var broken: Array[String] = []
	var main_good := false
	var from := ""
	for path: String in [main_path(), new_path(), backup_path()]:
		if not FileAccess.file_exists(path):
			continue
		var raw: Variant = parse(_text(path))
		if not raw is Dictionary:
			broken.append(path)
			var found := save_parts(_text(path))
			if not found.is_empty() and (parts.data.is_empty() or found.earned > parts.data.earned):
				parts.data = found
			continue
		var whole := is_whole(raw)
		var one := best if whole else odd
		if not whole:
			broken.append(path)
		if one.data.is_empty() or number(raw.get("rev")) > number(one.data.get("rev")):
			one.data = mend(raw)
			one.when = number(raw.get("saved"))
			from = path if whole else from
		main_good = main_good or (whole and path == main_path())
	for path in broken: # the interrupted new one is nothing to worry about
		if path == new_path() and (main_good or not best.data.is_empty()):
			DirAccess.remove_absolute(path)
		else:
			_move_aside(path)
	if not best.data.is_empty():
		best.state = State.GOOD if main_good or broken.is_empty() else State.BACKUP
		if from == new_path(): # the game stopped just before this one took its place
			if main_good:
				_rename(main_path(), backup_path())
			_rename(new_path(), main_path())
		return best
	if not odd.data.is_empty():
		odd.state = State.MENDED
		return odd
	if not parts.data.is_empty():
		parts.state = State.SAVED_PARTS
		return parts
	best.state = State.NONE if broken.is_empty() else State.LOST
	return best


static func _text(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > LONGEST:
		return ""
	return f.get_buffer(f.get_length()).get_string_from_utf8()


## The numbers in a JSON file have no kind of their own. All of ours are whole ones.
static func parse(text: String) -> Variant:
	var json := JSON.new()
	return _whole_numbers(json.data) if json.parse(text.strip_edges().trim_prefix("\ufeff")) == OK else null


static func _whole_numbers(v: Variant) -> Variant:
	if v is float:
		return int(clampf(v, -MOST, MOST)) if is_finite(v) else 0
	if v is Array:
		return (v as Array).map(_whole_numbers)
	if v is Dictionary:
		var out := {}
		for k: Variant in v:
			out[str(k)] = _whole_numbers(v[k])
		return out
	return v


## The sum over everything in there. It doesn't matter how the text looks, so somebody's editor may
## put in empty lines or change the order.
static func sum_of(data: Dictionary) -> String:
	var all := data.duplicate()
	all.erase("check")
	return JSON.stringify(all, "", true).sha256_text().left(24)


static func is_whole(data: Dictionary) -> bool:
	return str(data.get("check", "")) == sum_of(data)


## A whole number that can't be negative, whatever is in the file.
static func number(v: Variant, most := MOST) -> int:
	return clampi(int(v), 0, most) if v is int or v is float else 0


## Puts everything into the shape we need. What we don't know stays as it is: it may come from a newer
## version, and nobody should lose something because of that.
static func mend(raw: Dictionary) -> Dictionary:
	var d := raw.duplicate(true)
	d.erase("check")
	d.format = maxi(number(d.get("format")), FORMAT)
	for key: String in ["rev", "earned", "spent", "matches", "matches_paid", "best", "seconds", "born", "saved"]:
		d[key] = number(d.get(key))
	d.spent = mini(d.spent, d.earned) # nobody can owe anything
	d.balance = d.earned - d.spent
	d.characters = is_same(d.get("characters"), true)
	d.version = str(d.get("version", ""))
	var owned := {}
	if d.get("owned") is Dictionary:
		for id: String in d.owned:
			if id.length() < 3 or id.length() > 100:
				continue
			var how: Dictionary = d.owned[id] if d.owned[id] is Dictionary else {}
			how.price = number(how.get("price"))
			how.when = number(how.get("when"))
			how.how = str(how.get("how", "bought"))
			owned[Catalog.RENAMED.get(id, id)] = how
	d.owned = owned
	var by_class := {}
	if d.get("by_class") is Dictionary:
		for body: String in d.by_class:
			if d.by_class[body] is Dictionary:
				by_class[body] = {"earned": number(d.by_class[body].get("earned")), "seconds": number(d.by_class[body].get("seconds"))}
	d.by_class = by_class
	var paid := []
	if d.get("paid") is Array:
		for one: Variant in d.paid:
			if one is Array and one.size() >= 5 and one[0] is String and one[1] is Array:
				paid.append([one[0], one[1], number(one[2]), number(one[3]), number(one[4])])
	d.paid = paid.slice(-MATCHES_KEPT)
	return d


## Half a file, or one with rubbish in the middle: takes out what's still readable. The most important
## things are at the front.
static func save_parts(text: String) -> Dictionary:
	var ids := RegEx.create_from_string("\"([a-z]+/[a-z0-9_]+)\"\\s*:")
	var d := fresh()
	for m in ids.search_all(text):
		if m.get_string(1).get_slice("/", 0) + "/" in Catalog.FOLDER.values():
			d.owned[m.get_string(1)] = {"how": "saved", "price": 0, "when": 0}
	for key: String in ["rev", "earned", "spent"]:
		var m := RegEx.create_from_string("\"%s\"\\s*:\\s*(\\d{1,15})\\b" % key).search(text)
		d[key] = int(m.get_string(1)) if m != null else 0
	d.characters = RegEx.create_from_string("\"characters\"\\s*:\\s*true").search(text) != null
	return mend(d) if d.earned > 0 or d.characters or not d.owned.is_empty() else {}


# --- Writing ----------------------------------------------------------------------------------------


## Writes everything down. False if that didn't work; then the old copy is still there, untouched.
static func save(data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(folder)
	data.rev = number(data.rev) + 1
	data.saved = int(Time.get_unix_time_from_system())
	data.version = About.version()
	data.balance = data.earned - data.spent
	data.check = sum_of(data)
	if data.balance < 0 or not _write(new_path(), data):
		return false
	# Only a whole one may take the place of the backup.
	var now: Variant = parse(_text(main_path())) if FileAccess.file_exists(main_path()) else null
	if now is Dictionary and is_whole(now):
		_rename(main_path(), backup_path())
	elif FileAccess.file_exists(main_path()):
		_move_aside(main_path())
	_rename(new_path(), main_path()) # if this fails, reading finds the new one where it is
	return true


## Writes a file and reads it again, to be sure.
static func _write(path: String, data: Dictionary) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	var good := f.store_string(JSON.stringify(data, " ", false))
	f.flush()
	good = good and f.get_error() == OK
	f.close()
	var again: Variant = parse(_text(path)) if good else null
	if again is Dictionary and is_whole(again) and again.check == data.check:
		return true
	DirAccess.remove_absolute(path)
	return false


## Something else may be reading that file for a moment, like a virus scanner.
static func _rename(from: String, to: String) -> bool:
	for i in 4:
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to)) == OK:
			return true
		OS.delay_msec(15)
	return false


static func _move_aside(path: String) -> void:
	_rename(path, _unused("damaged"))


## "damaged-2026-12-27_14-05-09.json", with a number behind it if there's one already.
static func _unused(what: String) -> String:
	var at := folder.path_join("%s-%s" % [what, Time.get_datetime_string_from_system().replace("T", "_").replace(":", "-")])
	var i := 1
	while FileAccess.file_exists(at + ("" if i == 1 else "_%d" % i) + ".json"):
		i += 1
	return at + ("" if i == 1 else "_%d" % i) + ".json"


# --- Other copies: before a reset, and what players save themselves -----------------------------------


## Puts a copy next to the others. Nothing ever deletes these.
static func stash(data: Dictionary, what: String) -> bool:
	DirAccess.make_dir_recursive_absolute(folder)
	return write_copy(data, _unused(what))


static func write_copy(data: Dictionary, path: String) -> bool:
	var d := data.duplicate(true)
	d.check = sum_of(d)
	return _write(path, d)


## Copies of that kind, oldest first.
static func stashes(what: String) -> PackedStringArray:
	var out := PackedStringArray()
	if DirAccess.dir_exists_absolute(folder):
		for f in DirAccess.get_files_at(folder):
			if f.begins_with(what + "-") and f.ends_with(".json"):
				out.append(folder.path_join(f))
	out.sort()
	return out


## A copy from anywhere. Empty if it isn't one.
static func read_copy(path: String) -> Dictionary:
	var raw: Variant = parse(_text(path))
	if not raw is Dictionary or not raw.has_all(["format", "earned", "spent", "owned"]):
		return {}
	return mend(raw)


static func remove_open_match() -> void:
	if FileAccess.file_exists(open_path()):
		DirAccess.remove_absolute(open_path())


## The match that is running right now. If the game or the PC goes down in the middle of it, the next
## start finds this and pays what was earned until then.
static func open_path() -> String:
	return folder.path_join("open_match.json")


static func write_open_match(data: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	write_copy(data, open_path())


static func read_open_match() -> Dictionary:
	if not FileAccess.file_exists(open_path()):
		return {}
	var raw: Variant = parse(_text(open_path()))
	return raw if raw is Dictionary and is_whole(raw) else {}
