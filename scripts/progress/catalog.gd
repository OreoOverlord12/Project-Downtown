class_name Catalog
extends RefCounted
## What can be unlocked, what it costs, and what a match pays. ALL numbers of the progression are in
## this file. The sums are in MatchPay, and what somebody owns is in Progress.
##
## Another price:      change it in FOR_SALE.
## What a match pays:  the numbers right below.
## A new weapon:       put it into "primaries", "secondaries" or "melees" of a class (classes/*.tres), four
##                     at most in each. It's for sale at the usual price right away. A line in FOR_SALE
##                     gives it another price, one in ABOUT_GUNS a text, and one in STOCK makes it free.
## A new grenade:      the same with "grenades" of a class. It has its text in its own file, and one in
##                     FREE_GRENADES is free.
## A new sight:        put it into Sights.FOR. It's for sale right away too. If it's the same sight as
##                     one for other guns, give both the same name in SAME_SIGHT.
## A new class:        everybody gets it after the first match. Its guns are described in STOCK.
## Who had everything: whoever played before 0.8.0 got all there was back then for free, see OLD_GIFTS. Since
##                     0.9.0 everything new is bought by everybody: never add to OLD_GIFTS or ALSO_FREE.
## A new camo or skin: see Cosmetics.
## Something else to sell (rewards...): give it a new kind in Kind, and add it in _make().
##                     Buying, owning and saving work with any id.
##
## Saved purchases are lists of ids, like "weapon/dmr". So never change an id, whatever happens to the
## order of the guns or to the names on screen. If it has to be, write it down in RENAMED.

# --- What a match pays, in Tokenz ----------------------------------------------------------------

const PAY_FINISHED := 150 ## for being there until the end
const PAY_WIN := 20
const PAY_KILL := 10
const PAY_ASSIST := 5
const DAMAGE_FOR_ONE := 10 ## this much damage to enemies pays 1, counted over the whole match

## Somebody who took part for this many seconds gets the whole PAY_FINISHED and PAY_WIN, with less time
## a share of it. Shorter than most matches, so whoever is there from start to end always gets all of it.
const WHOLE_MATCH := 240.0
## In a match without any limit, this many seconds count like one finished match.
const ENDLESS_MATCH := 480.0
## From kills, assists and damage nobody gets more than this per minute. That's 8 kills with all of their
## damage, every minute of the match. The best bots get about half of it. It's there for matches that are
## set up to get rich.
const MOST_PER_MINUTE := 200.0

## Taking part for this many seconds in a match that finishes unlocks the characters.
const FIRST_MATCH := 60.0
## Somebody who doesn't touch the controls for this many seconds isn't taking part.
const ASLEEP := 30.0

# --- What everybody has from the start ------------------------------------------------------------

const FIRST_CHARACTER := "jim" ## the others come with the first finished match
## The guns every class can always use, by the name of its body. The specials are free too.
const STOCK := {
	"jim": ["rifle"],
	"bob": ["shotgun"],
	"tucker": ["smg"],
	"james": ["sniper"],
	"carl": ["launcher", "smg_old"],
}
const STOCK_FOR_ALL: Array[String] = ["pistol", "fists"]
const FREE_GRENADES: Array[String] = ["grenade"]
## New with 0.8.1. Whoever played before there was anything to unlock, and never started over, got these too.
const ALSO_FREE: Array[String] = ["weapon/sawedoff", "weapon/knuckles", "weapon/sledge", "grenade/claymore", "grenade/nade_conc", "grenade/nade_ping"]
## What somebody who played before there was anything to unlock gets for free, if their progress only gets made
## now: exactly what the shop had in 0.8.2, and nothing from after that.
const OLD_GIFTS: Array[String] = ["grenade/claymore", "grenade/nade_conc", "grenade/nade_ping", "sight/glow", "sight/notch", "sight/ring",
	"sight/sniper_dot", "sight/tall", "sight/zoom", "weapon/autoshot", "weapon/bat", "weapon/dmr", "weapon/double", "weapon/knuckles",
	"weapon/revolver", "weapon/rifle_heavy", "weapon/sawedoff", "weapon/sledge", "weapon/smg_heavy", "weapon/smg_light", "weapon/sniper_light"]

# --- What is for sale --------------------------------------------------------------------------------

enum Kind { WEAPON, SIGHT, GRENADE, CAMO, SKIN }

const USUAL_PRICE := {Kind.WEAPON: 1000, Kind.SIGHT: 200, Kind.GRENADE: 1000, Kind.CAMO: 1000, Kind.SKIN: 1000}
const FOLDER := {Kind.WEAPON: "weapon/", Kind.SIGHT: "sight/", Kind.GRENADE: "grenade/", Kind.CAMO: "camo/", Kind.SKIN: "skin/"} ## what the ids start with

const FOR_SALE := {
	"weapon/rifle_heavy": 1000,
	"weapon/double": 1000,
	"weapon/autoshot": 1000,
	"weapon/smg_light": 1000,
	"weapon/smg_heavy": 1000,
	"weapon/sniper_light": 1000,
	"weapon/dmr": 1000,
	"weapon/revolver": 1000,
	"weapon/sawedoff": 1000,
	"weapon/knuckles": 1000,
	"weapon/bat": 1000,
	"weapon/sledge": 1000,
	"grenade/claymore": 1000,
	"grenade/nade_conc": 1000,
	"grenade/nade_ping": 1000,
	"grenade/nade_impact": 1000,
	"sight/ring": 200,
	"sight/notch": 200,
	"sight/glow": 200,
	"sight/tall": 200,
	"sight/sniper_dot": 300,
	"sight/zoom": 400,
}

## old id -> new id
const RENAMED := {}

const ABOUT_GUNS := {
	"rifle": "Good at every distance.",
	"rifle_heavy": "Hits harder than the Em-Four, but shoots slower.",
	"shotgun": "One good shot up close is enough. Loads one shell at a time.",
	"double": "Two very strong shots, then it has to be loaded.",
	"autoshot": "Hold to keep shooting. Weaker shots, 8 in it.",
	"smg": "Very fast. Best up close.",
	"smg_light": "The fastest one, with 40 rounds. Each of them does less.",
	"smg_heavy": "The strongest and steadiest SMG, with 25 rounds.",
	"sniper": "A headshot kills anybody. 3 rounds.",
	"sniper_light": "7 rounds and quick shots, but weaker hits.",
	"dmr": "In between the two sniper rifles.",
	"launcher": "One round that drops on the way. Hurts everybody within 5 meters.",
	"smg_old": "A weak SMG for enemies who come too close to Carl.",
	"pistol": "Quick to draw, 12 rounds.",
	"revolver": "6 strong and precise shots. Slow to load.",
	"sawedoff": "Two shots that go everywhere. Deadly up close, weak far away.",
	"fists": "Always with you. Fast, but weak.",
	"knuckles": "Hit a lot harder than bare fists, and nearly as fast.",
	"bat": "Reaches farther than fists and hits everybody right in front.",
	"sledge": "Takes a moment to land. Breaks doors, fences and furniture fast.",
}
const ABOUT_SIGHTS := {
	"ring": "A round ring to look through.",
	"notch": "A plain notch and post.",
	"glow": "Three glowing dots.",
	"tall": "Sits higher, so more of the target shows.",
	"sniper_dot": "A red dot without zoom in place of the scope.",
	"zoom": "A red dot that makes everything 1.5 times bigger.",
}
const SIGHT_NAMES := {"sniper_dot": "Sniper red dot", "zoom": "Red dot 1.5x"}
## Some sights have another name inside the game for some guns, but they're the same thing.
## "family of guns/name in Sights.FOR", or only the name, -> what it's sold as.
const SAME_SIGHT := {"peep": "ring", "sniper/dot": "sniper_dot"}
## How the guns are called together, by Sights.family().
const FAMILIES := {"rifle": "assault rifles", "smg": "SMGs", "shotgun": "shotguns", "double": "shotguns", "sniper": "sniper rifles", "pistol": "the pistol", "revolver": "the revolver"}

## One thing in the shop.
class Item:
	var id := ""
	var kind := Kind.WEAPON
	var title := ""
	var what := "" ## "Heavy AR": see WeaponDef.type_name
	var text := ""
	var price := 0
	var guns: Array[String] = [] ## a weapon or grenade: itself. A sight: every gun that can have it
	var classes: Array[int] = [] ## who can use it

	## "Ring" alone doesn't say what it is.
	func full_title() -> String:
		if kind == Kind.CAMO:
			return title + " camo"
		if kind == Kind.SKIN:
			return title + " skin"
		if kind == Kind.GRENADE and what == "":
			return title + " grenade"
		return title + " sight" if kind == Kind.SIGHT and " " not in title else title

static var _all: Array[Item] = []
static var _by_id: Dictionary[String, Item] = {}
static var _free := {} ## guns that nobody has to buy


static func all() -> Array[Item]:
	if _all.is_empty():
		_make(ClassDef.load_all())
	return _all


static func item(id: String) -> Item:
	all()
	return _by_id.get(id)


## Goes through the classes and the sights, so the shop always has exactly what the game has.
static func _make(defs: Array[ClassDef]) -> void:
	_all.clear()
	_by_id.clear()
	_free.clear()
	for gun in STOCK_FOR_ALL:
		_free[gun] = true
	for d in defs: # a class that nobody described yet keeps the first of each
		for gun: String in STOCK.get(d.body, [d.primaries[0].model, d.secondaries[0].model]):
			_free[gun] = true
	for slot in 3: # what only one class has comes first
		for c in defs.size():
			for g: WeaponDef in [defs[c].primaries, defs[c].secondaries, defs[c].melees][slot]:
				var i := _add(gun_id(g.model), g.display_name, ABOUT_GUNS.get(g.model, ""), Kind.WEAPON)
				if i != null:
					i.what = g.type_name
					_note(i, g.model, c)
	for c in defs.size():
		for g in defs[c].grenades:
			var i := _add(grenade_id(g.model), g.display_name, g.text, Kind.GRENADE)
			if i != null:
				i.what = "Mine" if g.kind == GrenadeDef.Kind.CLAYMORE else ""
				_note(i, g.model, c)
	for gun in Sights.GUNS:
		for k in range(1, Sights.list(gun).size()):
			var id := sight_id(gun, k)
			var name := id.trim_prefix(FOLDER[Kind.SIGHT])
			var i := _add(id, SIGHT_NAMES.get(name, Sights.title(gun, k)), ABOUT_SIGHTS.get(name, ""), Kind.SIGHT)
			for c in defs.size():
				if i != null and (defs[c].primaries + defs[c].secondaries).any(func(g: WeaponDef) -> bool: return g.model == gun):
					_note(i, gun, c)
	# Camos for each character, skins for each weapon that somebody can have.
	for c in mini(defs.size(), Cosmetics.CLASSES):
		for k in range(1, Cosmetics.CAMOS.size() + 1):
			var i := _add(Cosmetics.camo_id(defs[c].body, k), Cosmetics.CAMO_NAMES[k - 1], Cosmetics.CAMO_ABOUT[k - 1], Kind.CAMO)
			i.price = int(FOR_SALE.get(i.id, Cosmetics.PRICES[k - 1]))
			_note(i, defs[c].body, c)
	for gun in Cosmetics.GUNS:
		for c in defs.size():
			if not (defs[c].primaries + defs[c].secondaries + defs[c].melees).any(func(g: WeaponDef) -> bool: return g.model == gun):
				continue
			for k in range(1, Cosmetics.SKINS.size() + 1):
				var i := _add(Cosmetics.skin_id(gun, k), Cosmetics.SKIN_NAMES[k - 1], Cosmetics.SKIN_ABOUT[k - 1], Kind.SKIN)
				i.price = int(FOR_SALE.get(i.id, Cosmetics.PRICES[k - 1]))
				_note(i, gun, c)


## Null for something that is free.
static func _add(id: String, title: String, text: String, kind: Kind) -> Item:
	if id == "" or (kind == Kind.WEAPON and _free.has(id.trim_prefix(FOLDER[kind]))) or (kind == Kind.GRENADE and id.trim_prefix(FOLDER[kind]) in FREE_GRENADES):
		return null
	if not _by_id.has(id):
		var i := Item.new()
		i.id = id
		i.kind = kind
		i.title = title
		i.text = text
		i.price = maxi(int(FOR_SALE.get(id, USUAL_PRICE[kind])), 0)
		_by_id[id] = i
		_all.append(i)
	return _by_id[id]


static func _note(i: Item, gun: String, c: int) -> void:
	if gun not in i.guns:
		i.guns.append(gun)
	if c not in i.classes:
		i.classes.append(c)


# --- Ids ----------------------------------------------------------------------------------------------


static func gun_id(gun: String) -> String:
	return FOLDER[Kind.WEAPON] + gun


static func grenade_id(model: String) -> String:
	return FOLDER[Kind.GRENADE] + model


## What a sight on a gun is sold as. Empty for the one it comes with.
static func sight_id(gun: String, sight: int) -> String:
	if sight <= 0 or sight >= Sights.list(gun).size():
		return ""
	var name := String(Sights.entry(gun, sight)[0])
	return FOLDER[Kind.SIGHT] + String(SAME_SIGHT.get(Sights.family(gun) + "/" + name, SAME_SIGHT.get(name, name)))


## Is this gun free for some class? Then it's free for all of them.
static func is_stock(gun: String) -> bool:
	all()
	return _free.has(gun)


static func needs_first_match(d: ClassDef) -> bool:
	return d.body != FIRST_CHARACTER


## "assault rifles, SMGs and shotguns": where a sight fits.
static func fits(i: Item) -> String:
	var names: Array[String] = []
	for gun in i.guns:
		var name: String = FAMILIES.get(Sights.family(gun), "")
		if name != "" and name not in names:
			names.append(name)
	return names[0] if names.size() == 1 else "%s and %s" % [", ".join(names.slice(0, -1)), names[-1]] if not names.is_empty() else ""


static func count(kind: Kind) -> int:
	return all().filter(func(i: Item) -> bool: return i.kind == kind).size()
