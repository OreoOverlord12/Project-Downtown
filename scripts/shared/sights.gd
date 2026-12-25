class_name Sights
extends RefCounted
## What every gun can be aimed with. The first one in each list is what a gun comes with.
## Sights are only for looks: damage, spread and speed are the same with all of them.

enum Kind { IRON, DOT, SCOPE }

const GUNS: Array[String] = ["rifle", "shotgun", "smg", "sniper", "pistol"] ## in the order they are sent
const FOR := {
	"rifle": [["dot", Kind.DOT, "Red dot"], ["zoom", Kind.DOT, "Red dot 1.5x"], ["peep", Kind.IRON, "Ring"], ["notch", Kind.IRON, "Notch"], ["glow", Kind.IRON, "Glow"]],
	"smg": [["dot", Kind.DOT, "Red dot"], ["peep", Kind.IRON, "Ring"], ["notch", Kind.IRON, "Notch"], ["glow", Kind.IRON, "Glow"]],
	"shotgun": [["bead", Kind.IRON, "Bead"], ["ring", Kind.IRON, "Ring"], ["glow", Kind.IRON, "Glow"]],
	"sniper": [["scope", Kind.SCOPE, "Scope"], ["dot", Kind.DOT, "Red dot"]],
	"pistol": [["bead", Kind.IRON, "Bead"], ["glow", Kind.IRON, "Glow"], ["tall", Kind.IRON, "Tall"], ["dot", Kind.DOT, "Red dot"]],
}
const ZOOM := 1.5 ## how much bigger the rifle's second red dot makes things
const PLAIN_VIEW := 66.0 ## field of view of a sniper rifle without its scope; the same as the rifle's

enum Shape { DOT, CIRCLE, CROSS, ARROW }
const SHAPES: Array[String] = ["Dot", "Circle", "Cross", "Arrow"]
const COLORS: Array[Color] = [Color(1.0, 0.20, 0.13), Color(0.25, 1.0, 0.35), Color(0.30, 0.66, 1.0), Color(1.0, 0.88, 0.20), Color(1.0, 1.0, 1.0)]
const COLOR_NAMES: Array[String] = ["Red", "Green", "Blue", "Yellow", "White"]


static func list(gun: String) -> Array:
	return FOR.get(gun, [])


static func entry(gun: String, sight: int) -> Array:
	var all := list(gun)
	if all.is_empty():
		return ["", Kind.IRON, ""]
	return all[sight] if sight >= 0 and sight < all.size() else all[0]


static func model(gun: String, sight: int) -> String:
	return "sight_%s_%s" % [gun, entry(gun, sight)[0]]


static func title(gun: String, sight: int) -> String:
	return entry(gun, sight)[2]


static func kind(gun: String, sight: int) -> Kind:
	return entry(gun, sight)[1]


## Field of view while aiming this gun with this sight.
static func view(g: WeaponDef, sight: int) -> float:
	var usual := PLAIN_VIEW if g.scope and kind(g.model, sight) != Kind.SCOPE else g.aim_fov
	if entry(g.model, sight)[0] == "zoom":
		return rad_to_deg(2.0 * atan(tan(deg_to_rad(usual) * 0.5) / ZOOM))
	return usual


# --- One number per gun, in the order of GUNS: this is how others get to know them --------------

## Which one is on this gun, out of such a list. An empty list means what the guns come with.
static func of(picked: PackedByteArray, gun: String) -> int:
	var i := GUNS.find(gun)
	return picked[i] if i >= 0 and i < picked.size() and picked[i] < list(gun).size() else 0


static func write(b: StreamPeerBuffer, picked: PackedByteArray) -> void:
	for gun in GUNS:
		b.put_u8(of(picked, gun))


static func read(b: StreamPeerBuffer) -> PackedByteArray:
	var picked := PackedByteArray()
	if b.get_available_bytes() >= GUNS.size():
		for i in GUNS.size():
			picked.append(b.get_u8())
	return picked
