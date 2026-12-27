class_name Gear
extends RefCounted
## What somebody wants to take along: a main gun, a second weapon, something to hit people with and a kind
## of grenade for every class. The numbers are places in the lists of ClassDef.

const CLASSES := 5
const BYTES := 1 + CLASSES * 5

var mains := PackedByteArray([0, 0, 0, 0, 0])
var seconds := PackedByteArray([0, 0, 0, 0, 0])
var melees := PackedByteArray([0, 0, 0, 0, 0])
var nades := PackedByteArray([0, 0, 0, 0, 0])
# What they have unlocked, one bit for every place in those lists. Bots have everything.
var classes_open := 255
var mains_open := PackedByteArray([15, 15, 15, 15, 15])
var seconds_open := PackedByteArray([15, 15, 15, 15, 15])
var melees_open := PackedByteArray([15, 15, 15, 15, 15])
var nades_open := PackedByteArray([255, 255, 255, 255, 255])


## Every pick is 0 to 3, but there are more kinds of grenades: 0 to 7.
func put(class_index: int, main: int, second: int, nade: int, melee := 0) -> void:
	if class_index >= 0 and class_index < CLASSES:
		mains[class_index] = clampi(main, 0, 3)
		seconds[class_index] = clampi(second, 0, 3)
		melees[class_index] = clampi(melee, 0, 3)
		nades[class_index] = clampi(nade, 0, 7)


func outfit(d: ClassDef, class_index: int) -> ClassDef:
	var i := class_index
	if i < 0 or i >= CLASSES:
		return d.outfit(0, 0, 0)
	return d.outfit(_unlocked(mains[i], mains_open[i]), _unlocked(seconds[i], seconds_open[i]), _unlocked(nades[i], nades_open[i]), _unlocked(melees[i], melees_open[i]))


## This one, or the first one they have.
static func _unlocked(pick: int, open: int) -> int:
	if open & (1 << pick):
		return pick
	for i in 8:
		if open & (1 << i):
			return i
	return 0


func class_or_first(i: int) -> int:
	if classes_open & (1 << i):
		return i
	for k in CLASSES:
		if classes_open & (1 << k):
			return k
	return 0


func same(o: Gear) -> bool:
	return mains == o.mains and seconds == o.seconds and melees == o.melees and nades == o.nades


func write(b: StreamPeerBuffer) -> void:
	b.put_u8(classes_open)
	for i in CLASSES:
		b.put_u8(mains[i] | (seconds[i] << 2) | (melees[i] << 4))
		b.put_u8(nades[i])
		b.put_u8(mains_open[i] | (seconds_open[i] << 4))
		b.put_u8(melees_open[i])
		b.put_u8(nades_open[i])


static func read(b: StreamPeerBuffer) -> Gear:
	var g := Gear.new()
	if b.get_available_bytes() >= BYTES:
		g.classes_open = b.get_u8()
		for i in CLASSES:
			var v := b.get_u8()
			var nade := b.get_u8()
			g.put(i, v & 3, (v >> 2) & 3, nade & 7, (v >> 4) & 3)
			v = b.get_u8()
			g.mains_open[i] = v & 15
			g.seconds_open[i] = v >> 4
			g.melees_open[i] = b.get_u8() & 15
			g.nades_open[i] = b.get_u8()
	return g


# --- One number that says what somebody is and has -----------------------------------------------

## Two bytes: the class (0..7), which of its main guns, second weapons, melee weapons and grenades, and
## which slot is meant.
static func pack(class_index: int, main_pick: int, second_pick: int, melee_pick := 0, nade_pick := 0, slot := 0) -> int:
	return (class_index & 7) | ((main_pick & 3) << 3) | ((second_pick & 3) << 5) | ((melee_pick & 3) << 7) | ((nade_pick & 7) << 9) | ((slot & 3) << 12)


static func pack_def(class_index: int, d: ClassDef, slot := 0) -> int:
	return pack(class_index, d.main_pick, d.second_pick, d.melee_pick, d.nade_pick, slot)


static func class_of(code: int) -> int:
	return code & 7


static func slot_of(code: int) -> int:
	return (code >> 12) & 3


## Only the weapons, for the logbook: the main one, four times which second one, and 16 times which
## melee one.
static func guns_of(code: int) -> int:
	return (code >> 3) & 63


## The class with those weapons, out of the list of all classes.
static func unpack(code: int, defs: Array[ClassDef]) -> ClassDef:
	return defs[mini(code & 7, defs.size() - 1)].outfit((code >> 3) & 3, (code >> 5) & 3, (code >> 9) & 7, (code >> 7) & 3)
