class_name Breakable
extends RefCounted
## Everything there is to know about what can break: how much each thing takes, how well it stops
## bullets, and how it goes down. To make something new breakable, give it a line in KINDS, and its
## name to extras/map/breakables.py.

enum Stuff { WOOD, METAL, SOFT, PAPER, PLANT, TIMBER }

## How hard each cause is on each material. The damage of the gun, blast or bat gets multiplied by this.
enum Cause { BULLET, BLAST, BAT, CHARGE, FIRE }
const HARM := {
	Stuff.WOOD: [1.0, 1.0, 1.3, 1.0, 1.0],
	Stuff.METAL: [0.30, 1.0, 0.7, 1.0, 0.0],
	Stuff.SOFT: [0.75, 1.0, 0.8, 1.0, 1.4],
	Stuff.PAPER: [1.0, 1.0, 1.5, 1.0, 2.5],
	Stuff.PLANT: [1.0, 1.0, 1.5, 1.0, 1.5],
	Stuff.TIMBER: [0.08, 1.0, 0.5, 0.3, 0.2], ## beams as thick as a leg: that's a job for explosions
}
const SURFACE := {Stuff.WOOD: MapSolids.Surface.WOOD, Stuff.METAL: MapSolids.Surface.METAL, Stuff.SOFT: MapSolids.Surface.SOFT, Stuff.PAPER: MapSolids.Surface.SOFT, Stuff.PLANT: MapSolids.Surface.DIRT, Stuff.TIMBER: MapSolids.Surface.WOOD}

class Kind:
	var name := ""
	var stuff := Stuff.WOOD
	## Damage until it breaks, before HARM.
	var health := 100.0
	## What it takes out of a bullet that goes straight through the usual way. Compare WeaponDef.pierce.
	var stops := 1.0
	## That usual way, in meters. A longer way through takes more out of it, a shorter one less.
	var thick := 0.3
	## Bob runs right through it.
	var light := false
	## Tips over in one piece, instead of falling apart.
	var falls := false
	var group := "" ## for the statistics
	## A bullet that only hits the parts nobody can bump into does this many times as much: see FRAGILE.
	var fragile := 1.0
	## You can see through it, and hardly hold back a bullet with it: chain-link.
	var sheer := false
	## People and bots walk over it, see BotNav. It falls apart in many big pieces, and doesn't lean before.
	var bridge := false
	## Whoever lands on it goes up again.
	var bouncy := false


#                      material       health stops thick  light  falls  group
const KINDS := {
	"fence":          [Stuff.WOOD,     130.0, 0.40, 0.10, true,  false, "fences"],
	"picket":         [Stuff.WOOD,      70.0, 0.30, 0.08, true,  false, "fences"],
	"chain_link":     [Stuff.METAL,    100.0, 0.12, 0.05, true,  true,  "fences"],
	"street_lamp":    [Stuff.METAL,    170.0, 3.00, 0.18, false, true,  "lights"],
	"traffic_light":  [Stuff.METAL,    210.0, 3.00, 0.20, false, true,  "lights"],
	"floor_lamp":     [Stuff.METAL,     15.0, 0.50, 0.10, true,  true,  "lights"],
	"stop_sign":      [Stuff.METAL,     60.0, 1.00, 0.08, true,  true,  "signs"],
	"pole_sign":      [Stuff.METAL,     55.0, 1.00, 0.08, true,  true,  "signs"],
	"street_names":   [Stuff.METAL,     70.0, 1.00, 0.10, true,  true,  "signs"],
	"meter":          [Stuff.METAL,     70.0, 1.20, 0.14, true,  true,  "street"],
	"mailbox":        [Stuff.METAL,    240.0, 1.60, 0.50, false, true,  "street"],
	"news_box":       [Stuff.METAL,    110.0, 0.90, 0.42, true,  true,  "street"],
	"bench":          [Stuff.WOOD,     170.0, 0.50, 0.50, true,  false, "street"],
	"trash_can":      [Stuff.METAL,     90.0, 0.90, 0.44, true,  true,  "trash"],
	"bin_":           [Stuff.METAL,     35.0, 0.60, 0.32, true,  true,  "trash"],
	"dumpster":       [Stuff.METAL,    900.0, 2.70, 1.10, false, false, "trash"],
	"crate":          [Stuff.WOOD,     110.0, 0.70, 0.50, true,  false, "crates"],
	"pallet":         [Stuff.WOOD,      90.0, 0.30, 0.14, true,  false, "crates"],
	"boxes":          [Stuff.PAPER,     45.0, 0.25, 0.50, true,  false, "crates"],
	"produce":        [Stuff.WOOD,     220.0, 0.90, 0.90, false, false, "crates"],
	"ac_unit":        [Stuff.METAL,    260.0, 1.90, 0.85, false, false, "machines"],
	"vending":        [Stuff.METAL,    480.0, 2.40, 0.78, false, true,  "machines"],
	"arcade_cab":     [Stuff.WOOD,     300.0, 1.60, 0.70, false, true,  "machines"],
	"jukebox":        [Stuff.WOOD,     300.0, 1.60, 0.56, false, true,  "machines"],
	"bbq":            [Stuff.METAL,     80.0, 1.00, 0.50, true,  true,  "furniture"],
	"umbrella_table": [Stuff.WOOD,      80.0, 0.40, 0.70, true,  false, "furniture"],
	"chair":          [Stuff.WOOD,      50.0, 0.30, 0.42, true,  false, "furniture"],
	"cafe_chair":     [Stuff.WOOD,      50.0, 0.30, 0.38, true,  false, "furniture"],
	"stool":          [Stuff.SOFT,      50.0, 0.35, 0.34, true,  true,  "furniture"],
	"office_chair":   [Stuff.SOFT,      60.0, 0.35, 0.44, true,  true,  "furniture"],
	"table":          [Stuff.WOOD,      90.0, 0.45, 0.80, true,  false, "furniture"],
	"round_table":    [Stuff.WOOD,      80.0, 0.45, 0.80, true,  false, "furniture"],
	"coffee_table":   [Stuff.WOOD,      80.0, 0.45, 0.60, true,  false, "furniture"],
	"diner_table":    [Stuff.WOOD,     120.0, 0.50, 0.62, true,  false, "furniture"],
	"steel_table":    [Stuff.METAL,    240.0, 1.10, 0.80, false, false, "furniture"],
	"nightstand":     [Stuff.WOOD,      80.0, 0.60, 0.40, true,  false, "furniture"],
	"desk":           [Stuff.WOOD,     160.0, 0.70, 0.60, true,  false, "furniture"],
	"workbench":      [Stuff.WOOD,     220.0, 0.90, 0.60, false, false, "furniture"],
	"tv_stand":       [Stuff.WOOD,     120.0, 0.60, 0.42, true,  false, "furniture"],
	"dresser":        [Stuff.WOOD,     220.0, 1.10, 0.46, false, false, "furniture"],
	"wardrobe":       [Stuff.WOOD,     280.0, 1.20, 0.60, false, false, "furniture"],
	"bookcase":       [Stuff.WOOD,     240.0, 1.60, 0.30, false, false, "shelves"],
	"wire_shelf":     [Stuff.METAL,    120.0, 0.90, 0.45, false, false, "shelves"],
	"gondola":        [Stuff.METAL,    360.0, 1.60, 0.80, false, false, "shelves"],
	"record_bin":     [Stuff.WOOD,     240.0, 1.40, 0.75, false, false, "shelves"],
	"armchair":       [Stuff.SOFT,     180.0, 0.60, 0.80, false, false, "furniture"],
	"sofa":           [Stuff.SOFT,     320.0, 0.70, 0.88, false, false, "furniture"],
	"booth_seat":     [Stuff.WOOD,     240.0, 0.80, 0.50, false, false, "furniture"],
	"plant":          [Stuff.PLANT,     35.0, 0.25, 0.32, true,  false, "plants"],
	"picnic_table":   [Stuff.WOOD,     170.0, 0.55, 0.70, true,  false, "furniture"],
	"trampoline":     [Stuff.METAL,    150.0, 0.50, 0.30, false, false, "garden"],
	"hoop":           [Stuff.METAL,    170.0, 1.50, 0.12, true,  true,  "signs"],
	"postbox":        [Stuff.METAL,     55.0, 0.70, 0.22, true,  true,  "street"],
	"barrier":        [Stuff.WOOD,      80.0, 0.35, 0.12, true,  false, "street"],
	"cone":           [Stuff.SOFT,      25.0, 0.10, 0.20, true,  true,  "street"],
	"laundry":        [Stuff.SOFT,      70.0, 0.08, 0.05, true,  false, "garden"],
	# Six grenades, launcher rounds or toy cars right on it bring a bridge down.
	"footbridge":     [Stuff.TIMBER,  1050.0, 1.60, 0.12, false, false, "bridges"],
}

## Glass and thin housings: shooting at the head brings these down sooner than shooting at the pole.
const FRAGILE := {"street_lamp": 2.5, "traffic_light": 2.5, "floor_lamp": 2.0}
const SHEER: Array[String] = ["chain_link"]

# Doors and windows have been breakable for longer, and keep their own rules. These are for bullets.
const GLASS_STOPS := 0.15
const DOOR_STOPS := 1.1
const METAL_DOOR_STOPS := 2.3
const DOOR_HEALTH := 260.0
const METAL_DOOR_HEALTH := 480.0

## How much damage shows: from the first number on it's battered, from the second one on it's nearly done.
const STAGES: Array[float] = [0.0, 0.34, 0.68, 1.0]
## A bridge shows the very first hit, and after four of six it looks like the next one could be the last.
const BRIDGE_STAGES: Array[float] = [0.0, 0.14, 0.64, 1.0]
const BROKEN := 3

static var _kinds: Dictionary[String, Kind] = {}


static func kind(name: String) -> Kind:
	if not _kinds.has(name):
		var k := Kind.new()
		var v: Array = KINDS.get(name, KINDS["crate"])
		k.name = name
		k.stuff = v[0]
		k.health = v[1]
		k.stops = v[2]
		k.thick = v[3]
		k.light = v[4]
		k.falls = v[5]
		k.group = v[6]
		k.fragile = FRAGILE.get(name, 1.0)
		k.sheer = name in SHEER
		k.bridge = k.group == "bridges"
		k.bouncy = k.name == "trampoline"
		_kinds[name] = k
	return _kinds[name]


static func stage(damage: float, bridge := false) -> int:
	var steps := BRIDGE_STAGES if bridge else STAGES
	for i in [3, 2, 1]:
		if damage >= steps[i] - 0.0001:
			return i
	return 0
