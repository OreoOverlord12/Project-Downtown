class_name Caller
extends RefCounted
## Calls a host over every way that might work, all at the same time. Whichever line gets picked
## up first is the one to keep: "host", "peer" and "address" are set then.

## How to get past a strict router, see ManyDoors: open many doors if it's ours, knock on many
## numbers if it's the host's.
enum Past { NOTHING, OPEN, KNOCK }

class Line:
	var host: ENetConnection
	var peer: ENetPacketPeer
	var address := ""
	var port := 0
	var from := 0 ## our own port, 0 = any
	var at := 0 ## when we called
	var frame := 0

var past := Past.NOTHING
var local_port := 0 ## the port to call from, because hosts open their router for it
var six_port := 0 ## the same for the newer kind of address
var again_ms := 2400 ## how long one try gets
var doors_after_ms := 700 ## most of the time we just walk in, so wait this long before opening many doors
var tried_doors := false ## a strict router was in the way: this takes longer

# The line that was picked up
var host: ENetConnection
var peer: ENetPacketPeer
var address := ""

var _ways: Array[String] = []
var _lines: Array[Line] = []
var _public: Array = [] ## the host's internet address: [ip, port]
var _many: ManyDoors
var _knocker: PacketPeerUDP
var _guesses := PackedInt32Array()
var _number := 0
var _again_at := 0
var _began_at := 0


## Starts calling. Every way is "ip:port", or "[ip]:port" for the newer kind.
func begin(ways: Array[String]) -> void:
	_ways = ways.duplicate()
	_began_at = Time.get_ticks_msec()
	for w in _ways:
		var parts := GameClient.split_address(w)
		if ":" not in String(parts[0]) and not GameClient.is_local_address(parts[0]):
			_public = parts
			if past == Past.KNOCK:
				continue # they answer at another number for everybody, so that one is no use
		_open_line(w)
	if _public.is_empty():
		past = Past.NOTHING
	tried_doors = past != Past.NOTHING


func add_way(spot: String) -> void:
	if spot not in _ways:
		_ways.append(spot)
		NetLog.add("Also trying %s" % spot)
		_open_line(spot)


func is_calling() -> bool:
	return past != Past.NOTHING or not _lines.is_empty()


## None of the addresses is one that we can even try.
func is_hopeless() -> bool:
	return past == Past.NOTHING and _lines.all(func(l: Line) -> bool: return l.host == null)


## Call this often. True when somebody picked up.
func step() -> bool:
	var now := Time.get_ticks_msec()
	if past != Past.NOTHING:
		_find_door(now)
	for l in _lines:
		if l.host != null and l.host.service(0)[0] == ENetConnection.EVENT_CONNECT:
			host = l.host
			peer = l.peer
			address = l.address
			l.host = null
			_hang_up()
			NetLog.add("The host answered at %s after %.1f s" % [address, (now - _began_at) / 1000.0])
			return true
		# Count pictures too: a PC that is busy loading may need a while just to listen.
		if now - l.at > (mini(again_ms, 900) if GameClient.is_local_address(l.address) else again_ms) and Engine.get_process_frames() - l.frame > 4:
			_dial(l)
	return false


## Keeps a line that we don't talk on yet from being cut. False when it was cut anyway.
func keep() -> bool:
	while host != null:
		var event := host.service(0)
		if event[0] == ENetConnection.EVENT_DISCONNECT:
			host.destroy()
			host = null
			peer = null
			return false
		if event[0] == ENetConnection.EVENT_NONE or event[0] == ENetConnection.EVENT_ERROR:
			return true
	return false


func close() -> void:
	_hang_up()
	if host != null:
		if peer != null and peer.is_active():
			peer.peer_disconnect_now()
			host.flush()
		host.destroy()
	host = null
	peer = null


## Gives up all lines that nobody has picked up.
func _hang_up() -> void:
	if _many != null:
		_many.close()
		_many = null
	if _knocker != null:
		_knocker.close()
		_knocker = null
	for l in _lines:
		if l.host != null:
			l.host.destroy()
	_lines.clear()


func _open_line(spot: String, from := 0) -> void:
	var l := Line.new()
	var parts := GameClient.split_address(spot)
	l.address = parts[0]
	l.port = parts[1]
	if from > 0:
		l.from = from
	elif ":" in l.address:
		l.from = six_port
	elif not GameClient.is_local_address(l.address):
		l.from = local_port
	_lines.append(l)
	_dial(l)


## One attempt over one way in. Every attempt gets a brand new connection: throwing away only
## the unanswered call and keeping the rest can crash the engine (Godot 4.8).
func _dial(l: Line) -> void:
	if l.host != null:
		l.host.destroy()
	l.at = Time.get_ticks_msec()
	l.frame = Engine.get_process_frames()
	l.host = ENetConnection.new()
	l.peer = null
	var bind := "*" if ":" in l.address else "0.0.0.0"
	var err := ERR_CANT_CREATE
	if l.from > 0:
		err = l.host.create_host_bound(bind, l.from, 1, GameConst.CHANNELS)
	if err != OK:
		err = l.host.create_host_bound(bind, 0, 1, GameConst.CHANNELS)
	if err == OK:
		l.peer = l.host.connect_to_host(l.address, l.port, GameConst.CHANNELS, GameConst.PROTOCOL_VERSION)
	if l.peer == null:
		l.host = null


## Our part of getting past a strict router. The host does the other half at the same time.
func _find_door(now: int) -> void:
	if past == Past.OPEN:
		if _many == null:
			if now - _began_at > doors_after_ms and now >= _again_at:
				_many = ManyDoors.new()
				_many.open(_public[0], _public[1])
				NetLog.add("My router is strict, so I'm opening %d doors" % _many.count())
			return
		var door := _many.poll()
		if door > 0:
			NetLog.add("The host found one of my doors after %.1f s" % ((now - _began_at) / 1000.0))
			_many.close()
			_many = null
			_again_at = now + 8000 # if that one doesn't work after all
			_open_line("%s:%d" % _public, door)
	elif past == Past.KNOCK:
		if _knocker == null:
			_knocker = PacketPeerUDP.new()
			_knocker.bind(local_port, "0.0.0.0")
			_guesses = ManyDoors.guesses(_public[1])
			NetLog.add("The host's router is strict, so I'm knocking on %d doors" % _guesses.size())
		for i in 6:
			_knocker.set_dest_address(_public[0], _guesses[_number])
			_knocker.put_packet(ManyDoors.knock())
			_number += 1
			if _number >= _guesses.size(): # no luck with these, so take others
				_guesses = ManyDoors.guesses(_public[1])
				_number = 0
		while _knocker.get_available_packet_count() > 0:
			var data := _knocker.get_packet()
			if data == ManyDoors.knock(ManyDoors.THIS_ONE) and _knocker.get_packet_ip() == _public[0]:
				var door := _knocker.get_packet_port()
				NetLog.add("The host told me which door after %.1f s" % ((now - _began_at) / 1000.0))
				_knocker.close()
				_knocker = null
				past = Past.NOTHING
				_open_line("%s:%d" % [_public[0], door], local_port)
				return
