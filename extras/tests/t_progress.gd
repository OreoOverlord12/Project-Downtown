extends Node
# Everything about earning, buying, saving and moving in from older versions. Uses a folder for tests, never the player's own.
const Lab := preload("res://extras/tests/progress_lab.gd")
const Script_ := preload("res://scripts/progress/progress.gd")
var checks := 0; var failed := 0; var part := ""
func check(what: String, good: bool, note: Variant = "") -> void:
	checks += 1
	if not good: failed += 1; print("FAIL %s: %s  %s" % [part, what, note])
func same(what: String, got: Variant, want: Variant) -> void: check(what, got == want, "got %s, want %s" % [got, want])
## Like closing the game and starting it again.
func restart() -> Node:
	var p: Node = Script_.new(); add_child(p); return p
func file(path: String) -> String: return FileAccess.get_file_as_string(path)
func write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir()); var f := FileAccess.open(path, FileAccess.WRITE); f.store_string(text); f.close()
func aside() -> int: return ProgressFile.stashes("damaged").size()
func no_logbook() -> void:
	if DirAccess.dir_exists_absolute(LogBook.FOLDER):
		for f in DirAccess.get_files_at(LogBook.FOLDER): DirAccess.remove_absolute(LogBook.FOLDER.path_join(f))
func new_pc() -> void:
	Lab.wipe(); no_logbook(); Settings.values.merge({"news_seen": About.version(), "class_index": 0, "gear": {}, "sights": {}, "join_address": ""}, true)
## A page of the logbook, like an older version wrote it.
func old_page(version: String, over: bool, seconds: float, with_life := true, code := "") -> void:
	var me := PlayerCode.mine() if code == "" else code
	var page := {"format": MatchLog.FORMAT, "match": "old%d" % randi(), "when": 1766700000 + randi() % 9999, "game": version, "map": "m", "classes": ["Jim", "Bob", "Tucker", "James", "Carl"], "seconds": seconds, "over": over, "winner": 0, "players": [[me, 0, 0], ["", 1, 0]], "lives": ([[0, 0, 0, 6000, 1, 1, 0]] if with_life else []) + [[1, 1, 0, 6000, 1, 1, 0]], "deaths": [], "specials": []}
	write("%s/2026-01-01_00-00-%02d_%s.json" % [LogBook.FOLDER, randi() % 60, page.match], JSON.stringify(page))
func _ready() -> void:
	for f: Callable in [t_fresh, t_pay, t_first_match, t_old_players, t_buying, t_whole_catalog, t_restart, t_damage, t_power_cut, t_disk, t_same_match, t_tally, t_endless, t_crash, t_two_games, t_future, t_reset, t_copies, t_numbers, t_gear, t_catch_up, t_bat]:
		part = f.get_method().trim_prefix("t_"); new_pc(); Lab.somebody_new(); var before := failed; await f.call(); print("%-14s %s" % [part, "ok" if failed == before else "FAILED"])
	print("%d checks, %d failed" % [checks, failed]); get_tree().quit(failed)

## Every character, and exactly what there was before 0.9.0: that's what somebody gets who played before
## there was anything to unlock.
func back_then(p: Node) -> bool:
	return p.data.characters and p.data.owned.size() == Catalog.OLD_GIFTS.size() and Catalog.OLD_GIFTS.all(func(id: String) -> bool: return p.owns(id))

func t_fresh() -> void:
	new_pc(); var p := restart()
	same("nothing in the purse", p.balance(), 0); check("only Jim", not p.data.characters); same("nothing owned", p.data.owned, {}); same("no message", p.notices.size(), 0); check("the file is there", FileAccess.file_exists(ProgressFile.main_path()))
	var defs := ClassDef.load_all(); same("who can be picked", defs.map(func(d: ClassDef) -> bool: return p.has_character(d)), [true, false, false, false, false])
	for d in defs: # the usual guns of everybody
		check("%s has a first gun" % d.display_name, d.primaries.any(func(g: WeaponDef) -> bool: return p.owns_gun(g.model))); check("%s has the pistol" % d.display_name, p.owns_gun("pistol"))
	for g: String in ["rifle", "shotgun", "smg", "sniper", "launcher", "smg_old", "pistol", "fists"]: check(g + " is free", p.owns_gun(g))
	for g: String in ["rifle_heavy", "double", "autoshot", "smg_light", "smg_heavy", "sniper_light", "dmr", "revolver", "bat", "sawedoff", "knuckles", "sledge"]: check(g + " is locked", not p.owns_gun(g))
	for d in defs: same("%s: the grenades that are there" % d.display_name, d.grenades.map(func(g: GrenadeDef) -> bool: return p.owns_grenade(g.model)), [true, false, false, false, false])
	for gun in Sights.GUNS:
		check(gun + " has its usual sight", p.owns_sight(gun, 0))
		for k in range(1, Sights.list(gun).size()): check("%s sight %d is locked" % [gun, k], not p.owns_sight(gun, k))
	same("completion", p.completion(), 0.0); p.free()

func t_pay() -> void:
	var T := func(k: int, a: int, d: int, s: float, won := false, fin := true) -> int: return MatchPay.work_out(Lab.facts(k, a, d, s, won, fin)).total()
	same("the example: 7 kills, 3 assists, 1,200 damage, won", T.call(7, 3, 1200, 372.0, true), 375); same("the same, lost", T.call(7, 3, 1200, 372.0), 355); same("nothing but being there", T.call(0, 0, 0, 372.0), 150)
	same("damage is rounded once", T.call(0, 0, 1239, 372.0), 150 + 123); same("left early: only the fights", T.call(7, 3, 1200, 372.0, false, false), 70 + 15 + 120); same("came for the last 60 of 240 seconds", T.call(0, 0, 0, 60.0, true), roundi(150 / 4.0) + 5)
	same("never took part", T.call(0, 0, 0, 0.0, true), 0); same("too good to be true gets trimmed", T.call(200, 0, 30000, 60.0), 200 + roundi(150 / 4.0)); same("a great round against easy bots doesn't", T.call(28, 6, 4300, 232.0), 280 + 30 + 430 + roundi(150 * 232 / 240.0))
	var f := Lab.facts(3, 1, 500, 239.6, true); same("facts survive the file", MatchPay.Facts.from_list(JSON.parse_string(JSON.stringify(f.to_list()))).to_list(), f.to_list()); same("rubbish is nothing", MatchPay.work_out(MatchPay.Facts.from_list(["x", null, 3])).total(), 0)

func t_first_match() -> void:
	for won: bool in [true, false]:
		Lab.somebody_new(); var heard := [0]; var on := func() -> void: heard[0] += 1
		Progress.characters_unlocked.connect(on); var r := Progress.settle("first", Lab.facts(2, 1, 400, 300.0, won), {"jim": [65.0, 300.0]})
		check("everybody unlocked (won: %s)" % won, Progress.data.characters and r.first_match and heard[0] == 1); same("paid like any other", r.fresh, 150 + 20 + 5 + 40 + (20 if won else 0)); same("in the purse", Progress.balance(), r.fresh)
		r = Progress.settle("second", Lab.facts(0, 0, 0, 300.0)); check("only once", not r.first_match and heard[0] == 1); Progress.characters_unlocked.disconnect(on)
	Lab.somebody_new(); Progress.settle("left", Lab.facts(5, 0, 700, 200.0, false, false)); check("leaving doesn't unlock anybody", not Progress.data.characters); same("but pays for the fights", Progress.balance(), 120)
	Progress.settle("late", Lab.facts(0, 0, 0, 12.0)); check("neither do the last 12 seconds", not Progress.data.characters)
	var cut := Lab.facts(0, 0, 0, 100.0, false, false); cut.cut_off = true; Progress.settle("cut", cut); check("nor 100 seconds until the host vanished", not Progress.data.characters)
	cut = Lab.facts(0, 0, 0, 260.0, false, false); cut.cut_off = true; Progress.settle("cut2", cut); check("260 seconds until the host vanished do", Progress.data.characters)

func t_old_players() -> void:
	# version, over, seconds, with a life of ours -> everything free?
	for row: Array in [["0.7.5", true, 400.0, true, true], ["0.5.0", true, 300.0, true, true], ["0.7.5", false, 400.0, true, true], ["0.7.5", false, 90.0, true, false], ["0.7.5", true, 400.0, false, false], ["0.8.0", true, 400.0, true, false], ["0.8.1", true, 400.0, true, false], ["0.9.0", true, 400.0, true, false]]:
		new_pc(); old_page(row[0], row[1], row[2], row[3]); var p := restart(); same("%s" % [row], back_then(p), row[4]); same("always starts at 0", p.balance(), 0); same("a word about it", p.notices.size(), int(row[4]))
		same("nothing counts as bought", p.count_bought(Catalog.Kind.WEAPON) + p.count_bought(Catalog.Kind.SIGHT) + p.count_bought(Catalog.Kind.GRENADE), 0); p.free()
	new_pc(); old_page("0.7.5", true, 400.0); var one := restart(); one.free(); var two := restart(); same("no message the second time", two.notices.size(), 0); check("still everything from back then, and nothing newer", back_then(two))
	check("reset", two.reset()); same("reset: nothing owned", two.completion(), 0.0); check("reset: only Jim", not two.data.characters); two.free(); var three := restart(); check("a reset stays, although the old logbook is still there", not three.data.characters and three.completion() == 0.0 and three.notices.is_empty()); three.free()
	new_pc(); write(LogBook.FOLDER + "/2026-01-01_00-00-01_bad.json", "{rubbish"); var four := restart(); check("a damaged page is no proof, and no crash", not four.data.characters); four.free()
	# Older than the logbook, or never long enough in a match: the settings know
	for row: Array in [[{"news_seen": "0.7.5"}, false], [{"news_seen": "0.7.5", "class_index": 2}, true], [{"news_seen": News.BEFORE, "join_address": "K7PQ4"}, true], [{"news_seen": "0.7.4", "gear": {"main_jim": "rifle_heavy"}}, true], [{"class_index": 2, "gear": {"main_jim": "rifle"}}, false]]:
		new_pc(); Settings.values.merge(row[0], true); var p := restart(); same("traces %s" % [row[0]], p.data.characters, row[1]); p.free()
	new_pc()

func t_buying() -> void:
	Lab.give(999); same("one short", Progress.buy("weapon/dmr"), Progress.Buy.TOO_EXPENSIVE); same("still all there", Progress.balance(), 999); Lab.give(1); same("exactly enough", Progress.buy("weapon/dmr"), Progress.Buy.DONE); same("nothing left", Progress.balance(), 0); check("owned", Progress.owns_gun("dmr"))
	Lab.give(5000); same("twice", Progress.buy("weapon/dmr"), Progress.Buy.HAVE_IT); same("costs nothing", Progress.balance(), 5000); same("something that isn't for sale", Progress.buy("weapon/rifle"), Progress.Buy.UNKNOWN); same("nonsense", Progress.buy("sight/"), Progress.Buy.UNKNOWN)
	var done := 0
	for i in 50: done += int(Progress.buy("weapon/revolver") == Progress.Buy.DONE)
	same("50 presses in a row buy one", [done, Progress.balance()], [1, 4000])
	var defs := ClassDef.load_all()
	for d in defs: check("%s can use the revolver" % d.display_name, (MyGear._open(d.secondaries, Progress.owns_gun) & (1 << d.secondaries.find_custom(func(g: WeaponDef) -> bool: return g.model == "revolver"))) != 0)
	Progress.buy("sight/ring"); var fits: Array[String] = []
	for gun in Sights.GUNS:
		for k in Sights.list(gun).size():
			if Sights.entry(gun, k)[0] in ["ring", "peep"]: check("the ring is there for " + gun, Progress.owns_sight(gun, k)); fits.append(gun)
	fits.sort(); var said := Catalog.item("sight/ring").guns.duplicate(); said.sort(); same("the shop says the same", said, fits); check("the notch isn't", not Progress.owns("sight/notch"))
	same("by its bookkeeping", [Progress.count_bought(Catalog.Kind.WEAPON), Progress.count_bought(Catalog.Kind.SIGHT), Progress.data.spent, Progress.data.earned - Progress.data.spent], [2 + 0, 1, 1000 + 1000 + 200, Progress.balance()])

func t_whole_catalog() -> void:
	var sum := 0; var m := 0
	for i in Catalog.all(): sum += i.price
	same("prices of everything", sum, 137500); same("what there is", [Catalog.count(Catalog.Kind.WEAPON), Catalog.count(Catalog.Kind.SIGHT), Catalog.count(Catalog.Kind.GRENADE), Catalog.count(Catalog.Kind.CAMO), Catalog.count(Catalog.Kind.SKIN)], [12, 6, 4, 20, 76])
	same("four camos for each of five characters, four skins for each of 19 weapons", [Cosmetics.CAMOS.size() * Cosmetics.CLASSES, Cosmetics.SKINS.size() * Cosmetics.GUNS.size()], [20, 76])
	while Progress.completion() < 1.0 and m < 500:
		m += 1; Progress.settle("m%d" % m, Lab.facts(7, 3, 1200, 372.0, true))
		for i in Catalog.all(): if not Progress.owns(i.id) and Progress.balance() >= i.price: Progress.buy(i.id)
	same("matches like the example until everything is there", m, 367); same("money adds up", Progress.balance(), 367 * 375 - 137500); var had := Progress.balance(); Progress.settle("after", Lab.facts(7, 3, 1200, 372.0, true)); same("and it goes on after that", Progress.balance(), had + 375)
	for d in ClassDef.load_all(): check("at most 4 weapons and 8 grenades in a list, the network can't count further", [d.primaries, d.secondaries, d.melees].all(func(list: Array) -> bool: return list.size() <= 4) and d.grenades.size() <= 8)
	for id: String in Catalog.FOR_SALE: check(id + " exists in the game", Catalog.item(id) != null)

func t_restart() -> void:
	Progress.settle("a", Lab.facts(9, 2, 1500, 400.0, true), {"jim": [200.0, 300.0], "bob": [180.0, 100.0]}); Lab.give(1000); Progress.buy("weapon/bat"); var was: Dictionary = Progress.data.duplicate(true); was.erase("check"); var p := restart()
	same("everything as it was", p.data, was); same("nothing to say", p.notices.size(), 0); same("no pay for old matches", p.last, null); same("by character", p.data.by_class.keys(), ["jim", "bob"]); same("adds up", p.data.by_class.jim.earned + p.data.by_class.bob.earned, 420); p.free()

func t_damage() -> void:
	Lab.give(3000); Progress.buy("weapon/dmr"); Progress.buy("sight/ring"); Progress.settle("x", Lab.facts(0, 0, 0, 300.0)); var good := file(ProgressFile.main_path()); var older := file(ProgressFile.backup_path())
	var put := func(main_text: Variant, backup_text: Variant) -> Node:
		Lab.wipe()
		if main_text != null: write(ProgressFile.main_path(), main_text)
		if backup_text != null: write(ProgressFile.backup_path(), backup_text)
		return restart()
	for cut in range(0, 100, 7): # half a file, however much of it
		var p: Node = put.call(good.left(good.length() * cut / 100), older); same("cut at %d%%: the backup" % cut, [p.balance(), p.owns("weapon/dmr"), p.owns("sight/ring"), p.notices.size(), aside()], [1800, true, true, 1, 1]); check("and all is well again", ProgressFile.read().state == ProgressFile.State.GOOD); p.free()
	var p: Node = put.call(good.left(good.length() * 2 / 3), null); check("half a file and no backup: what's still in there", p.owns("weapon/dmr") and p.owns("sight/ring") and p.data.characters and p.balance() == 1950 and p.notices.size() == 1, p.data); p.free()
	p = put.call("{}{}{", "\u0000\u0000\u0000"); check("nothing left of either: starts again, keeps both, says so", p.balance() == 0 and aside() == 2 and p.notices.size() == 1); p.free()
	p = put.call(null, older); same("the main one is gone: the backup", p.balance(), 1800); p.free()
	var odd: Dictionary = ProgressFile.parse(good); odd.earned = -50; odd.owned["weapon/dmr"] = "yes"; odd.by_class = [1, 2]; odd.paid = {"a": 1}; p = put.call(JSON.stringify(odd), null); check("impossible numbers get put in order", p.balance() == 0 and p.owns("weapon/dmr") and p.data.by_class is Dictionary and p.data.paid is Array, p.data); p.settle("y", Lab.facts(0, 0, 0, 300.0)); same("and it goes on", p.balance(), 150); p.free()
	odd = ProgressFile.parse(good); odd.spent = 99999; p = put.call(JSON.stringify(odd), null); same("nobody owes anything", p.balance(), 0); p.free()
	var spaced := JSON.stringify(JSON.parse_string(good), "\t\t", true) + "\n\n\n"; p = put.call("\ufeff" + spaced, null); check("another layout, order and line ends are fine", p.balance() == 1950 and p.notices.is_empty() and aside() == 0, [p.balance(), p.notices]); p.free()
	var seed_ := RandomNumberGenerator.new(); seed_.seed = 80; var lost := 0
	for i in 150: # rubbish anywhere in the file
		var b := good.to_utf8_buffer(); for k in seed_.randi_range(1, 12): b[seed_.randi() % b.size()] = seed_.randi() % 256
		Lab.wipe(); DirAccess.make_dir_recursive_absolute(ProgressFile.folder); var f := FileAccess.open(ProgressFile.main_path(), FileAccess.WRITE); f.store_buffer(b); f.close(); write(ProgressFile.backup_path(), older); p = restart(); lost += int(p.balance() not in [1800, 1950] or not p.owns("weapon/dmr") or not p.owns("sight/ring")); p.free()
	same("150 times rubbish in the file: progress lost", lost, 0)

func t_power_cut() -> void:
	Lab.give(1000); var a := file(ProgressFile.main_path()); Progress.buy("weapon/bat"); var b := file(ProgressFile.main_path())
	for row: Array in [ # main, new, backup -> is the bat there?
			["writing the new one", a, b.left(b.length() / 2), null, false], ["before anything was moved", a, b, null, true], ["between the two moves", null, b, a, true], ["done", b, null, a, true], ["only half a new one, and the main one moved", null, b.left(90), a, false]]:
		Lab.wipe()
		for k in 3: if row[1 + k] != null: write([ProgressFile.main_path(), ProgressFile.new_path(), ProgressFile.backup_path()][k], row[1 + k])
		var p := restart(); same("stopped %s" % row[0], [p.owns("weapon/bat"), p.balance()], [row[4], 0 if row[4] else 1000]); p.free(); p = restart(); same("the next start says the same", [p.owns("weapon/bat"), p.balance()], [row[4], 0 if row[4] else 1000]); p.free()

func t_disk() -> void:
	Lab.give(1500); var good := ProgressFile.folder; write("user://testing/blocked", "a file where the folder should be"); ProgressFile.folder = "user://testing/blocked/progress"
	same("can't be written: not bought", Progress.buy("weapon/dmr"), Progress.Buy.NOT_SAVED); same("and nothing taken", [Progress.balance(), Progress.owns("weapon/dmr")], [1500, false]); Progress.settle("full", Lab.facts(0, 0, 0, 300.0)); same("a match counts for now", Progress.balance(), 1650); check("and says so", Progress.notices.size() == 1)
	ProgressFile.folder = good; same("works again", Progress.buy("sight/ring"), Progress.Buy.DONE); var p := restart(); same("and nothing is missing", [p.balance(), p.owns("sight/ring")], [1450, true]); p.free(); DirAccess.remove_absolute("user://testing/blocked")

func t_same_match() -> void:
	var f := Lab.facts(7, 3, 1200, 372.0, true); same("once", Progress.settle("g-1", f).fresh, 375); same("the same news again", Progress.settle("g-1", f).fresh, 0); var p := restart(); same("after a restart", p.settle("g-1", f).fresh, 0); same("one match", p.data.matches, 1); p.free()
	Lab.somebody_new(); same("left early", Progress.settle("g-2", Lab.facts(4, 0, 600, 200.0, false, false)).fresh, 100); same("came back and stayed: the rest", Progress.settle("g-2", f).fresh, 275); same("together", Progress.balance(), 375); same("counts as one", [Progress.data.matches, Progress.data.matches_paid, Progress.data.best, Progress.data.seconds], [1, 375, 375, 372])
	Progress.settle("g-2", Lab.facts(0, 0, 0, 1.0, false, false)); same("less than before takes nothing away", Progress.balance(), 375)
	for i in 130: Progress.settle("many-%d" % i, Lab.facts(0, 0, 0, 300.0))
	same("131 matches", [Progress.data.matches, Progress.data.paid.size()], [131, ProgressFile.MATCHES_KEPT])

func t_tally() -> void:
	var t := MatchTally.new("t-1", false); t.saw(0, 0, 0, 0, 0, "jim"); t.saw(2, 1, 300, 100, 0, "jim"); t.saw(5, 1, 700, 250, 0, "bob"); same("goes on after another character", t.total().to_list(), [5, 1, 700, 250, 0]); var r := t.settle(MatchTally.End.OVER, 0); same("won", r.pay.total(), 150 + 20 + 50 + 5 + 70)
	same("by character", [Progress.data.by_class.jim.seconds, Progress.data.by_class.bob.seconds, Progress.data.by_class.jim.earned + Progress.data.by_class.bob.earned], [100, 150, r.fresh])
	t = MatchTally.new("t-2", false); t.saw(3, 0, 450, 200, 1, "jim"); t.saw(0, 0, 0, 0, 1, "jim"); t.saw(1, 0, 100, 60, 1, "jim"); same("back as somebody new: both visits", t.total().to_list(), [4, 0, 550, 260, 0]); same("lost", t.settle(MatchTally.End.OVER, 0).pay.win, 0)
	t = MatchTally.new("t-3", false); t.saw(0, 0, 0, 280, 1, "jim"); t.saw(0, 0, 0, 300, 0, "jim"); same("changing over to the winners at the end", t.settle(MatchTally.End.OVER, 0).pay.win, 0)
	t = MatchTally.new("t-4", false); t.saw(0, 0, 0, 300, 0, "jim"); same("a tie", [t.settle(MatchTally.End.OVER, -1).pay.win, t.report.pay.finished], [0, 150])
	t = MatchTally.new("t-5", false); same("looked in and left", t.settle(MatchTally.End.LEFT).fresh, 0); t = MatchTally.new("t-6", false); t.saw(1, 0, 100, 120, 0, "jim"); same("the host vanished after 2 minutes", t.settle(MatchTally.End.CUT_OFF).fresh, 75 + 20)

func t_endless() -> void:
	var t := MatchTally.new("e-1", true); t.saw(3, 0, 500, 400, 0, "jim"); check("not yet", not t.block_is_full()); t.saw(4, 0, 700, 481, 0, "jim"); check("8 minutes", t.block_is_full()); same("pays like a match", Progress.settle(t.key, t.total(), t.shares()).fresh, 150 + 40 + 70); check("not again right away", not t.block_is_full()); same("counts as one", Progress.data.matches, 1)
	t.saw(9, 0, 1500, 1000, 0, "jim"); check("the next one", t.block_is_full()); same("only what's new", Progress.settle(t.key, t.total(), t.shares()).fresh, 150 + 50 + 80); same("leaving adds the rest", t.settle(MatchTally.End.LEFT).fresh, 0); same("two", Progress.data.matches, 2); check("characters", Progress.data.characters)

func t_crash() -> void:
	Progress.note_open_match("c-1", Lab.facts(4, 1, 600, 300.0, false, false), {"jim": [105.0, 300.0]}); var p := restart(); same("pays for the match the game went down in", p.balance(), 150 + 105); check("says so", p.notices.size() == 1); p.free(); p = restart(); same("once", [p.balance(), p.notices.size()], [255, 0]); same("back in, until the end: the rest", p.settle("c-1", Lab.facts(7, 1, 900, 420.0, true)).fresh, 170 + 70 + 5 + 90 - 255); p.free()
	Lab.somebody_new(); write(ProgressFile.open_path(), "{\"key\": \"c-2\", \"facts\": [999, 0, 0, 900, 1]}"); p = restart(); same("a note that isn't whole pays nothing", p.balance(), 0); check("and is gone", not FileAccess.file_exists(ProgressFile.open_path())); p.free()

func t_two_games() -> void:
	Lab.give(2000); var other := restart(); Progress.buy("weapon/dmr"); other.settle("o-1", Lab.facts(0, 0, 0, 300.0)); same("the other game knows about the purchase", [other.balance(), other.owns("weapon/dmr")], [1150, true]); same("and this one about the match", [Progress.buy("sight/ring"), Progress.balance(), Progress.data.matches], [Progress.Buy.DONE, 950, 1]); same("nobody buys it twice", other.buy("sight/ring"), Progress.Buy.HAVE_IT); other.free()

func t_future() -> void:
	Lab.give(200000); for i in Catalog.all(): Progress.buy(i.id)
	var there := Catalog.all().size(); same("all of it", Progress.completion(), 1.0); var defs := ClassDef.load_all(); var had := {}
	for i in Catalog.all(): had[i.id] = i.price
	for d in defs: d.primaries.reverse(); d.secondaries.reverse(); d.melees.reverse(); d.grenades.reverse() # another order
	Catalog._make(defs); var now := {}
	for i in Catalog.all(): now[i.id] = i.price
	same("another order changes nothing", now, had); same("still all of it", Progress.completion(), 1.0); defs = ClassDef.load_all(); var laser: WeaponDef = defs[0].primaries[0].duplicate(); laser.model = "laser"; laser.display_name = "Laser"; defs[0].primaries.insert(0, laser); Catalog._make(defs)
	var i := Catalog.item("weapon/laser"); check("a new gun is for sale right away", i != null and i.price == 1000 and i.title == "Laser" and i.kind == Catalog.Kind.WEAPON); check("not a present", not Progress.owns_gun("laser")); same("counts in the percent", [Progress.count_owned(), snappedf(Progress.completion(), 0.0001)], [there, snappedf(there / (there + 1.0), 0.0001)]); same("can be bought", Progress.buy("weapon/laser"), Progress.Buy.DONE); same("complete again", Progress.completion(), 1.0)
	Catalog._make(ClassDef.load_all()); var p := restart(); check("an older version keeps what it doesn't know", p.owns("weapon/laser") and p.completion() == 1.0); p.free()
	var d: Dictionary = Progress.data.duplicate(true); d.format = 7; d["pets"] = {"dog": [1, 2]}; d.owned["skin/gold"] = {"how": "bought", "price": 5, "when": 1, "tint": 3}; ProgressFile.save(d); p = restart(); p.settle("f", Lab.facts(0, 0, 0, 300.0)); same("things from a newer version stay", [p.data.format, p.data.pets, p.data.owned["skin/gold"].tint], [7, {"dog": [1, 2]}, 3]); p.free()

func t_reset() -> void:
	Lab.average(9); Settings.values.gear = {"main_jim": "rifle_heavy"}; Settings.values.sights = {"rifle": {"sight": "ring", "shape": 2}}; var was: Dictionary = Progress.data.duplicate(true); check("nothing to undo", not Progress.can_undo_reset()); check("reset", Progress.reset()); same("like somebody new", [Progress.balance(), Progress.data.characters, Progress.data.owned, Progress.data.matches, Progress.data.by_class], [0, false, {}, 0, {}])
	var p := restart(); same("after a restart too", [p.balance(), p.data.characters], [0, false]); p.free(); MyGear.settle(ClassDef.load_all()); MySights.settle(); same("the gun turned into the usual one", Settings.values.gear.main_jim, "rifle"); Progress.settle("m", Lab.facts(0, 0, 0, 300.0)); check("undo", Progress.undo_reset())
	same("all of it back", [Progress.data.earned, Progress.data.spent, Progress.data.owned, Progress.data.by_class, Progress.data.characters], [was.earned, was.spent, was.owned, was.by_class, true]); same("and the picked guns", [Settings.values.gear, Settings.values.sights], [{"main_jim": "rifle_heavy"}, {"rifle": {"sight": "ring", "shape": 2}}]); check("nothing more to undo", not Progress.can_undo_reset()); check("nothing left over in the file", not Progress.data.has("picks"))
	Progress.reset(); Lab.give(5); Progress.reset(); same("two resets: the latest first", Progress.before_reset().earned, 5); Progress.undo_reset(); same("then the one before", Progress.before_reset().earned, was.earned); Progress.undo_reset(); same("back at the start", Progress.data.earned, was.earned)

func t_copies() -> void:
	Lab.average(9); var was: Dictionary = Progress.data.duplicate(true); var at := "user://testing/my copy.json"; check("saved", Progress.save_copy(at)); Lab.somebody_new(); Progress.settle("n", Lab.facts(0, 0, 0, 300.0)); check("loaded", Progress.restore_copy(at)); same("the same again", [Progress.balance(), Progress.data.owned, Progress.data.paid], [was.earned - was.spent, was.owned, was.paid]); same("what was there is kept", ProgressFile.stashes("before_restore").size(), 1)
	write(at, "{\"hello\": 1}"); check("something else isn't taken", not Progress.restore_copy(at)); check("nor a file that isn't there", not Progress.restore_copy("user://testing/none.json")); same("nothing changed", Progress.balance(), was.earned - was.spent); check("the name says what it is", About.version() in Progress.copy_name() and "progress" in Progress.copy_name(), Progress.copy_name()); DirAccess.remove_absolute(at)

func t_numbers() -> void:
	same("money", [Tokenz.text(2450), Tokenz.gain(375), Tokenz.text(0), Tokenz.text(1000), Tokenz.text(999), Tokenz.text(1234567)], ["2,450 TZ", "+375 TZ", "0 TZ", "1,000 TZ", "999 TZ", "1,234,567 TZ"]); var big := 8_999_999_999_999_777; var d := ProgressFile.fresh(); d.earned = big; Lab.put(d); var p := restart(); same("huge numbers stay exact", p.balance(), big); p.settle("b", Lab.facts(9, 9, 9999, 400.0, true)); same("and stop at the end of the scale", p.balance(), ProgressFile.MOST); p.settle("b2", Lab.facts(9, 9, 9999, 400.0, true)); same("without turning over", p.balance(), ProgressFile.MOST); p.free()

func t_gear() -> void:
	var defs := ClassDef.load_all(); Settings.values.gear = {"main_jim": "rifle_heavy", "main_james": "dmr", "second": "bat", "grenade": "smoke"}; Settings.values.sights = {"rifle": {"sight": "ring", "color": 3, "shape": 1}, "sniper": {"mark_color": 2}}; var g := MyGear.all(defs)
	same("locked guns become the usual ones", [defs[0].primaries[g.mains[0]].model, defs[3].primaries[g.mains[3]].model, defs[0].secondaries[g.seconds[0]].model, defs[4].secondaries[g.seconds[4]].model], ["rifle", "sniper", "pistol", "smg_old"]); same("a locked sight too", MySights.of("rifle"), 0); same("but color and shape stay", [MySights.color_pick("rifle"), MySights.shape("rifle"), MySights.color_pick("sniper", Sights.Kind.SCOPE)], [3, 1, 2]); same("only Jim may deploy", g.classes_open, 1)

## 0.8.1 brought six new things. Who had everything as a present gets those too, and nobody else.
func t_catch_up() -> void:
	const NEW: Array[String] = ["weapon/sawedoff", "weapon/knuckles", "weapon/sledge", "grenade/claymore", "grenade/nade_conc", "grenade/nade_ping"]; const OLD: Array[String] = ["weapon/rifle_heavy", "weapon/double", "weapon/autoshot", "weapon/smg_light", "weapon/smg_heavy", "weapon/sniper_light", "weapon/dmr", "weapon/revolver", "weapon/bat", "sight/ring", "sight/notch", "sight/glow", "sight/zoom", "sight/sniper_dot", "sight/tall"]
	var ids := Catalog.all().map(func(i: Catalog.Item) -> String: return i.id); var both: Array = OLD + NEW; both.sort(); check("all from back then is still in the shop", both.all(func(id: String) -> bool: return id in ids)); var gifts: Array = Array(Catalog.OLD_GIFTS); gifts.sort(); same("that's what counts as back then", gifts, both)
	var newer := ids.filter(func(id: String) -> bool: return id not in both); check("there is newer stuff: the impact grenade, camos and skins", "grenade/nade_impact" in newer and "camo/jim/galaxy" in newer and "skin/bat/gold" in newer)
	var had := ProgressFile.fresh(); had.characters = true; had.moved_in = {"from": "0.7.5", "when": 5}; had.earned = 700; for id in OLD: had.owned[id] = {"how": "gift", "price": 0, "when": 5}
	Lab.put(had.duplicate(true)); var p := restart(); check("a present for who had everything", NEW.all(func(id: String) -> bool: return p.owns(id) and p.data.owned[id].how == "gift")); same("all from back then, for nothing", [p.data.owned.size(), p.balance(), p.notices.size()], [21, 700, 1]); check("nothing newer is free", newer.all(func(id: String) -> bool: return not p.owns(id))); check("it says what", NEW.all(func(id: String) -> bool: return Catalog.item(id).title in p.notices[0]), p.notices); same("nothing of it counts as bought", p.count_bought(Catalog.Kind.WEAPON) + p.count_bought(Catalog.Kind.GRENADE), 0); p.free()
	p = restart(); same("said once", p.notices.size(), 0); check("still everything from back then", back_then(p)); check("reset", p.reset()); same("nothing after a reset", [p.completion(), p.data.owned.size()], [0.0, 0]); p.free(); p = restart(); same("nor at the next start", [p.completion(), p.notices.size(), p.data.characters], [0.0, 0, false]); check("undo", p.undo_reset()); check("everything from back then again", back_then(p)); p.free()
	# Somebody who started over in 0.8.0, and only then got the update: that's how the owner did it.
	Lab.somebody_new(); Lab.put(had.duplicate(true)); var d: Dictionary = Progress.data.duplicate(true); d.owned = {}; d.characters = true; d.earned = 1300; d.spent = 1000; d.matches = 4; d.owned["weapon/smg_light"] = {"how": "bought", "price": 1000, "when": 9}; Lab.put(d); p = restart(); same("started over: nothing for free", [p.data.owned.keys(), p.balance(), p.notices.size()], [["weapon/smg_light"], 300, 0]); p.free()
	var file_ := "user://testing/old copy.json"; Lab.put(had.duplicate(true)); Progress.data.owned.erase("weapon/sledge"); ProgressFile.save(Progress.data); check("a copy from 0.8.0", Progress.save_copy(file_)); Lab.somebody_new(); check("loaded", Progress.restore_copy(file_)); check("the copy gets what 0.8.1 brought", Progress.owns("weapon/sledge") and Progress.data.owned.size() == 21); DirAccess.remove_absolute(file_)
	Lab.somebody_new(); Lab.average(9); var before: Array = Progress.data.owned.keys(); p = restart(); same("who bought things buys these too", [p.data.owned.keys(), p.notices.size()], [before, 0]); p.free()

## The bat was a second weapon until 0.8.0. Whoever took it along still does, as a melee weapon.
func t_bat() -> void:
	var defs := ClassDef.load_all(); var what := func(g: Gear, i: int) -> Array: return [defs[i].secondaries[g.seconds[i]].model, defs[i].melees[g.melees[i]].model]
	Lab.give(3000); Settings.values.gear = {"second_jim": "bat", "second": "revolver", "grenade_bob": "nade_conc"}; same("not theirs: fists", what.call(MyGear.all(defs), 0), ["pistol", "fists"]); Progress.buy("weapon/bat"); var g := MyGear.all(defs); same("Jim: the pistol, and the bat", what.call(g, 0), ["pistol", "bat"]); same("Bob never took it", what.call(g, 1), ["pistol", "fists"]); same("a locked grenade is the usual one", defs[1].grenades[g.nades[1]].model, "grenade")
	MyGear.settle(defs); same("written down once", [Settings.values.gear.second_jim, Settings.values.gear.melee_jim, Settings.values.gear.grenade_bob], ["pistol", "bat", "grenade"]); same("and nothing changes by that", what.call(MyGear.all(defs), 0), ["pistol", "bat"])
	Settings.values.gear = {"second": "bat"}; g = MyGear.all(defs); same("the pick for everybody from before 0.7.2", [what.call(g, 0), what.call(g, 3), what.call(g, 4)], [["pistol", "bat"], ["pistol", "bat"], ["smg_old", "fists"]]); MyGear.pick_second(defs[0], 0); g = MyGear.all(defs); same("picking a second weapon keeps the bat", what.call(g, 0), ["pistol", "bat"]); MyGear.pick_melee(defs[0], 0); same("until something else gets picked", what.call(MyGear.all(defs), 0), ["pistol", "fists"])
	Progress.buy("grenade/nade_ping"); check("bought once for everybody", defs.all(func(d: ClassDef) -> bool: return Progress.owns_grenade(d.grenades[3].model))); MyGear.pick_nade(defs[2], 3); same("and Tucker takes it", MyGear.all(defs).nades[2], 3); same("the host knows what is unlocked", [MyGear.all(defs).melees_open[0], MyGear.all(defs).nades_open[0]], [0b0101, 0b1001])
