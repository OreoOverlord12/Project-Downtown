class_name RouterHelper
extends Node
## Gets friends on the internet past your router, without anyone opening router settings
## if at all possible:
##   1. Asks the router to open the game's port (UPnP).
##   2. Finds out what address the outside world sees, by asking a public "what's my
##      address" server (STUN). Only that question is sent, nothing about the game.

signal finished

enum State { IDLE, WORKING, OPENED, NO_ROUTER, REFUSED, DOUBLE }

const STUN_SERVERS: Array[String] = ["stun.cloudflare.com:3478", "stun.l.google.com:19302"]
const STUN_MAGIC := 0x2112A442

var state := State.IDLE
var gateway_ip := ""
var external := "" ## "ip:port" as seen from outside
var mapping_varies := false ## this router hands out a new port per visitor, so codes won't work

var _thread: Thread
var _port := 0
var _upnp: UPNP
var _stun: Array[Dictionary] = []


func status_text() -> String:
	match state:
		State.OPENED:
			return "The router opened the port by itself."
		State.NO_ROUTER:
			return "The router didn't answer the request to open a port."
		State.REFUSED:
			return "The router refused to open a port."
		State.DOUBLE:
			return "There's a second router or a shared address in the way."
	return "Asking the router to open a port..."


# --- What's my address? ------------------------------------------------------------------

## Asks from the same local port the game will use, so the answer is valid for the game.
func find_external_address(port: int, custom: Array[String] = [], budget := 2.2) -> String:
	external = ""
	mapping_varies = false
	_stun.clear()
	for item in await _ask_servers(port, custom, budget, false):
		_stun.append(item)
		if external == "":
			external = item.answer
		elif external != item.answer:
			mapping_varies = true
	return external


## The same question again, to keep a port open: [ip, port, packet], or empty.
func question() -> Array:
	if _stun.is_empty():
		return []
	return [_stun[0].ip, _stun[0].port, stun_request(_stun[0].id)]


func read_answer(data: PackedByteArray) -> String:
	return parse_stun(data, _stun[0].id) if not _stun.is_empty() else ""


## How many servers told us our address. With fewer than two we can't tell if it varies.
func answers() -> int:
	return _stun.size()


## The newer kind of internet address (IPv6), as "[address]:port". Many homes have one, and
## routers don't scramble it, so it often works where the old kind doesn't.
func find_six(port: int, custom: Array[String] = [], budget := 1.6) -> String:
	var own := ""
	for ip in IP.get_local_addresses():
		if is_public_six(ip):
			own = ip
			break
	if own == "":
		return ""
	for item in await _ask_servers(port, custom, budget, true):
		return item.answer
	return "[%s]:%d" % [own, port]


static func is_public_six(ip: String) -> bool:
	return ip.count(":") >= 2 and ip.is_valid_ip_address() and (ip.begins_with("2") or ip.begins_with("3")) and ip.get_slice(":", 0).length() == 4


func _ask_servers(port: int, custom: Array[String], budget: float, six: bool) -> Array[Dictionary]:
	var answers: Array[Dictionary] = []
	var socket := PacketPeerUDP.new()
	if socket.bind(port, "::" if six else "0.0.0.0") != OK:
		return answers
	var pending: Array[Dictionary] = []
	for entry in (custom if not custom.is_empty() else STUN_SERVERS):
		if not custom.is_empty() and entry.begins_with("[") != six:
			continue
		var host := entry.get_slice("]", 0).trim_prefix("[") if entry.begins_with("[") else entry.get_slice(":", 0)
		var item := {"port": int(entry.get_slice(":", entry.count(":"))), "ip": "", "query": -1, "sent": 0, "answer": "", "id": Crypto.new().generate_random_bytes(12)}
		if host.is_valid_ip_address():
			item.ip = host
		else:
			item.query = IP.resolve_hostname_queue_item(host, IP.TYPE_IPV6 if six else IP.TYPE_IPV4)
			if item.query == IP.RESOLVER_INVALID_ID:
				continue
		pending.append(item)
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < budget * 1000.0:
		var waiting := false
		for item in pending:
			if item.query != -1:
				var status := IP.get_resolve_item_status(item.query)
				if status == IP.RESOLVER_STATUS_DONE:
					item.ip = IP.get_resolve_item_address(item.query)
					IP.erase_resolve_item(item.query)
					item.query = -1
				elif status == IP.RESOLVER_STATUS_ERROR or status == IP.RESOLVER_STATUS_NONE:
					IP.erase_resolve_item(item.query)
					item.query = -1
			if item.ip != "" and item.answer == "" and Time.get_ticks_msec() - int(item.sent) > 350:
				item.sent = Time.get_ticks_msec()
				socket.set_dest_address(item.ip, item.port)
				socket.put_packet(stun_request(item.id))
			if item.answer == "" and (item.ip != "" or item.query != -1):
				waiting = true
		while socket.get_available_packet_count() > 0:
			var data := socket.get_packet()
			for item in pending:
				var found := parse_stun(data, item.id)
				if found != "":
					item.answer = found
		if not waiting:
			break
		if not is_inside_tree():
			break
		await get_tree().process_frame
	socket.close()
	for item in pending:
		if item.query != -1:
			IP.erase_resolve_item(item.query)
		if item.answer != "":
			answers.append(item)
	return answers


static func stun_request(id: PackedByteArray) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.put_u16(0x0001)
	b.put_u16(0)
	b.put_u32(STUN_MAGIC)
	b.put_data(id)
	return b.data_array


static func parse_stun(data: PackedByteArray, id: PackedByteArray) -> String:
	if data.size() < 20 or data.slice(8, 20) != id:
		return ""
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.data_array = data
	if b.get_u16() != 0x0101:
		return ""
	b.seek(20)
	while b.get_available_bytes() >= 4:
		var kind := b.get_u16()
		var length := b.get_u16()
		var at := b.get_position()
		if at + length > data.size():
			break
		if (kind == 0x0020 or kind == 0x0001) and length >= 8:
			b.get_u8()
			var family := b.get_u8()
			if family == 2 and length >= 20:
				var six_port := b.get_u16()
				var raw: PackedByteArray = b.get_data(16)[1]
				if kind == 0x0020:
					six_port ^= STUN_MAGIC >> 16
					var mask := PackedByteArray([0x21, 0x12, 0xA4, 0x42]) + id
					for i in 16:
						raw[i] ^= mask[i]
				var groups: PackedStringArray = []
				for i in 8:
					groups.append("%x" % (raw[i * 2] * 256 + raw[i * 2 + 1]))
				return "[%s]:%d" % [":".join(groups), six_port]
			if family == 1:
				var port := b.get_u16()
				var ip := b.get_u32()
				if kind == 0x0020:
					port ^= STUN_MAGIC >> 16
					ip ^= STUN_MAGIC
				return "%d.%d.%d.%d:%d" % [(ip >> 24) & 255, (ip >> 16) & 255, (ip >> 8) & 255, ip & 255, port]
		b.seek(at + length + (4 - length % 4) % 4)
	return ""


## For a server that knows its address already: whom to ask now and then, so the port stays open.
func learn_servers(custom: Array[String] = []) -> void:
	for entry in (custom if not custom.is_empty() else STUN_SERVERS):
		if entry.begins_with("["):
			continue
		var name_ := entry.get_slice(":", 0)
		var ip := name_
		if not name_.is_valid_ip_address():
			var query := IP.resolve_hostname_queue_item(name_, IP.TYPE_IPV4)
			if query == IP.RESOLVER_INVALID_ID:
				continue
			while IP.get_resolve_item_status(query) == IP.RESOLVER_STATUS_WAITING:
				await get_tree().create_timer(0.2).timeout
				if not is_inside_tree():
					return
			ip = IP.get_resolve_item_address(query)
			IP.erase_resolve_item(query)
		if ip != "":
			_stun.append({"ip": ip, "port": int(entry.get_slice(":", 1)), "id": Crypto.new().generate_random_bytes(12), "answer": external})


## Routers forget quiet connections. A tiny packet now and then keeps ours open.
func keep_alive(host: ENetConnection) -> void:
	for item in _stun:
		host.socket_send(item.ip, item.port, stun_request(item.id))


# --- Please open this port ------------------------------------------------------------------

func open_port(port: int) -> void:
	_port = port
	state = State.WORKING
	_thread = Thread.new()
	_thread.start(_ask_router.bind(UPNP.new()))


func _ask_router(u: UPNP) -> void:
	var result := State.NO_ROUTER
	var ip := ""
	if u.discover(2500, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() != null and u.get_gateway().is_valid_gateway():
		ip = u.query_external_address()
		var r := u.add_port_mapping(_port, _port, About.title(), "UDP", 28800)
		if r != UPNP.UPNP_RESULT_SUCCESS:
			# Some routers only accept openings without an expiry time.
			r = u.add_port_mapping(_port, _port, About.title(), "UDP", 0)
		result = State.OPENED if r == UPNP.UPNP_RESULT_SUCCESS else State.REFUSED
	_router_done.call_deferred(result, ip, u)


func _router_done(result: State, ip: String, u: UPNP) -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	_upnp = u
	gateway_ip = ip
	state = result
	if state == State.OPENED:
		var seen := external.get_slice(":", 0)
		if (seen != "" and ip != "" and seen != ip) or _is_private(ip):
			# The router opened up, but there's another box between it and the internet.
			state = State.DOUBLE
	finished.emit()


static func _is_private(ip: String) -> bool:
	if not ip.is_valid_ip_address() or ":" in ip:
		return false
	var a := int(ip.get_slice(".", 0))
	var b := int(ip.get_slice(".", 1))
	return a == 10 or a == 127 or (a == 192 and b == 168) or (a == 172 and b >= 16 and b <= 31) or (a == 100 and b >= 64 and b <= 127) or (a == 169 and b == 254)


func close_port() -> void:
	if _upnp != null and (state == State.OPENED or state == State.DOUBLE):
		_upnp.delete_port_mapping(_port, "UDP")
		state = State.IDLE


func _exit_tree() -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
