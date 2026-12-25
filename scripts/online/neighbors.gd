class_name Neighbors
extends Node
## Keeps in touch with everybody else in the match, directly from game to game. Three reasons:
##   - it shows how good the connection between any two players is, so the best one can be the
##     next host
##   - the way through everybody's router to the next host is open before it's needed
##   - when the host goes quiet, we can ask each other if it's really gone or if it's just us
## All of it is one tiny packet per second for each player.

signal changed ## we know our own address now, or it is a different one

const HELLO: Array[int] = [0x0F, 0xFB] ## a server ignores packets that start like this
const SIZE := 17
const EVERY_MS := 1000
const HURRY_MS := 200
const REMEMBER := 30 ## pings, for the averages
const PATIENCE_MS := 1500 ## a ping without an answer after this long is lost
const REFRESH_MS := 20000 ## routers forget quiet ports
const MOST_WAYS := 8
const SPEED_RUNS := 8 ## the best of so many counts, because this PC is busy with the match too

enum Kind { PING, PONG }

## What a game tells the others about how to reach it.
class Card:
	var id := 0
	var seen := "" ## how the internet sees our port, "ip:port"
	var six := "" ## the same for the newer kind of address
	var home: Array[String] = [] ## addresses at home, for people in the same house
	var varies := false ## our router is a strict one, see ManyDoors
	var strict := false ## the same, or we couldn't find out

	func put(b: StreamPeerBuffer, with_home := true) -> void:
		Wire.put_text(b, seen)
		Wire.put_text(b, six)
		b.put_u8((1 if varies else 0) | (2 if strict else 0) | ((home.size() if with_home else 0) << 2))
		if with_home:
			for h in home:
				Wire.put_text(b, h)

	## Checks everything, because it comes from strangers.
	func read(b: StreamPeerBuffer) -> void:
		seen = QuickMatch.clean_address(Wire.get_text(b), false)
		six = QuickMatch.clean_address(Wire.get_text(b), false)
		if six != "" and not six.begins_with("["):
			six = ""
		if seen.begins_with("["):
			seen = ""
		var flags := b.get_u8()
		varies = (flags & 1) != 0
		strict = (flags & 2) != 0
		home.clear()
		for i in flags >> 2:
			if b.get_available_bytes() < 2:
				break
			var h := QuickMatch.clean_address(Wire.get_text(b), true)
			if h != "" and home.size() < 3:
				home.append(h)

class Neighbor:
	var card: Card
	var ways: Array[Array] = [] ## [ip, port]
	var good := -1 ## the way that works
	var number := 0 ## of the next ping
	var since := 0 ## the first ping after the way opened
	var sent := PackedInt64Array()
	var took := PackedInt32Array() ## microseconds, or -1 while there's no answer
	var next_at := 0
	var answered_at := -100000 ## when they last answered us
	var silent := 255 ## tenths of a second since they heard the host, as they last said
	var silent_at := -100000

	func _init() -> void:
		sent.resize(REMEMBER)
		took.resize(REMEMBER)
		took.fill(-1)

	## The usual time there and back in ms, or -1 if we can't reach them.
	func ping(now: int) -> float:
		if now - answered_at > 6000:
			return -1.0
		var list: Array[int] = []
		for t in took:
			if t >= 0:
				list.append(t)
		if list.is_empty():
			return -1.0
		list.sort()
		return list[list.size() / 2] / 1000.0

	## How many pings out of 100 got lost.
	func loss(now: int) -> float:
		var asked := 0
		var lost := 0
		for k in mini((number - since) & 0x7FFF, REMEMBER):
			var i := ((number - 1 - k) & 0x7FFF) % REMEMBER
			if now - sent[i] > PATIENCE_MS or took[i] >= 0:
				asked += 1
				lost += int(took[i] < 0)
		return 100.0 * lost / asked if asked > 0 else 0.0

var me := Card.new()
var local_port := 0 ## a host that takes over uses this very port, because the routers know it
var six_port := 0
var ready_to_go := false ## we know our own address, as far as that's possible
var hurry := false ## something's up with the host: ask more often
var speed := 0.0 ## how long this PC takes for a standard piece of work, in ms (0 = don't know yet)
var people: Dictionary[int, Neighbor] = {}
var gen := 0

var _key := PackedByteArray()
var _four: PacketPeerUDP
var _six: PacketPeerUDP
var _helper: RouterHelper
var _refresh_at := 0
var _silent := 0
var _closed := false
var _task := -1
var _took := 0.0
var _runs := 0
var _run_at := 0
var _told_speed := 0.0


## Finds out our own address, and then listens.
func start(stun: Array[String]) -> void:
	local_port = _free_port(31000, 45000)
	six_port = _free_port(45001, 59000)
	_helper = RouterHelper.new()
	add_child(_helper)
	var second := RouterHelper.new()
	add_child(second)
	var other := func() -> void: me.six = await second.find_six(six_port, stun, 1.5)
	other.call()
	me.seen = await _helper.find_external_address(local_port, stun, 1.6)
	if _closed or not is_inside_tree():
		return
	me.varies = _helper.mapping_varies
	me.strict = me.varies or _helper.answers() < 2
	for ip in IP.get_local_addresses():
		if ip.count(".") == 3 and RouterHelper._is_private(ip) and not ip.begins_with("127.") and not ip.begins_with("169.254.") and not ip.begins_with("172.17.") and me.home.size() < 3:
			me.home.append("%s:%d" % [ip, local_port])
	_four = PacketPeerUDP.new()
	if _four.bind(local_port, "0.0.0.0", 16384) != OK:
		_four = null
	if me.six != "":
		_six = PacketPeerUDP.new()
		if _six.bind(six_port, "::", 16384) != OK:
			_six = null
			me.six = ""
	_refresh_at = Time.get_ticks_msec() + REFRESH_MS
	ready_to_go = true
	_told_speed = speed
	changed.emit()


static func _free_port(from: int, to: int) -> int:
	for i in 20:
		var port := randi_range(from, to)
		var u := PacketPeerUDP.new()
		var free := u.bind(port, "0.0.0.0") == OK
		u.close()
		if free:
			return port
	return randi_range(from, to)


## A bit of the kind of work a host does all the time. Runs next to the game.
func _work() -> void:
	var began := Time.get_ticks_usec()
	var sum := Vector3.ZERO
	var list: Array[Vector3] = []
	var book := {}
	for i in 6000:
		var v := Vector3(i * 0.37, i % 7, i * 0.11)
		sum = sum.lerp(v, 0.1) + v.normalized()
		if i % 8 == 0:
			list.append(sum)
		book[i % 64] = sum.x
		if sum.distance_to(v) < 1.0:
			sum += Vector3.ONE
	_took = (Time.get_ticks_usec() - began) / 1000.0


## Measures how fast this PC is, a few times over the first seconds.
func _measure_speed(now: int) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_runs += 1
		_run_at = now + 600
		speed = _took if speed <= 0.0 else minf(speed, _took)
		if _runs == SPEED_RUNS:
			NetLog.add("Speed test of this PC: %.1f ms with %d cores. It can take over as host%s" % [speed, OS.get_processor_count(), "" if speed <= Heirs.SLOW_PC and OS.get_processor_count() > Heirs.FEW_CORES else ", but only if nobody else can"])
		if ready_to_go and (_told_speed <= 0.0 or speed < _told_speed * 0.8):
			_told_speed = speed
			changed.emit()
	elif _runs < SPEED_RUNS and now >= _run_at:
		_task = WorkerThreadPool.add_task(_work)


## Lets go of the ports, so that the next connection can use them.
func close() -> void:
	_closed = true
	if _four != null:
		_four.close()
		_four = null
	if _six != null:
		_six.close()
		_six = null


func _exit_tree() -> void:
	close()
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


# --- Who's there -------------------------------------------------------------------------


## The host says who is in the match and how to reach them.
func meet(cards: Array[Card], key: PackedByteArray, p_gen: int) -> void:
	_key = key
	gen = p_gen
	var seen := {}
	for c in cards:
		seen[c.id] = true
		if c.id == me.id:
			continue
		var n: Neighbor = people.get(c.id)
		if n != null and n.card.seen == c.seen and n.card.six == c.six and n.card.home == c.home:
			n.card = c
			continue
		n = Neighbor.new()
		n.card = c
		for spot in ways_to(c):
			n.ways.append(GameClient.split_address(spot))
		people[c.id] = n
	for id: int in people.keys():
		if not seen.has(id):
			people.erase(id)


## All addresses that might lead to somebody, the most direct one first.
func ways_to(c: Card) -> Array[String]:
	var out: Array[String] = []
	out.append_array(c.home) # only those in the same house get to see these
	if c.six != "" and me.six != "":
		out.append(c.six)
	if c.seen != "":
		out.append(c.seen)
	return out


## What the host gets to know about our connections: [who, ping or -1, loss in percent].
func results() -> Array[Array]:
	var now := Time.get_ticks_msec()
	var out: Array[Array] = []
	for id: int in people:
		var n := people[id]
		if n.number >= 4:
			out.append([id, n.ping(now), n.loss(now)])
	return out


func reaches(id: int) -> bool:
	return people.has(id) and people[id].ping(Time.get_ticks_msec()) >= 0.0


## Did we have contact, and is it gone now?
func has_lost(id: int) -> bool:
	if not people.has(id):
		return false
	var n := people[id]
	return n.answered_at > 0 and Time.get_ticks_msec() - n.answered_at > 2500


enum Host { UNKNOWN, FINE, GONE }

## What the others say about the host: UNKNOWN if nobody answers us.
func ask_about_host() -> Host:
	var now := Time.get_ticks_msec()
	var asked := 0
	var patient := 0
	for n: Neighbor in people.values():
		if now - n.silent_at < 900:
			asked += 1
			if n.silent < 12:
				return Host.FINE
			if n.silent < 25:
				patient += 1 # not sure yet
	if asked == 0 or patient > 0:
		return Host.UNKNOWN
	return Host.GONE


## Is there anybody besides the host who could tell us something?
func has_company(host: int) -> bool:
	var now := Time.get_ticks_msec()
	return people.values().any(func(n: Neighbor) -> bool: return n.card.id != host and now - n.answered_at < 30000)


## How long we haven't heard the host, in seconds. Goes along with every packet.
func note_silence(seconds: float) -> void:
	_silent = clampi(roundi(seconds * 10.0), 0, 255)
	hurry = seconds > 1.0


# --- Talking -----------------------------------------------------------------------------


func _process(_dt: float) -> void:
	if _closed:
		return
	var now := Time.get_ticks_msec()
	_measure_speed(now)
	if not ready_to_go:
		return
	_listen(_four, now)
	_listen(_six, now)
	if _key.size() == 8:
		for n: Neighbor in people.values():
			if now >= n.next_at:
				# With a full match, talk a little less to each.
				n.next_at = now + (HURRY_MS if hurry else (EVERY_MS if people.size() < 8 else EVERY_MS * 3 / 2)) + randi_range(-20, 20)
				_ping(n, now)
	if now >= _refresh_at:
		_refresh_at = now + REFRESH_MS
		var ask := _helper.question()
		if _four != null and not ask.is_empty():
			_four.set_dest_address(ask[0], ask[1])
			_four.put_packet(ask[2])


func _ping(n: Neighbor, now: int) -> void:
	var slot := n.number % REMEMBER
	n.sent[slot] = now
	n.took[slot] = -1
	var b := _packet(Kind.PING, n.card.id, n.number)
	b.append_array([0, 0, 0, 0]) # room for the exact time
	b.encode_u32(SIZE, Time.get_ticks_usec() & 0xFFFFFFFF)
	n.number = (n.number + 1) & 0x7FFF
	if n.good >= 0 and now - n.answered_at < 4000 and n.number % 10 != 0:
		_send(n.ways[n.good], b)
	else:
		for w in n.ways:
			_send(w, b)


func _packet(kind: Kind, to: int, number: int) -> PackedByteArray:
	var b := PackedByteArray(HELLO)
	b.append_array(_key)
	b.append_array([kind, me.id, to, number & 255, (number >> 8) & 255, _silent, gen & 255])
	return b


func _send(way: Array, b: PackedByteArray) -> void:
	var u := _six if ":" in String(way[0]) else _four
	if u != null and u.set_dest_address(way[0], way[1]) == OK:
		u.put_packet(b)


func _listen(u: PacketPeerUDP, now: int) -> void:
	if u == null:
		return
	for i in 200: # never more than this at once, whoever sends it
		if u.get_available_packet_count() == 0:
			return
		var b := u.get_packet()
		if b.size() < SIZE or b[0] != HELLO[0] or b[1] != HELLO[1]:
			if u == _four:
				_on_address(b)
			continue
		if _key.size() != 8 or b.slice(2, 10) != _key or b[12] != me.id or b[16] != (gen & 255) or not people.has(b[11]):
			continue
		var n := people[b[11]]
		n.silent = b[15]
		n.silent_at = now
		var number := b[13] | (b[14] << 8)
		if b[10] == Kind.PING:
			var answer := _packet(Kind.PONG, b[11], number)
			answer.append_array(b.slice(SIZE, SIZE + 4))
			var from := [u.get_packet_ip(), u.get_packet_port()]
			_send(from, answer)
			_learn(n, from)
		elif b.size() >= SIZE + 4:
			if now - n.answered_at > 8000:
				n.took.fill(-1) # the way has only just opened; what got lost before that doesn't count
				n.number = (number + 1) & 0x7FFF
				n.since = number
			n.answered_at = now
			n.good = _learn(n, [u.get_packet_ip(), u.get_packet_port()])
			var slot := number % REMEMBER
			var age := (Time.get_ticks_usec() - b.decode_u32(SIZE)) & 0xFFFFFFFF
			if ((n.number - 1 - number) & 0x7FFF) < REMEMBER and n.took[slot] < 0 and age < 5000000:
				n.took[slot] = age


## Somebody with a strict router may knock from another number than the one we know.
func _learn(n: Neighbor, from: Array) -> int:
	for i in n.ways.size():
		if n.ways[i][1] == from[1] and _same_ip(n.ways[i][0], from[0]):
			return i
	if n.ways.size() < MOST_WAYS:
		n.ways.append(from)
		return n.ways.size() - 1
	return n.good


static func _same_ip(a: String, b: String) -> bool:
	return a == b or (":" in a and ":" in b and IP.resolve_hostname(a) == IP.resolve_hostname(b))


## The answer to our regular question what our address is. It keeps the port open, and tells us
## when the router starts to use another one.
func _on_address(b: PackedByteArray) -> void:
	var seen := _helper.read_answer(b)
	if seen != "" and seen != me.seen:
		me.seen = seen
		changed.emit()
