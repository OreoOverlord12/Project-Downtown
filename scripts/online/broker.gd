class_name Broker
extends RefCounted
## Talks to the free public PeerJS "meeting point". It only passes short notes between two
## games so they can find each other. The match itself never goes through it.

signal opened
signal id_taken
signal closed
signal note(type: String, from: String, data: Dictionary)

const ADDRESS := "wss://0.peerjs.com/peerjs"
const BEAT_MS := 5000

var id := ""
var is_open := false
var address := ADDRESS

var _socket: WebSocketPeer
var _beat_at := 0
var _began := 0


## The names games use at the meeting point. Different versions of the game never meet.
static func lobby_name(slot: int) -> String:
	return "classshooter-v%d-open-%d" % [GameConst.NET_VERSION, slot]


static func list_name(slot: int) -> String:
	return "classshooter-v%d-%d-list-%d" % [GameConst.NET_VERSION, MapList.check(), slot]


static func code_name(code: String) -> String:
	return "classshooter-room-%s" % code


static func random_name() -> String:
	return "classshooter-guest-%s" % Crypto.new().generate_random_bytes(8).hex_encode()


func open(as_id: String) -> void:
	close()
	id = as_id
	_socket = WebSocketPeer.new()
	_began = Time.get_ticks_msec()
	var token := Crypto.new().generate_random_bytes(6).hex_encode()
	var url := "%s?key=peerjs&id=%s&token=%s&version=1.5.4" % [address, id, token]
	if _socket.connect_to_url(url) != OK:
		_socket = null
		closed.emit.call_deferred()


func close() -> void:
	if _socket != null:
		_socket.close()
		_socket = null
	is_open = false


func is_opening() -> bool:
	return _socket != null and not is_open


func send(type: String, to: String, data: Dictionary) -> void:
	if _socket != null and is_open:
		_socket.send_text(JSON.stringify({"type": type, "dst": to, "payload": data}))


func poll() -> void:
	if _socket == null:
		return
	_socket.poll()
	while _socket != null and _socket.get_available_packet_count() > 0:
		var raw := _socket.get_packet()
		if raw.size() > 8000:
			continue
		var m: Variant = JSON.parse_string(raw.get_string_from_utf8())
		if m is Dictionary:
			_read(m)
	if _socket == null:
		return
	if _socket.get_ready_state() == WebSocketPeer.STATE_CLOSED or (not is_open and Time.get_ticks_msec() - _began > 8000):
		# A polite goodbye right after connecting means the name is in use. (The meeting
		# point says so, but the message gets lost when the goodbye comes with it.)
		var refused := not is_open and _socket.get_ready_state() == WebSocketPeer.STATE_CLOSED and _socket.get_close_code() != -1
		_socket = null
		is_open = false
		if refused:
			id_taken.emit()
		else:
			closed.emit()
		return
	if is_open and Time.get_ticks_msec() - _beat_at > BEAT_MS:
		_beat_at = Time.get_ticks_msec()
		_socket.send_text("{\"type\":\"HEARTBEAT\"}")


func _read(m: Dictionary) -> void:
	var type := str(m.get("type", ""))
	match type:
		"OPEN":
			is_open = true
			_beat_at = Time.get_ticks_msec()
			opened.emit()
		"ID-TAKEN":
			close()
			id_taken.emit()
		"ERROR", "INVALID-KEY":
			close()
			closed.emit()
		_:
			var data: Variant = m.get("payload")
			note.emit(type, str(m.get("src", "")), data if data is Dictionary else {})
