class_name Gear
extends RefCounted
## The guns somebody wants: a main gun for every class, and one second weapon and one kind of
## grenade for all of them. The numbers are places in the lists of ClassDef.

const CLASSES := 5
const SECONDS := 3
const NADES := 4

var mains := PackedByteArray([0, 0, 0, 0, 0])
var second := 0
var nade := 0


func main(class_index: int) -> int:
	return mains[class_index] if class_index >= 0 and class_index < mains.size() else 0


func set_main(class_index: int, pick: int) -> void:
	if class_index >= 0 and class_index < mains.size():
		mains[class_index] = clampi(pick, 0, 3)


func outfit(d: ClassDef, class_index: int) -> ClassDef:
	return d.outfit(main(class_index), second, nade)


func same(o: Gear) -> bool:
	return mains == o.mains and second == o.second and nade == o.nade


func write(b: StreamPeerBuffer) -> void:
	for m in mains:
		b.put_u8(m)
	b.put_u8(second | (nade << 4))


static func read(b: StreamPeerBuffer) -> Gear:
	var g := Gear.new()
	if b.get_available_bytes() > CLASSES:
		for i in CLASSES:
			g.mains[i] = b.get_u8() & 3
		var both := b.get_u8()
		g.second = both & 3
		g.nade = (both >> 4) & 3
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
