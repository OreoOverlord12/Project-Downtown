class_name Gear
extends RefCounted
## The guns somebody wants: a main gun, a second weapon and a kind of grenade for every class. The
## numbers are places in the lists of ClassDef.

const CLASSES := 5

var mains := PackedByteArray([0, 0, 0, 0, 0])
var seconds := PackedByteArray([0, 0, 0, 0, 0])
var nades := PackedByteArray([0, 0, 0, 0, 0])
# What they have unlocked, one bit for every place in those lists. Bots have everything.
var classes_open := 255
var mains_open := PackedByteArray([15, 15, 15, 15, 15])
var seconds_open := PackedByteArray([15, 15, 15, 15, 15])


## Every pick is 0 to 3.
func put(class_index: int, main: int, second: int, nade: int) -> void:
	if class_index >= 0 and class_index < CLASSES:
		mains[class_index] = clampi(main, 0, 3)
		seconds[class_index] = clampi(second, 0, 3)
		nades[class_index] = clampi(nade, 0, 3)


func outfit(d: ClassDef, class_index: int) -> ClassDef:
	if class_index < 0 or class_index >= CLASSES:
		return d.outfit(0, 0, 0)
	return d.outfit(_unlocked(mains[class_index], mains_open[class_index]), _unlocked(seconds[class_index], seconds_open[class_index]), nades[class_index])


## This one, or the first one they have.
static func _unlocked(pick: int, open: int) -> int:
	if open & (1 << pick):
		return pick
	for i in 4:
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
	return mains == o.mains and seconds == o.seconds and nades == o.nades


func write(b: StreamPeerBuffer) -> void:
	b.put_u8(classes_open)
	for i in CLASSES:
		b.put_u8(mains[i] | (seconds[i] << 2) | (nades[i] << 4))
		b.put_u8(mains_open[i] | (seconds_open[i] << 4))


static func read(b: StreamPeerBuffer) -> Gear:
	var g := Gear.new()
	if b.get_available_bytes() >= CLASSES * 2 + 1:
		g.classes_open = b.get_u8()
		for i in CLASSES:
			var v := b.get_u8()
			g.put(i, v & 3, (v >> 2) & 3, (v >> 4) & 3)
			v = b.get_u8()
			g.mains_open[i] = v & 15
			g.seconds_open[i] = v >> 4
	return g


# --- One byte that says what somebody is and holds ----------------------------------------------

## The class (0..7), which of its main guns and second weapons, and which of the two is meant.
static func pack(class_index: int, main_pick: int, second_pick: int, slot := 0) -> int:
	return (class_index & 7) | ((main_pick & 3) << 3) | ((second_pick & 3) << 5) | (128 if slot == 1 else 0)


static func pack_def(class_index: int, d: ClassDef, slot := 0) -> int:
	return pack(class_index, d.main_pick, d.second_pick, slot)


static func class_of(code: int) -> int:
	return code & 7


static func slot_of(code: int) -> int:
	return 1 if code & 128 else 0


## Only the guns: the main one, and four times which second weapon.
static func guns_of(code: int) -> int:
	return (code >> 3) & 15


## The class with those guns, out of the list of all classes. The grenade isn't in that byte.
static func unpack(code: int, defs: Array[ClassDef], nade_pick := 0) -> ClassDef:
	return defs[mini(code & 7, defs.size() - 1)].outfit((code >> 3) & 3, (code >> 5) & 3, nade_pick)
