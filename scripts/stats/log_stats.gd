class_name LogStats
extends RefCounted
## Adds up pages of the logbook and works out how the average player does with each class.
## Every player counts the same, however much they played. All bots together count as one.

enum Who { PEOPLE, BOTS }
enum Against { EVERYONE, PEOPLE, BOTS }
enum What { GUN, HEAD, SECOND, MELEE, SPECIAL, GRENADE, OTHER }

const CLOSE := 8.0 ## meters; below this a kill was up close
const FAR := 20.0 ## and above this it was far away
const NONE := NAN ## nothing to show
const GUNS := 4 ## a class has at most this many weapons to choose from, for every slot
const SLOTS := 3 ## the main guns, the second weapons, the melee ones

## Everything one player did with one class. In pairs, the first number is against real people
## and the second against bots.
class Tally:
	var kills := PackedInt32Array([0, 0])
	var deaths := PackedInt32Array([0, 0])
	var accidents := 0 ## deaths without a killer
	var gun_kills := PackedInt32Array([0, 0])
	var heads := PackedInt32Array([0, 0])
	var special_kills := PackedInt32Array([0, 0])
	var what: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
	var meters := PackedFloat64Array([0.0, 0.0])
	var reach: Array[PackedInt32Array] = [PackedInt32Array([0, 0, 0]), PackedInt32Array([0, 0, 0])] ## close, medium, far
	var beat: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()] ## kills, by the other one's class
	var lost: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()] ## deaths, by the other one's class
	var guns: Array[Gun] = [] ## first the main guns, then the second weapons, then the melee ones
	var ticks := 0
	var spawns := 0
	var uses := 0
	var matches := 0 ## finished ones in which this was the class they played most
	var wins := 0

	func _init(classes: int) -> void:
		for i in 2:
			beat[i].resize(classes)
			lost[i].resize(classes)
			what[i].resize(What.size())
		for i in GUNS * SLOTS:
			guns.append(Gun.new())

	func add(o: Tally) -> void:
		for i in 2:
			kills[i] += o.kills[i]
			deaths[i] += o.deaths[i]
			gun_kills[i] += o.gun_kills[i]
			heads[i] += o.heads[i]
			special_kills[i] += o.special_kills[i]
			meters[i] += o.meters[i]
			for k in What.size(): what[i][k] += o.what[i][k]
			for k in 3: reach[i][k] += o.reach[i][k]
			for k in mini(beat[i].size(), o.beat[i].size()):
				beat[i][k] += o.beat[i][k]
				lost[i][k] += o.lost[i][k]
		for i in guns.size():
			guns[i].add(o.guns[i])
		accidents += o.accidents
		ticks += o.ticks
		spawns += o.spawns
		uses += o.uses
		matches += o.matches
		wins += o.wins

## One gun in the hands of one player. Kills and what belongs to them are in pairs again.
class Gun:
	var ticks := 0 ## alive while carrying it
	var spawns := 0
	var kills := PackedInt32Array([0, 0])
	var heads := PackedInt32Array([0, 0])
	var meters := PackedFloat64Array([0.0, 0.0])

	func add(o: Gun) -> void:
		ticks += o.ticks
		spawns += o.spawns
		for i in 2:
			kills[i] += o.kills[i]
			heads[i] += o.heads[i]
			meters[i] += o.meters[i]

class Player:
	var code := "" ## empty for the bots
	var by_class: Array[Tally] = []
	var matches := 0
	var latest := 0

## One line of results. Anything that can't be known yet is NAN.
class Row:
	var players := 0
	var kd_people := NONE
	var kd_bots := NONE
	var per_minute := NONE
	var life := NONE ## seconds
	var spawns := 0
	var picked := NONE
	var heads := NONE
	var wins := NONE
	var what: Array[float] = [NONE, NONE, NONE, NONE, NONE, NONE, NONE]
	var distance := NONE
	var reach: Array[float] = [NONE, NONE, NONE]
	var use_every := NONE ## seconds alive between two uses of the special
	var per_use := NONE

var classes := PackedStringArray()
var people: Dictionary[String, Player] = {}
var bots: Player
var matches := 0
var seconds := 0.0


func _init(class_names: PackedStringArray) -> void:
	classes = class_names
	bots = _new_player("")


func _new_player(code: String) -> Player:
	var p := Player.new()
	p.code = code
	for i in classes.size():
		p.by_class.append(Tally.new(classes.size()))
	return p


## Which of our classes each class of a page is, or -1. Later versions may add some or change
## their order.
func class_map(page: LogPage) -> PackedInt32Array:
	var out := PackedInt32Array()
	for c in page.classes:
		out.append(classes.find(c))
	return out


func add(page: LogPage) -> void:
	matches += 1
	seconds += page.seconds
	var ours := class_map(page)
	var who: Array[Player] = []
	for code in page.codes:
		if code == "":
			who.append(bots)
			continue
		if not people.has(code):
			people[code] = _new_player(code)
		who.append(people[code])
	var played := {} ## who * 16 + class -> ticks
	var l := page.lives
	for i in range(0, l.size(), LogPage.LIFE):
		if l[i] < 0 or l[i] >= who.size() or l[i + 1] < 0 or l[i + 1] >= ours.size() or ours[l[i + 1]] < 0:
			continue
		var t := who[l[i]].by_class[ours[l[i + 1]]]
		t.ticks += l[i + 3]
		t.spawns += l[i + 5]
		var had := [l[i + 6] & 3]
		if not (l[i + 6] & LogPage.NO_SECOND):
			had.append(GUNS + ((l[i + 6] >> 2) & 3))
		if not (l[i + 6] & LogPage.NO_MELEE):
			had.append(GUNS * 2 + ((l[i + 6] >> 4) & 3))
		for g: int in had:
			t.guns[g].ticks += l[i + 3]
			t.guns[g].spawns += l[i + 5]
		var k := l[i] * 16 + ours[l[i + 1]]
		played[k] = int(played.get(k, 0)) + l[i + 3]
	var s := page.specials
	for i in range(0, s.size(), LogPage.SPECIAL):
		if s[i] >= 0 and s[i] < who.size() and s[i + 1] >= 0 and s[i + 1] < ours.size() and ours[s[i + 1]] >= 0:
			who[s[i]].by_class[ours[s[i + 1]]].uses += s[i + 2]
	_add_deaths(page, who, ours)
	var best := {} ## who -> the class they played most
	for k: int in played:
		var i := k / 16
		if not best.has(i) or played[k] > played[i * 16 + int(best[i])]:
			best[i] = k % 16
	var here := {}
	for i: int in best:
		if not here.has(who[i]): # the same person can leave and come back
			here[who[i]] = true
			who[i].matches += 1
			who[i].latest = maxi(who[i].latest, page.when)
		if page.over and page.left_early[i] == 0:
			var t := who[i].by_class[best[i]]
			t.matches += 1
			if page.winner == page.teams[i]:
				t.wins += 1


func _add_deaths(page: LogPage, who: Array[Player], ours: PackedInt32Array) -> void:
	var d := page.deaths
	for i in range(0, d.size(), LogPage.DEATH):
		var killer := d[i + 1]
		var victim := d[i + 3]
		if victim < 0 or victim >= who.size() or d[i + 4] < 0 or d[i + 4] >= ours.size() or ours[d[i + 4]] < 0:
			continue
		var vc := ours[d[i + 4]]
		var vt := who[victim].by_class[vc]
		if killer < 0 or killer >= who.size() or d[i + 2] < 0 or d[i + 2] >= ours.size() or ours[d[i + 2]] < 0:
			vt.accidents += 1
			continue
		var kc := ours[d[i + 2]]
		var kt := who[killer].by_class[kc]
		var on := 1 if page.codes[victim] == "" else 0
		var by := 1 if page.codes[killer] == "" else 0
		vt.deaths[by] += 1
		vt.lost[by][kc] += 1
		kt.kills[on] += 1
		kt.beat[on][vc] += 1
		var what := what_did_it(d[i + 5], d[i + 6])
		kt.what[on][what] += 1
		if is_special(d[i + 5], d[i + 6]):
			kt.special_kills[on] += 1
		var gap := Vector3(d[i + 7] - d[i + 10], d[i + 8] - d[i + 11], d[i + 9] - d[i + 12]).length() * 0.1
		if in_hand(d[i + 5], d[i + 6]):
			var gun := kt.guns[((d[i + 6] >> Protocol.HOW_GUN_SHIFT) & 3) + (GUNS * 2 if d[i + 6] & Protocol.HOW_MELEE else (GUNS if d[i + 6] & Protocol.HOW_PISTOL else 0))]
			gun.kills[on] += 1
			gun.meters[on] += gap
			if d[i + 6] & Protocol.HOW_HEAD:
				gun.heads[on] += 1
		if by_gun(d[i + 5], d[i + 6]):
			kt.gun_kills[on] += 1
			if d[i + 6] & Protocol.HOW_HEAD:
				kt.heads[on] += 1
			kt.meters[on] += gap
			kt.reach[on][0 if gap < CLOSE else (1 if gap <= FAR else 2)] += 1


## The column of the table a kill belongs in. A head shot during Hellfire counts as Hellfire.
static func what_did_it(cause: int, how: int) -> int:
	if how & Protocol.HOW_LATE:
		return What.OTHER
	if is_special(cause, how):
		return What.SPECIAL
	if cause == Protocol.Kill.GRENADE or cause == Protocol.Kill.CLAYMORE:
		return What.GRENADE
	if cause == Protocol.Kill.MELEE or how & Protocol.HOW_MELEE:
		return What.MELEE
	if how & Protocol.HOW_HEAD:
		return What.HEAD
	if how & Protocol.HOW_PISTOL:
		return What.SECOND
	return What.GUN if cause in [Protocol.Kill.GUN, Protocol.Kill.HEADSHOT, Protocol.Kill.LAUNCHER] else What.OTHER


## The RC car, a dash, a decoy, Hellfire or fire.
static func is_special(cause: int, how: int) -> bool:
	return not (how & Protocol.HOW_LATE) and (cause in [Protocol.Kill.CAR, Protocol.Kill.CHARGE, Protocol.Kill.HELLFIRE, Protocol.Kill.FIRE]
		or (how & (Protocol.HOW_DECOY | Protocol.HOW_HELLFIRE)) != 0)


## Did the player pull a trigger for this one? Those kills have a place and a distance.
static func by_gun(cause: int, how: int) -> bool:
	return not (how & (Protocol.HOW_LATE | Protocol.HOW_DECOY | Protocol.HOW_MELEE)) and cause in [Protocol.Kill.GUN, Protocol.Kill.PISTOL, Protocol.Kill.HEADSHOT, Protocol.Kill.HELLFIRE, Protocol.Kill.LAUNCHER]


## The same with fists and what you hit people with: done with what they were holding.
static func in_hand(cause: int, how: int) -> bool:
	return by_gun(cause, how) or ((cause == Protocol.Kill.MELEE or how & Protocol.HOW_MELEE != 0) and not (how & (Protocol.HOW_LATE | Protocol.HOW_DECOY)))


# --- Results ------------------------------------------------------------------------------


## The players a table is about. "code" picks a single one.
func chosen(who: Who, code: String) -> Array[Player]:
	var out: Array[Player] = []
	if who == Who.BOTS:
		out.append(bots)
	elif code != "":
		if people.has(code):
			out.append(people[code])
	else:
		out.assign(people.values())
	return out


## The average of these players with one class, or with all of them if "cls" is -1.
func row(players: Array[Player], against: Against, cls: int) -> Row:
	var r := Row.new()
	var sums: Array[PackedFloat64Array] = []
	sums.resize(16)
	for p in players:
		var all := Tally.new(classes.size())
		for t in p.by_class:
			all.add(t)
		var t := all if cls < 0 else p.by_class[cls]
		if all.spawns > 0:
			sums[5].append(float(t.spawns) / all.spawns)
		if t.ticks == 0 and t.spawns == 0:
			continue
		r.players += 1
		r.spawns += t.spawns
		for i in 2:
			if t.kills[i] + t.deaths[i] > 0:
				sums[i].append(float(t.kills[i]) / maxi(t.deaths[i], 1))
		var kills := _sum(t.kills, against)
		var alive := t.ticks * GameConst.DT
		if alive > 1.0:
			sums[2].append(kills * 60.0 / alive)
		sums[3].append(alive / maxi(t.deaths[0] + t.deaths[1] + t.accidents, 1))
		var guns := _sum(t.gun_kills, against)
		if guns > 0:
			sums[4].append(float(_sum(t.heads, against)) / guns)
			sums[12].append(_sum_f(t.meters, against) / guns)
			for k in 3:
				sums[13 + k].append(float(_part(t.reach, against, k)) / guns)
		if t.matches > 0:
			sums[6].append(float(t.wins) / t.matches)
		if kills > 0:
			for k in What.size():
				r.what[k] = (0.0 if is_nan(r.what[k]) else r.what[k]) + float(_part(t.what, against, k)) / kills
			sums[7].append(1.0)
		if t.uses > 0:
			sums[8].append(alive / t.uses)
			sums[9].append(float(_sum(t.special_kills, against)) / t.uses)
	r.kd_people = _mean(sums[0])
	r.kd_bots = _mean(sums[1])
	r.per_minute = _mean(sums[2])
	r.life = _mean(sums[3])
	r.heads = _mean(sums[4])
	r.picked = _mean(sums[5])
	r.wins = _mean(sums[6])
	for k in What.size():
		r.what[k] /= maxi(sums[7].size(), 1)
	r.use_every = _mean(sums[8])
	r.per_use = _mean(sums[9])
	r.distance = _mean(sums[12])
	for k in 3:
		r.reach[k] = _mean(sums[13 + k])
	return r


## Fights of one class against another: how many these players won and lost. Here every fight
## counts the same.
func duel(players: Array[Player], against: Against, mine: int, theirs: int) -> Vector2i:
	var out := Vector2i.ZERO
	for p in players:
		var t := p.by_class[mine]
		out.x += _part(t.beat, against, theirs)
		out.y += _part(t.lost, against, theirs)
	return out


## What these players did with one weapon of a class, all of them added up. The second weapons come
## after the main ones, and then the melee ones, see GUNS.
func gun(players: Array[Player], cls: int, which: int) -> Gun:
	var out := Gun.new()
	for p in players:
		out.add(p.by_class[cls].guns[which])
	return out


func total(p: Player) -> Tally:
	var all := Tally.new(classes.size())
	for t in p.by_class:
		all.add(t)
	return all


## The class somebody plays most, or -1.
func favorite(p: Player) -> int:
	var best := -1
	for i in p.by_class.size():
		if p.by_class[i].ticks > 0 and (best < 0 or p.by_class[i].ticks > p.by_class[best].ticks):
			best = i
	return best


static func _sum(pair: PackedInt32Array, against: Against) -> int:
	return pair[0] + pair[1] if against == Against.EVERYONE else pair[0 if against == Against.PEOPLE else 1]


static func _sum_f(pair: PackedFloat64Array, against: Against) -> float:
	return pair[0] + pair[1] if against == Against.EVERYONE else pair[0 if against == Against.PEOPLE else 1]


static func _part(pair: Array[PackedInt32Array], against: Against, k: int) -> int:
	return pair[0][k] + pair[1][k] if against == Against.EVERYONE else pair[0 if against == Against.PEOPLE else 1][k]


static func _mean(list: PackedFloat64Array) -> float:
	if list.is_empty():
		return NONE
	var sum := 0.0
	for v in list:
		sum += v
	return sum / list.size()
