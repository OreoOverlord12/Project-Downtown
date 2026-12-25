class_name Wire
extends RefCounted
## Small helpers for reading and writing network messages.


static func put_vec3(b: StreamPeerBuffer, v: Vector3) -> void:
	b.put_float(v.x)
	b.put_float(v.y)
	b.put_float(v.z)


static func get_vec3(b: StreamPeerBuffer) -> Vector3:
	var x := b.get_float()
	var y := b.get_float()
	var z := b.get_float()
	var v := Vector3(x, y, z)
	return v if v.is_finite() else Vector3.ZERO # nobody honest sends that


## Speeds and directions don't need full precision: 1 cm/s steps, up to 327 m/s.
static func put_vel(b: StreamPeerBuffer, v: Vector3) -> void:
	b.put_16(clampi(roundi(v.x * 100.0), -32767, 32767))
	b.put_16(clampi(roundi(v.y * 100.0), -32767, 32767))
	b.put_16(clampi(roundi(v.z * 100.0), -32767, 32767))


static func get_vel(b: StreamPeerBuffer) -> Vector3:
	var x := b.get_16()
	var y := b.get_16()
	var z := b.get_16()
	return Vector3(x, y, z) / 100.0


## Places on the map: 1/128 m steps (under a centimeter), up to 255 m from the middle.
static func put_place(b: StreamPeerBuffer, v: Vector3) -> void:
	b.put_16(clampi(roundi(v.x * 128.0), -32767, 32767))
	b.put_16(clampi(roundi(v.y * 128.0), -32767, 32767))
	b.put_16(clampi(roundi(v.z * 128.0), -32767, 32767))


static func get_place(b: StreamPeerBuffer) -> Vector3:
	var x := b.get_16()
	var y := b.get_16()
	var z := b.get_16()
	return Vector3(x, y, z) / 128.0


static func turn_q(yaw: float) -> int:
	return roundi(fposmod(yaw, TAU) / TAU * 65536.0) & 0xFFFF


static func put_text(b: StreamPeerBuffer, s: String) -> void:
	var raw := s.to_utf8_buffer()
	if raw.size() > 1000:
		raw = raw.slice(0, 1000)
	b.put_u16(raw.size())
	b.put_data(raw)


static func get_text(b: StreamPeerBuffer) -> String:
	var n := b.get_u16()
	if n > b.get_available_bytes():
		return ""
	return (b.get_data(n)[1] as PackedByteArray).get_string_from_utf8()


static func reader(data: PackedByteArray) -> StreamPeerBuffer:
	var b := StreamPeerBuffer.new()
	b.data_array = data
	return b


static func message(type: int) -> StreamPeerBuffer:
	var b := StreamPeerBuffer.new()
	b.put_u8(type)
	return b


## Player names come from strangers, so strip anything that could break the screen.
static func clean_name(s: String) -> String:
	var out := clean_text(s, 18)
	return out if out != "" else "Player"


## The same for anything else people write.
static func clean_text(s: String, longest: int) -> String:
	var out := ""
	for i in mini(s.length(), 1000):
		var c := s.unicode_at(i)
		if c >= 32 and c != 127 and not (c >= 0x200B and c <= 0x200F) and not (c >= 0x202A and c <= 0x202E) and not (c >= 0x2066 and c <= 0x2069):
			out += s[i]
	return out.strip_edges().left(longest)


## A number from a note on a meeting point. Strangers can write whatever they like into those.
static func whole(note: Dictionary, key: String) -> int:
	var v: Variant = note.get(key, 0)
	return int(v) if v is int or (v is float and is_finite(v)) else 0


## The same for yes or no.
static func yes(note: Dictionary, key: String) -> bool:
	return is_same(note.get(key, false), true)
