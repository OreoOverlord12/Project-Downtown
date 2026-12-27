class_name Cosmetics
extends RefCounted
## Camos for the characters and skins for the weapons. They only change how things look, never how they work.
##
## A camo belongs to one character and a skin to one weapon, and each gets bought for that one (see Catalog). What
## somebody has on travels as a few bytes: one for each class (its camo), then one for each weapon in GUNS (its
## skin). 0 is the usual look, 1 to 4 are the ones below.

const CAMOS: Array[String] = ["woodland", "digital", "flames", "galaxy"]
const CAMO_NAMES: Array[String] = ["Woodland", "Digital", "Flames", "Galaxy"]
const CAMO_ABOUT: Array[String] = [
	"Classic camouflage blotches in your team's colors.",
	"Small square blocks in your team's colors.",
	"Flames that lick up from below, in your team's colors.",
	"Clouds of color and stars, in your team's colors."]
const SKINS: Array[String] = ["woodland", "walnut", "neon", "gold"]
const SKIN_NAMES: Array[String] = ["Woodland", "Walnut", "Neon circuit", "Gold"]
const SKIN_ABOUT: Array[String] = [
	"Green and brown camouflage paint.",
	"Polished dark walnut with its grain.",
	"Black, with green tracks that glow.",
	"Shiny gold with fine engraving."]
const PRICES: Array[int] = [500, 1000, 1500, 2000] ## for the first to the fourth of each

const CLASSES := 5
## Every weapon that can have a skin. They go over the network in this order: never move one, only add at the end.
const GUNS: Array[String] = ["rifle", "rifle_heavy", "shotgun", "double", "autoshot", "smg", "smg_light", "smg_heavy", "smg_old",
	"sniper", "sniper_light", "dmr", "launcher", "pistol", "revolver", "sawedoff", "knuckles", "bat", "sledge"]


static func size() -> int:
	return CLASSES + GUNS.size()


static func camo(worn: PackedByteArray, class_index: int) -> int:
	if class_index < 0 or class_index >= CLASSES or class_index >= worn.size():
		return 0
	return worn[class_index] if worn[class_index] <= CAMOS.size() else 0


static func skin(worn: PackedByteArray, gun: String) -> int:
	var i := GUNS.find(gun)
	if i < 0 or CLASSES + i >= worn.size():
		return 0
	return worn[CLASSES + i] if worn[CLASSES + i] <= SKINS.size() else 0


## Nothing on.
static func plain() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(size())
	return out


static func write(b: StreamPeerBuffer, worn: PackedByteArray) -> void:
	for i in size():
		b.put_u8(worn[i] if i < worn.size() else 0)


static func read(b: StreamPeerBuffer) -> PackedByteArray:
	var out := PackedByteArray()
	if b.get_available_bytes() >= size():
		for i in size():
			out.append(b.get_u8())
	return out


# --- Ids in the shop --------------------------------------------------------------------------------


static func camo_id(body: String, which: int) -> String:
	return "camo/%s/%s" % [body, CAMOS[which - 1]] if which > 0 and which <= CAMOS.size() else ""


static func skin_id(gun: String, which: int) -> String:
	return "skin/%s/%s" % [gun, SKINS[which - 1]] if which > 0 and which <= SKINS.size() else ""
