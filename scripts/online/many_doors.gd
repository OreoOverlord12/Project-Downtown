class_name ManyDoors
extends RefCounted
## Gets two games together when one of them sits behind a strict router: one that uses another
## door (port) for every visitor, so nobody can know which one to knock on. The strict side opens
## a lot of doors towards the other one, and the other one knocks on a lot of numbers. With these
## counts they miss each other less than once in a hundred times.

const DOORS := 256
const NEAR := 512 ## many routers hand out numbers close to the last one, so half the guesses are there
const ANYWHERE := 768
const EVERY_MS := 900

## Two bytes that the game itself ignores.
const KNOCK: Array[int] = [0x0F, 0xFE]
const THIS_ONE := 0xFD ## in place of the second byte: "this is the door, call me here"

var ip := ""
var port := 0

var _doors: Array[PacketPeerUDP] = []
var _knocked_at := -EVERY_MS


## The numbers to knock on, when "seen" is one that this router has used just now.
static func guesses(seen: int) -> PackedInt32Array:
	var out := {}
	for i in range(-64, NEAR - 64):
		if seen + i >= 1024 and seen + i < 65536:
			out[seen + i] = true
	while out.size() < NEAR + ANYWHERE:
		out[randi_range(1024, 65535)] = true
	return PackedInt32Array(out.keys())


static func knock(second := KNOCK[1]) -> PackedByteArray:
	return PackedByteArray([KNOCK[0], second])


## The strict side: open doors towards somebody whose address we do know.
func open(p_ip: String, p_port: int) -> void:
	ip = p_ip
	port = p_port
	for i in DOORS:
		var u := PacketPeerUDP.new()
		if u.bind(0, "0.0.0.0", 2048) != OK:
			break
		u.set_dest_address(ip, port)
		_doors.append(u)


## Call this often. Gives back which of our doors somebody knocked on, or 0.
func poll() -> int:
	var now := Time.get_ticks_msec()
	if now - _knocked_at >= EVERY_MS:
		_knocked_at = now
		for u in _doors:
			u.put_packet(knock())
	for u in _doors:
		while u.get_available_packet_count() > 0:
			var data := u.get_packet()
			if data.size() == 2 and data[0] == KNOCK[0] and u.get_packet_ip() == ip:
				return u.get_local_port()
	return 0


func count() -> int:
	return _doors.size()


func close() -> void:
	for u in _doors:
		u.close()
	_doors.clear()
