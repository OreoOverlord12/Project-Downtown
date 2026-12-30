class_name MatchBrowser
extends Node
## The list of matches that anyone may join, for the Custom Match page. Asks at PeerJS and at the message
## boards every few seconds. Only names, maps and game codes come back: the way in is found with the code.

signal changed

const EVERY_MS := 5000
const GONE_MS := 17000
const MOST := 60

class Listed:
	var game := ""
	var gen := 0
	var name := ""
	var map := "" ## its path
	var people := 0
	var seats := 0
	var code := ""
	var seen_at := 0

var _id := Crypto.new().generate_random_bytes(8).hex_encode()
var _broker := Broker.new()
var _boards: Array[RelayPoint] = []
var _addresses: Array[String] = []
var _again := {} ## meeting point -> when to try it again
var _ask_at := {} ## meeting point -> when to ask there next
var _games: Dictionary[String, Listed] = {}
var _began := Time.get_ticks_msec()


func start(broker_address := "") -> void:
	if broker_address != "":
		_broker.address = broker_address
	_broker.opened.connect(func() -> void: changed.emit())
	_broker.closed.connect(func() -> void: _again[_broker] = Time.get_ticks_msec() + 8000)
	_broker.id_taken.connect(func() -> void: _again[_broker] = Time.get_ticks_msec() + 500)
	_broker.note.connect(func(type: String, _from: String, data: Dictionary) -> void:
		if type == "ANSWER":
			_on_card(data))
	_broker.open(Broker.random_name())
	for address in RelayPoint.boards():
		var r := RelayPoint.new()
		r.opened.connect(func() -> void: changed.emit())
		r.closed.connect(func() -> void: _again[r] = Time.get_ticks_msec() + 8000)
		r.note.connect(func(topic: String, data: Dictionary) -> void:
			if topic == RelayPoint.reply_topic(_id) and str(data.get("t", "")) == "card":
				_on_card(data))
		_boards.append(r)
		_addresses.append(address)
		_open(r)


func _open(p: RefCounted) -> void:
	_again.erase(p)
	_ask_at.erase(p)
	if p == _broker:
		_broker.open(Broker.random_name())
	else:
		var topics: Array[String] = [RelayPoint.reply_topic(_id)]
		(p as RelayPoint).open(_addresses[_boards.find(p)], topics)


## At least one of the places where matches are listed answers.
func reached() -> bool:
	return _broker.is_open or _boards.any(func(r: RelayPoint) -> bool: return r.is_open)


## There was enough time to find something.
func settled() -> bool:
	return Time.get_ticks_msec() - _began > (4000 if reached() else 9000)


## The fullest first, and those without room last.
func games() -> Array[Listed]:
	var out: Array[Listed] = []
	out.assign(_games.values())
	out.sort_custom(func(a: Listed, b: Listed) -> bool:
		if (a.people < a.seats) != (b.people < b.seats):
			return a.people < a.seats
		return a.people > b.people if a.people != b.people else a.game < b.game)
	return out


func _process(_dt: float) -> void:
	_broker.poll()
	for r in _boards:
		r.poll()
	var now := Time.get_ticks_msec()
	for p: RefCounted in _again.keys():
		if now >= int(_again[p]):
			_open(p)
	if _broker.is_open and now >= int(_ask_at.get(_broker, 0)):
		_ask_at[_broker] = now + EVERY_MS
		for slot in range(1, OpenListing.SLOTS + 1):
			_broker.send("OFFER", Broker.list_name(slot), {"list": true})
	for r in _boards:
		if r.is_open and now >= int(_ask_at.get(r, 0)):
			_ask_at[r] = now + EVERY_MS
			r.send(RelayPoint.list_topic(), {"t": "list", "from": _id})
	for key: String in _games.keys():
		if now - _games[key].seen_at > GONE_MS:
			_games.erase(key)
			changed.emit()


func _on_card(data: Dictionary) -> void:
	var game := str(data.get("game", "")).left(32)
	var code := str(data.get("code", "")).left(5)
	var place := str(data.get("place", "")).left(80)
	if game == "" or not OpenListing.is_code(code) or not MapList.has(place):
		return
	if not _games.has(game) and _games.size() >= MOST:
		return
	var l := Listed.new()
	l.game = game
	l.gen = clampi(Wire.whole(data, "gen"), 0, 255)
	l.name = Wire.clean_name(str(data.get("name", "")).left(40))
	l.map = place
	l.people = clampi(Wire.whole(data, "people"), 0, 64)
	l.seats = clampi(Wire.whole(data, "seats"), 1, 64)
	l.code = code
	l.seen_at = Time.get_ticks_msec()
	var old: Listed = _games.get(game)
	if old != null and old.gen > l.gen:
		return # it has moved to another host, and the old one doesn't know yet
	_games[game] = l
	if old == null or [old.name, old.map, old.people, old.seats] != [l.name, l.map, l.people, l.seats]:
		changed.emit()


func _exit_tree() -> void:
	_broker.close()
	for r in _boards:
		r.close()
