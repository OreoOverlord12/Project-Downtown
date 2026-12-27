class_name MatchPay
extends RefCounted
## Works out what a match pays. The numbers come from the host, who keeps the score anyway: see
## GameServer.Player. What each thing is worth is in Catalog.
##
## Nothing in here knows what was paid before. Progress does, and only ever pays the difference.

## What somebody did in one match.
class Facts:
	var kills := 0
	var assists := 0
	var damage := 0 ## to enemies only, and never more than they had left
	var played := 0.0 ## seconds in which they took part
	var finished := false ## they were there when it ended
	var won := false
	var endless := false ## a match without any limit: it's paid by time
	var cut_off := false ## it ended for them without them wanting that

	func to_list() -> Array:
		return [kills, assists, damage, roundi(played), int(finished) | (int(won) << 1) | (int(endless) << 2) | (int(cut_off) << 3)]

	## From a saved list. Anything odd counts as nothing.
	static func from_list(v: Variant) -> Facts:
		var f := Facts.new()
		if not v is Array or (v as Array).size() < 5 or not (v as Array).all(func(n: Variant) -> bool: return n is float or n is int):
			return f
		f.kills = clampi(int(v[0]), 0, 1000000)
		f.assists = clampi(int(v[1]), 0, 1000000)
		f.damage = clampi(int(v[2]), 0, 1000000000)
		f.played = clampf(float(v[3]), 0.0, 10000000.0)
		var flags := int(v[4])
		f.finished = (flags & 1) != 0
		f.won = (flags & 2) != 0
		f.endless = (flags & 4) != 0
		f.cut_off = (flags & 8) != 0
		return f

	func copy() -> Facts:
		return from_list(to_list())

## What that is worth, part by part.
class Pay:
	var finished := 0
	var damage := 0
	var kills := 0
	var assists := 0
	var win := 0
	var trimmed := 0 ## more than anybody can earn in that time: this much was taken off again

	func total() -> int:
		return finished + damage + kills + assists + win - trimmed


static func work_out(f: Facts) -> Pay:
	var p := Pay.new()
	p.kills = f.kills * Catalog.PAY_KILL
	p.assists = f.assists * Catalog.PAY_ASSIST
	p.damage = f.damage / Catalog.DAMAGE_FOR_ONE # rounded once, for the whole match
	var most := ceili(f.played / 60.0 * Catalog.MOST_PER_MINUTE)
	p.trimmed = maxi(p.kills + p.assists + p.damage - most, 0)
	if f.endless:
		p.finished = int(f.played / Catalog.ENDLESS_MATCH) * Catalog.PAY_FINISHED
	elif f.finished or f.cut_off:
		var share := clampf(f.played / Catalog.WHOLE_MATCH, 0.0, 1.0)
		p.finished = roundi(Catalog.PAY_FINISHED * share)
		if f.won and f.finished:
			p.win = roundi(Catalog.PAY_WIN * share)
	return p


## How many finished matches this counts as. The first one unlocks the characters.
static func matches_in(f: Facts) -> int:
	if f.endless:
		return int(f.played / Catalog.ENDLESS_MATCH)
	return int((f.finished and f.played >= Catalog.FIRST_MATCH) or (f.cut_off and f.played >= Catalog.WHOLE_MATCH))
