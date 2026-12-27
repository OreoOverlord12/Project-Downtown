extends RefCounted
## Made-up progress for tests: new players, rich ones, damaged files, whole careers. It only works when the
## game was started as a test (see About.testing), and then in a folder that the real game never uses. The
## extras folder isn't part of finished copies of the game at all.
##
## In a test: const ProgressLab := preload("res://extras/tests/progress_lab.gd")


static func _safe() -> bool:
	assert(About.testing() and "testing" in ProgressFile.folder, "Not in a test: leaving the real progress alone")
	return About.testing() and "testing" in ProgressFile.folder


## Empties the test folder.
static func wipe() -> void:
	if _safe() and DirAccess.dir_exists_absolute(ProgressFile.folder):
		for f in DirAccess.get_files_at(ProgressFile.folder):
			DirAccess.remove_absolute(ProgressFile.folder.path_join(f))


static func put(d: Dictionary) -> void:
	if _safe():
		d.rev = maxi(int(d.rev), int(Progress.data.rev))
		ProgressFile.save(d)
		Progress.data = d
		Progress.last = null
		Progress.changed.emit()


static func somebody_new() -> void:
	wipe()
	Progress.notices.clear()
	put(ProgressFile.fresh())


static func give(tokenz: int) -> void:
	var d: Dictionary = Progress.data.duplicate(true)
	d.earned += tokenz
	put(d)


static func unlock(id: String) -> void:
	var d: Dictionary = Progress.data.duplicate(true)
	d.owned[id] = {"how": "test", "price": 0, "when": 0}
	put(d)


static func everything() -> void:
	somebody_new()
	var d: Dictionary = Progress.data.duplicate(true)
	d.characters = true
	for i in Catalog.all():
		d.owned[i.id] = {"how": "bought", "price": i.price, "when": 0}
		d.earned += i.price
		d.spent += i.price
	d.earned += 23480
	d.merge({"matches": 91, "matches_paid": 34100, "best": 742, "seconds": 41230}, true)
	d.by_class = {"jim": {"earned": 14980, "seconds": 17800}, "bob": {"earned": 7000, "seconds": 8200}, "tucker": {"earned": 6100, "seconds": 7030}, "james": {"earned": 2900, "seconds": 4100}, "carl": {"earned": 3000, "seconds": 4100}}
	put(d)


static func facts(kills: int, assists: int, damage: int, played: float, won := false, finished := true) -> MatchPay.Facts:
	var f := MatchPay.Facts.new()
	f.kills = kills
	f.assists = assists
	f.damage = damage
	f.played = played
	f.won = won
	f.finished = finished
	return f


## So many ordinary matches, and a few things bought along the way.
static func average(matches: int) -> void:
	somebody_new()
	var luck := RandomNumberGenerator.new()
	luck.seed = 8
	var bodies := ["jim", "bob", "tucker", "james", "carl"]
	for m in matches:
		var k := luck.randi_range(4, 12)
		Progress.settle("lab-%d" % m, facts(k, luck.randi_range(1, 5), k * luck.randi_range(130, 190), luck.randf_range(330, 520), m % 2 == 0), {bodies[0 if m == 0 else luck.randi() % 5]: [300.0, 400.0]})
		for id: String in ["sight/ring", "weapon/rifle_heavy", "weapon/revolver", "sight/zoom"]:
			if not Progress.owns(id) and Progress.balance() >= Catalog.item(id).price:
				Progress.buy(id)
				break
	Progress.last = null
