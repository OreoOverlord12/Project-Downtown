class_name LanFinder
extends Node
## Looks for games on the home network by calling out to every PC on it.

signal found(game: Dictionary)

var code := ""

var _udp := PacketPeerUDP.new()
var _again_at := 0


func _ready() -> void:
	_udp.set_broadcast_enabled(true)
	if _udp.bind(0, "0.0.0.0") != OK:
		set_process(false)


func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	if now >= _again_at:
		_again_at = now + 600
		var spots := {"255.255.255.255": true, "127.0.0.1": true}
		for ip in IP.get_local_addresses():
			if ip.count(".") == 3 and not ip.begins_with("127."):
				spots[ip.get_basename() + ".255"] = true
		for ip: String in spots:
			_udp.set_dest_address(ip, GameConst.LAN_PORT)
			_udp.put_packet(("CSHOOT?" + code).to_ascii_buffer())
	while _udp.get_available_packet_count() > 0:
		var parts := _udp.get_packet().get_string_from_utf8().split("\n")
		var ip := _udp.get_packet_ip()
		if parts.size() >= 10 and parts[0] == "CSHOOT!" and ip != "":
			found.emit({"ip": ip, "port": int(parts[2]), "people": int(parts[3]), "version": int(parts[4]), "map": int(parts[5]),
				"open": parts[6] == "1", "seats": int(parts[7]), "game": parts[8], "code_ok": parts[9] == "1",
				"gen": int(parts[10]) if parts.size() > 10 else 0, "place": parts[11] if parts.size() > 11 else ""})


func _exit_tree() -> void:
	_udp.close()
