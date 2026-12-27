extends Node
## What this player has earned and unlocked. It's all on this PC, and it works without internet.
##
## Everything that changes something goes through _keep(): it takes the latest copy from the disk,
## changes that, writes it down, and only counts once that worked. So buying something either happens
## completely or not at all, and a match can't pay twice: every match has a name of its own (its key),
## and only the difference to what it has paid already is ever added.

signal changed ## the balance, or what is unlocked
signal earned(report: Report) ## a match paid something
signal characters_unlocked

enum Buy { DONE, HAVE_IT, TOO_EXPENSIVE, UNKNOWN, NOT_SAVED }

const RESETS := "before_reset"
const RESTORES := "before_restore"

## What the end of a match shows.
class Report:
	var key := ""
	var facts: MatchPay.Facts
	var pay: MatchPay.Pay ## for the whole match
	var fresh := 0 ## how much of that is new
	var before := 0 ## the balance before it
	var after := 0
	var first_match := false ## this one unlocked the characters
	var shown := false ## the player has seen it already

var data := ProgressFile.fresh()
var last: Report ## of the latest match in this session, for the start page
## Something the player should know, like a repaired file. The start page shows it once.
var notices: Array[String] = []

## Helper programs of the game leave the file alone: the match server, and the copy that only gets
## asked for its version.
var _idle := false
var _unsaved := false ## writing it down didn't work the last time


func _init() -> void:
	_idle = OldSaves.only_asked or "--server" in OS.get_cmdline_user_args()


func _ready() -> void:
	if not _idle and not Graphics.leaving:
		load_file()


func load_file() -> void:
	var found := ProgressFile.read()
	match found.state:
		ProgressFile.State.NONE, ProgressFile.State.LOST:
			data = ProgressFile.fresh()
			_welcome()
		_:
			data = found.data
	if found.state != ProgressFile.State.GOOD:
		_unsaved = not ProgressFile.save(data)
	_catch_up()
	match found.state:
		ProgressFile.State.BACKUP:
			notices.append("The file with your progress was damaged. The backup from %s was restored." % _date(found.when))
		ProgressFile.State.MENDED:
			notices.append("The file with your progress had a mistake in it and was repaired.")
		ProgressFile.State.SAVED_PARTS:
			notices.append("The file with your progress was damaged. Recovered: %s and %d unlocked items." % [Tokenz.text(balance()), data.owned.size()])
		ProgressFile.State.LOST:
			notices.append("The file with your progress was damaged and couldn't be repaired. A copy of it was kept.")
	_pay_interrupted_match()
	changed.emit()


## The disk was full, or the file was locked. Maybe it works now.
func _exit_tree() -> void:
	if _unsaved and not _idle:
		_keep(func(_d: Dictionary) -> void: pass)


## Somebody new on this PC. Or not: who played before there was anything to unlock keeps all of it.
## That happens once, when the file gets made. A reset doesn't start it again.
func _welcome() -> void:
	var version := OldPlayers.last_version()
	data.moved_in = {"from": version, "when": int(Time.get_unix_time_from_system())}
	if version == "":
		return
	data.characters = true
	for id in Catalog.OLD_GIFTS:
		if Catalog.item(id) != null:
			data.owned[id] = {"how": "gift", "price": 0, "when": data.moved_in.when}
	notices.append("You played before there was anything to unlock, so every character, weapon, grenade and sight from back then is yours.")


## What came with 0.8.1 also goes to whoever got everything for free, see Catalog.ALSO_FREE. Somebody
## who started over has nothing from back then, and buys it like everybody else. Nothing newer is free.
func _catch_up() -> void:
	if not data.owned.values().any(func(how: Dictionary) -> bool: return how.how == "gift"):
		return
	var missing := Catalog.ALSO_FREE.filter(func(id: String) -> bool: return not owns(id) and Catalog.item(id) != null)
	if missing.is_empty():
		return
	var when := int(Time.get_unix_time_from_system())
	if _keep(func(d: Dictionary) -> void:
			for id: String in missing:
				d.owned[id] = {"how": "gift", "price": 0, "when": when}):
		notices.append("You played before there was anything to unlock, so what's new is yours too: %s." % ", ".join(missing.map(func(id: String) -> String: return Catalog.item(id).title)))


static func _date(when: int) -> String:
	if when <= 0:
		return "an earlier start"
	var t := Time.get_datetime_dict_from_unix_time(when + LogBook.time_zone())
	return "%s %d, %02d:%02d" % [["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"][t.month - 1], t.day, t.hour, t.minute]


# --- What there is -----------------------------------------------------------------------------------


func balance() -> int:
	return data.earned - data.spent


func owns(id: String) -> bool:
	return data.owned.has(id)


func owns_gun(gun: String) -> bool:
	return Catalog.is_stock(gun) or owns(Catalog.gun_id(gun))


func owns_grenade(model: String) -> bool:
	return model in Catalog.FREE_GRENADES or owns(Catalog.grenade_id(model))


## The sight a gun comes with is always there.
func owns_sight(gun: String, sight: int) -> bool:
	var id := Catalog.sight_id(gun, sight)
	return id == "" or owns(id)


func has_character(d: ClassDef) -> bool:
	return data.characters or not Catalog.needs_first_match(d)


## This class if it's unlocked, or else the first one that is.
func class_or_first(defs: Array[ClassDef], i: int) -> int:
	if i >= 0 and i < defs.size() and has_character(defs[i]):
		return i
	for k in defs.size():
		if has_character(defs[k]):
			return k
	return 0


## How many of the things in the shop are unlocked. Without a kind: all of them.
func count_owned(kind := -1) -> int:
	return Catalog.all().filter(func(i: Catalog.Item) -> bool: return owns(i.id) and (kind < 0 or i.kind == kind)).size()


func count_bought(kind: Catalog.Kind) -> int:
	return data.owned.keys().filter(func(id: String) -> bool: return data.owned[id].how == "bought" and id.begins_with(Catalog.FOLDER[kind])).size()


## From 0 to 1. New things in the shop count from the moment they're in there.
func completion() -> float:
	return float(count_owned()) / maxi(Catalog.all().size(), 1)


# --- Changing it ---------------------------------------------------------------------------------------


## Runs "change" on a copy of the latest state and writes that down. Another copy of the game on this PC
## may have changed the file in the meantime, so look there first. False if it couldn't be written.
func _keep(change: Callable) -> bool:
	if _idle:
		return false
	_look_again()
	var copy: Dictionary = data.duplicate(true)
	change.call(copy)
	if not ProgressFile.save(copy):
		_unsaved = true
		return false
	data = copy
	_unsaved = false
	return true


func _look_again() -> void:
	var there: Variant = ProgressFile.parse(ProgressFile._text(ProgressFile.main_path())) if FileAccess.file_exists(ProgressFile.main_path()) else null
	if there is Dictionary and ProgressFile.is_whole(there) and ProgressFile.number(there.get("rev")) > int(data.rev):
		data = ProgressFile.mend(there)


func buy(id: String) -> Buy:
	var i := Catalog.item(id)
	if i == null:
		return Buy.UNKNOWN
	_look_again()
	if owns(id):
		return Buy.HAVE_IT
	if i.price > balance():
		return Buy.TOO_EXPENSIVE
	if not _keep(func(d: Dictionary) -> void:
			d.spent += i.price
			d.owned[id] = {"how": "bought", "price": i.price, "when": int(Time.get_unix_time_from_system())}):
		return Buy.NOT_SAVED
	changed.emit()
	return Buy.DONE


## Pays for a match, as far as it hasn't been paid yet. "by_class" says how much of the combat pay and how
## many seconds belong to which character.
func settle(key: String, facts: MatchPay.Facts, by_class := {}) -> Report:
	var r := Report.new()
	r.key = key
	r.facts = facts
	r.pay = MatchPay.work_out(facts)
	_look_again()
	r.before = balance()
	var old := _paid_for(key)
	r.fresh = maxi(r.pay.total() - int(old[2]), 0)
	var count := maxi(MatchPay.matches_in(facts), int(old[3]))
	r.first_match = not data.characters and count > 0
	var seconds := maxi(roundi(facts.played) - (MatchPay.Facts.from_list(old[1]).played as int), 0)
	var change := func(d: Dictionary) -> void:
		d.earned = mini(d.earned + r.fresh, ProgressFile.MOST)
		d.seconds += seconds
		d.best = maxi(d.best, r.pay.total() if not facts.endless else 0)
		if count > 0: # what it paid before it was over belongs to it as well
			d.matches += count - int(old[3])
			d.matches_paid += r.fresh + (int(old[2]) if int(old[3]) == 0 else 0)
			d.characters = true
		_share_out(d, by_class, r.fresh, seconds)
		_note_paid(d, key, facts, maxi(r.pay.total(), int(old[2])), count)
	if not _keep(change):
		change.call(data) # it still counts for now, and goes into the file with the next chance
		if not _idle:
			notices.append("Your progress couldn't be saved. Check the free disk space.")
	r.after = balance()
	last = r
	if r.fresh > 0 or r.first_match:
		changed.emit()
	if r.first_match:
		characters_unlocked.emit()
	earned.emit(r)
	return r


## [key, facts, what it paid, how many matches it counted as, when]
func _paid_for(key: String) -> Array:
	for one: Array in data.paid:
		if one[0] == key:
			return one
	return [key, [0, 0, 0, 0, 0], 0, 0, 0]


static func _note_paid(d: Dictionary, key: String, facts: MatchPay.Facts, total: int, count: int) -> void:
	d.paid = (d.paid as Array).filter(func(one: Array) -> bool: return one[0] != key)
	d.paid.append([key, facts.to_list(), total, count, int(Time.get_unix_time_from_system())])
	d.paid = d.paid.slice(-ProgressFile.MATCHES_KEPT)


## Which character earned it. Whole numbers that add up to exactly what was paid.
static func _share_out(d: Dictionary, by_class: Dictionary, fresh: int, seconds: int) -> void:
	var all := 0.0
	for body: String in by_class:
		all += maxf(by_class[body][0], 0.0)
	var left := fresh
	var left_seconds := seconds
	var bodies := by_class.keys()
	for n in bodies.size():
		var body: String = bodies[n]
		var last_one := n == bodies.size() - 1
		var mine := left if last_one else clampi(roundi(fresh * by_class[body][0] / all) if all > 0.0 else 0, 0, left)
		var time := left_seconds if last_one else clampi(roundi(by_class[body][1]), 0, left_seconds)
		left -= mine
		left_seconds -= time
		if mine > 0 or time > 0:
			var one: Dictionary = d.by_class.get(body, {"earned": 0, "seconds": 0})
			d.by_class[body] = {"earned": int(one.earned) + mine, "seconds": int(one.seconds) + time}


# --- The match that is running ------------------------------------------------------------------------


## Every now and then during a match, in case the game or the PC goes down before it's over.
func note_open_match(key: String, facts: MatchPay.Facts, by_class: Dictionary) -> void:
	if _idle:
		return
	var shares := {}
	for body: String in by_class:
		shares[body] = [roundi(by_class[body][0]), roundi(by_class[body][1])]
	ProgressFile.write_open_match({"key": key, "facts": facts.to_list(), "by_class": shares})


func close_open_match() -> void:
	if not _idle:
		ProgressFile.remove_open_match()


func _pay_interrupted_match() -> void:
	var open := ProgressFile.read_open_match()
	if open.is_empty() or not open.get("by_class") is Dictionary:
		ProgressFile.remove_open_match()
		return
	var facts := MatchPay.Facts.from_list(open.get("facts"))
	facts.cut_off = not facts.endless
	var shares := {}
	for body: String in open.by_class:
		if open.by_class[body] is Array and open.by_class[body].size() == 2:
			shares[body] = [float(open.by_class[body][0]), float(open.by_class[body][1])]
	var r := settle(str(open.get("key")), facts, shares)
	ProgressFile.remove_open_match()
	if r.fresh > 0:
		notices.append("The last match was interrupted. You got %s for it." % Tokenz.text(r.fresh))


# --- Starting over, and copies -----------------------------------------------------------------------


## Back to somebody who just got the game. The way it was before gets kept, see undo_reset(). So do the
## picked guns and sights: they turn into the usual ones as soon as they're locked.
func reset() -> bool:
	_look_again()
	var before := data.duplicate(true)
	before.picks = [Settings.values.gear.duplicate(true), Settings.values.sights.duplicate(true), Settings.values.cosmetics.duplicate(true)]
	if _idle or not ProgressFile.stash(before, RESETS):
		return false
	var blank := ProgressFile.fresh()
	blank.moved_in = data.get("moved_in", {"from": "", "when": 0}) # nothing is free a second time
	return _replace(blank)


func can_undo_reset() -> bool:
	return not ProgressFile.stashes(RESETS).is_empty()


## What the button would bring back: the latest reset first, and then the ones before it.
func before_reset() -> Dictionary:
	var list := ProgressFile.stashes(RESETS)
	return ProgressFile.read_copy(list[-1]) if not list.is_empty() else {}


func undo_reset() -> bool:
	var list := ProgressFile.stashes(RESETS)
	if _idle or list.is_empty():
		return false
	var old := ProgressFile.read_copy(list[-1])
	var picks: Variant = old.get("picks")
	old.erase("picks")
	if old.is_empty() or not ProgressFile.stash(data, RESTORES) or not _replace(old):
		return false
	if picks is Array and picks.size() >= 2 and picks[0] is Dictionary and picks[1] is Dictionary:
		Settings.put("gear", picks[0])
		Settings.put("sights", picks[1])
		Settings.put("cosmetics", picks[2] if picks.size() > 2 and picks[2] is Dictionary else {})
	ProgressFile._rename(list[-1], ProgressFile._unused("undone_reset"))
	return true


## "6 of 21 unlocked, 1,250 TZ": what a copy has in it.
static func describe(d: Dictionary) -> String:
	var n := Catalog.all().filter(func(i: Catalog.Item) -> bool: return d.owned.has(i.id)).size()
	return "%d of %d unlocked, %s" % [n, Catalog.all().size(), Tokenz.text(d.earned - d.spent)]


func _replace(with: Dictionary) -> bool:
	var fresh := with.duplicate(true)
	fresh.rev = maxi(int(data.rev), int(fresh.rev))
	if not ProgressFile.save(fresh):
		return false
	data = fresh
	last = null
	_catch_up() # an older copy doesn't know what's new
	changed.emit()
	return true


## For a file that the player keeps somewhere.
func copy_name() -> String:
	return "%s-%s-progress-%s.json" % [About.short(), About.version(), Time.get_date_string_from_system()]


func save_copy(path: String) -> bool:
	_look_again()
	return ProgressFile.write_copy(data, path)


## Takes over a file made with save_copy(). What was there before is kept too.
func restore_copy(path: String) -> bool:
	var there := ProgressFile.read_copy(path)
	return not _idle and not there.is_empty() and ProgressFile.stash(data, RESTORES) and _replace(there)
