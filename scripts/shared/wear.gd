class_name Wear
extends RefCounted
## What has been broken and damaged on the map, packed small, so that the next host goes on with the same
## holes, dents and cracks. It's part of the Baton.
##
## Everything has a number in here: first the things of Breakable, then the windows, then the doors, and
## then the doors once more for those that are smashed and come back in a while.
##
##   gone   one bit for everything that is broken for the rest of the match
##   hurt   only what is damaged but still there: number, how much (1 to 254), and one more number for
##          windows (where the crack is) and smashed doors (which way they fell)
##
## Rounding always goes up, and the same value comes out the same every time. So no matter how often the
## host changes, nothing ever gets repaired by it.

const PLAIN := 255 ## as the third number: there is none

const MOST := 254.0
const DOOR_STEP := 12.0 ## ticks: a smashed door is gone for 45 s, that's 225 of these


static func gone(w: SimWorld) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize((w.props.size() + w.panes.size() + w.doors.size() + 7) >> 3)
	var i := 0
	for p in w.props:
		_mark(out, i, p.broken)
		i += 1
	for p in w.panes:
		_mark(out, i, p.broken)
		i += 1
	for d in w.doors:
		_mark(out, i, d.glass_gone)
		i += 1
	return out


static func is_gone(bits: PackedByteArray, i: int) -> bool:
	return i >> 3 < bits.size() and bits[i >> 3] & (1 << (i & 7)) != 0


static func _mark(bits: PackedByteArray, i: int, on: bool) -> void:
	if on:
		bits[i >> 3] |= 1 << (i & 7)


static func _steps(part: float) -> int:
	return clampi(ceili(part * 255.0 - 0.001), 1, int(MOST)) if part > 0.0 else 0


## Three numbers for everything that is damaged, in the order of their numbers.
static func hurt(w: SimWorld, tick: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var i := 0
	for p in w.props:
		if p.damage > 0.0 and not p.broken:
			out.append_array([i, _steps(p.damage), PLAIN])
		i += 1
	for p in w.panes:
		if p.damage > 0.0 and not p.broken:
			out.append_array([i, _steps(p.damage), clampi(int((p.spot.x + 1.0) * 7.0 + 0.5), 0, 14) << 4 | clampi(int((p.spot.y + 1.0) * 7.0 + 0.5), 0, 14)])
		i += 1
	for d in w.doors:
		var part := d.glass_damage if d.glass and not d.glass_gone else d.wear
		if part > 0.0 and not d.broken:
			out.append_array([i, _steps(part), PLAIN])
		i += 1
	for d in w.doors:
		if d.broken and d.hold_until > tick:
			out.append_array([i, clampi(ceili((d.hold_until - tick) / DOOR_STEP), 1, int(MOST)), int(d.side < 0.0)])
		i += 1
	return out


## Puts all of that onto a map where everything is whole. Hands out the smashed doors: [door, ticks left].
static func apply(w: SimWorld, bits: PackedByteArray, list: PackedInt32Array) -> Array[Array]:
	var doors: Array[Array] = []
	var first_pane := w.props.size()
	var first_door := first_pane + w.panes.size()
	var first_smashed := first_door + w.doors.size()
	if bits.size() == (first_smashed + 7) >> 3:
		for i in first_smashed:
			if is_gone(bits, i):
				if i < first_pane:
					w.set_prop(w.props[i], true)
				elif i < first_door:
					w.set_pane(w.panes[i - first_pane], true)
				else:
					w.set_door_glass(w.doors[i - first_door], true)
	for k in range(0, list.size() - 2, 3):
		var i := list[k]
		var part := list[k + 1] / 255.0
		if i < first_pane:
			if not w.props[i].broken:
				w.props[i].damage = part
		elif i < first_door:
			var p := w.panes[i - first_pane]
			if not p.broken:
				p.damage = part
				p.spot = Vector2((list[k + 2] >> 4) / 7.0 - 1.0, (list[k + 2] & 15) / 7.0 - 1.0).clampf(-1.0, 1.0)
		elif i < first_smashed:
			var d := w.doors[i - first_door]
			if d.glass and not d.glass_gone:
				d.glass_damage = part
			elif not d.glass:
				d.wear = part
		elif i < first_smashed + w.doors.size():
			var d := w.doors[i - first_smashed]
			d.side = -1.0 if list[k + 2] == 1 else 1.0
			doors.append([d, int(list[k + 1] * DOOR_STEP)])
	return doors


## The note for the next host can be a second old. Whoever takes over has seen what broke since then.
static func add_seen(t: Baton, w: SimWorld, stage_of: Callable) -> void:
	var doors := w.props.size() + w.panes.size()
	if t.wreck.size() != (doors + w.doors.size() + 7) >> 3:
		return
	var now := gone(w)
	for k in now.size():
		t.wreck[k] |= now[k]
	var had := {}
	for k in range(0, t.hurt.size() - 2, 3):
		had[t.hurt[k]] = k
	for i in w.props.size():
		var least := _steps((Breakable.BRIDGE_STAGES if w.props[i].def.bridge else Breakable.STAGES)[clampi(stage_of.call(i), 0, Breakable.BROKEN - 1)])
		if least > 0 and not is_gone(t.wreck, i):
			if not had.has(i):
				t.hurt.append_array([i, least, PLAIN])
			elif t.hurt[had[i] + 1] < least:
				t.hurt[had[i] + 1] = least
	for d in w.doors:
		var i := doors + w.doors.size() + d.id - 1
		if d.broken and not had.has(i):
			t.hurt.append_array([i, int(GameConst.DOOR_REPAIR_TICKS / DOOR_STEP), int(d.side < 0.0)])


# --- The list as bytes ----------------------------------------------------------------------------


## Two bytes for most of them: how many numbers further it is, and how much. If there isn't enough room for
## all, the most damaged ones go along.
static func pack(list: PackedInt32Array, room: int) -> PackedByteArray:
	var order := range(0, list.size() - 2, 3)
	var by_number := func(a: int, b: int) -> bool: return list[a] < list[b]
	order.sort_custom(by_number)
	var out := _pack(list, order)
	while out.size() > room and not order.is_empty():
		order.sort_custom(func(a: int, b: int) -> bool: return list[a + 1] > list[b + 1] if list[a + 1] != list[b + 1] else list[a] < list[b])
		order.resize(mini(int(order.size() * float(room) / out.size()), order.size() - 1))
		order.sort_custom(by_number)
		out = _pack(list, order)
	return out


static func _pack(list: PackedInt32Array, order: Array) -> PackedByteArray:
	var out := PackedByteArray()
	var before := 0
	for k: int in order:
		var more := list[k] - before
		before = list[k]
		while more >= 255:
			out.append(255)
			more -= 255
		out.append(more)
		if list[k + 2] == PLAIN:
			out.append(list[k + 1])
		else:
			out.append_array([255, list[k + 1], list[k + 2]])
	return out


## Whatever is odd about it is left out.
static func unpack(raw: PackedByteArray) -> PackedInt32Array:
	var out := PackedInt32Array()
	var i := 0
	var number := 0
	while i < raw.size():
		while i < raw.size() and raw[i] == 255:
			number += 255
			i += 1
		if i + 1 >= raw.size():
			break
		number += raw[i]
		if raw[i + 1] != 255:
			if raw[i + 1] > 0:
				out.append_array([number, raw[i + 1], PLAIN])
			i += 2
		elif i + 3 < raw.size():
			out.append_array([number, clampi(raw[i + 2], 1, int(MOST)), mini(raw[i + 3], 254)])
			i += 4
		else:
			break
	return out
