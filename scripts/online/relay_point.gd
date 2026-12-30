class_name RelayPoint
extends RefCounted
## A second kind of meeting point besides PeerJS: a free public message board (MQTT). It only
## passes short notes between two games so they can find each other; the match never goes
## through it. Anyone can read these boards, so the notes are scrambled.

signal opened
signal closed
signal note(topic: String, data: Dictionary)

const BOARDS: Array[String] = ["broker.emqx.io:1883", "broker.hivemq.com:1883"]
const BEAT_MS := 20000
const LONGEST := 4000

var name := ""
var is_open := false

var _tcp: StreamPeerTCP
var _query := IP.RESOLVER_INVALID_ID
var _port := 1883
var _topics: Array[String] = []
var _buffer := PackedByteArray()
var _said_hello := false
var _began := 0
var _beat_at := 0
var _heard_at := 0
var _packet := 1


static func open_topic() -> String:
	return "clshoot/o/" + ("v%d-%d" % [GameConst.NET_VERSION, MapList.check()]).sha256_text().left(16)


## Where matches are listed that anyone may join by hand. Quick Match never looks there.
static func list_topic() -> String:
	return "clshoot/l/" + ("v%d-%d" % [GameConst.NET_VERSION, MapList.check()]).sha256_text().left(16)


static func code_topic(code: String) -> String:
	return "clshoot/c/" + ("room " + code).sha256_text().left(16)


static func reply_topic(id: String) -> String:
	return "clshoot/t/" + id


func open(address: String, topics: Array[String]) -> void:
	close()
	name = address.get_slice(":", 0)
	_port = int(address.get_slice(":", 1))
	_topics = topics
	_began = Time.get_ticks_msec()
	_query = IP.resolve_hostname_queue_item(name, IP.TYPE_IPV4)


func close() -> void:
	if _query != IP.RESOLVER_INVALID_ID:
		IP.erase_resolve_item(_query)
		_query = IP.RESOLVER_INVALID_ID
	if _tcp != null:
		if is_open:
			_tcp.put_data(PackedByteArray([0xE0, 0]))
		_tcp.disconnect_from_host()
		_tcp = null
	is_open = false
	_said_hello = false
	_buffer.clear()


func is_busy() -> bool:
	return _tcp != null or _query != IP.RESOLVER_INVALID_ID


func send(topic: String, data: Dictionary) -> void:
	if not is_open:
		return
	var body := _text(topic)
	body.append_array(scramble(data))
	_put(0x30, body)


func poll() -> void:
	if not is_busy():
		return
	var now := Time.get_ticks_msec()
	if not is_open and now - _began > 7000:
		_fail()
		return
	if _query != IP.RESOLVER_INVALID_ID:
		var status := IP.get_resolve_item_status(_query)
		if status == IP.RESOLVER_STATUS_WAITING:
			return
		var ip := IP.get_resolve_item_address(_query) if status == IP.RESOLVER_STATUS_DONE else ""
		IP.erase_resolve_item(_query)
		_query = IP.RESOLVER_INVALID_ID
		_tcp = StreamPeerTCP.new()
		if ip == "" or _tcp.connect_to_host(ip, _port) != OK:
			_fail()
			return
	_tcp.poll()
	var state := _tcp.get_status()
	if state == StreamPeerTCP.STATUS_CONNECTING:
		return
	if state != StreamPeerTCP.STATUS_CONNECTED:
		_fail()
		return
	if not _said_hello:
		_said_hello = true
		_tcp.set_no_delay(true)
		var hello := _text("MQTT")
		hello.append_array([4, 2, 0, 60])
		hello.append_array(_text("cs" + Crypto.new().generate_random_bytes(9).hex_encode()))
		_put(0x10, hello)
	var waiting := _tcp.get_available_bytes()
	if waiting > 0:
		_heard_at = now
		_buffer.append_array(_tcp.get_data(mini(waiting, 65536))[1])
		_read()
	if is_open:
		if now - _beat_at > BEAT_MS:
			_beat_at = now
			_put(0xC0, PackedByteArray())
		if now - _heard_at > BEAT_MS * 3:
			_fail()


func _fail() -> void:
	close()
	closed.emit()


static func _text(s: String) -> PackedByteArray:
	var raw := s.to_utf8_buffer()
	var out := PackedByteArray([raw.size() >> 8, raw.size() & 255])
	out.append_array(raw)
	return out


func _put(kind: int, body: PackedByteArray) -> void:
	var out := PackedByteArray([kind])
	var n := body.size()
	while true:
		out.append((n & 127) | (128 if n > 127 else 0))
		n >>= 7
		if n == 0:
			break
	out.append_array(body)
	_tcp.put_data(out)


func _read() -> void:
	while _tcp != null and _buffer.size() >= 2:
		var size := 0
		var at := 1
		var shift := 0
		while true:
			if at >= _buffer.size():
				return
			size |= (_buffer[at] & 127) << shift
			shift += 7
			at += 1
			if _buffer[at - 1] < 128:
				break
			if shift > 21:
				_fail()
				return
		if size > 100000:
			_fail()
			return
		if _buffer.size() < at + size:
			return
		var kind := _buffer[0]
		var body := _buffer.slice(at, at + size)
		_buffer = _buffer.slice(at + size)
		_message(kind, body)


func _message(kind: int, body: PackedByteArray) -> void:
	match kind >> 4:
		2: # hello back
			if body.size() < 2 or body[1] != 0:
				_fail()
				return
			for t in _topics:
				var ask := PackedByteArray([_packet >> 8, _packet & 255])
				_packet += 1
				ask.append_array(_text(t))
				ask.append(0)
				_put(0x82, ask)
			if _topics.is_empty():
				_ready()
		9: # now listening
			if body.size() >= 3 and body[2] == 0x80:
				_fail()
			elif not is_open:
				_ready()
		3:
			if body.size() < 2 or body.size() > LONGEST:
				return
			var n := body[0] * 256 + body[1]
			if (kind & 6) != 0 or body.size() < 2 + n:
				return
			var data := unscramble(body.slice(2 + n))
			if not data.is_empty():
				note.emit(body.slice(2, 2 + n).get_string_from_utf8(), data)


func _ready() -> void:
	is_open = true
	_beat_at = Time.get_ticks_msec()
	_heard_at = _beat_at
	opened.emit()


static func _key() -> PackedByteArray:
	return ("class shooter notes " + str(GameConst.PROTOCOL_VERSION / 100)).sha256_buffer()


static func scramble(data: Dictionary) -> PackedByteArray:
	var raw := JSON.stringify(data).to_utf8_buffer()
	var pad := 16 - raw.size() % 16
	for i in pad:
		raw.append(pad)
	var iv := Crypto.new().generate_random_bytes(16)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, _key(), iv)
	var out := iv + aes.update(raw)
	aes.finish()
	return out


static func unscramble(raw: PackedByteArray) -> Dictionary:
	if raw.size() < 32 or raw.size() % 16 != 0:
		return {}
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, _key(), raw.slice(0, 16))
	var text := aes.update(raw.slice(16))
	aes.finish()
	var pad := text[text.size() - 1]
	if pad < 1 or pad > 16:
		return {}
	text = text.slice(0, text.size() - pad)
	if text.is_empty() or text[0] != 123: # "{"
		return {}
	var json := JSON.new()
	if json.parse(text.get_string_from_utf8()) != OK or not json.data is Dictionary:
		return {}
	return json.data


## Automatic tests bring their own boards.
static func boards() -> Array[String]:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--boards="):
			var out: Array[String] = []
			out.assign(Array(a.trim_prefix("--boards=").split(",", false)))
			return out
	return BOARDS
