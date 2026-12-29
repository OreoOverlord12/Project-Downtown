class_name OpenListing
extends Node
## Makes a hosted game findable. Friends find it with its game code. A game that Quick Match has started is
## found by Quick Match too, and a custom one that's open to anyone is on the list, see MatchBrowser. Listens at PeerJS and at the message boards at the same time, so
## it doesn't matter if one of them is down.

const SLOTS := 12
const LETTERS := "ACDEFGHJKLMNPQRTUVWXY3479" ## nothing that looks like something else

var server: GameServer
var code := ""
var game_id := "" ## the same game found in two ways is still one game
var slot := 0

var _brokers: Array[Broker] = [] ## [for the code, for Quick Match or the list]
var _boards: Array[RelayPoint] = []
var _addresses: Array[String] = []
var _retry := {} ## meeting point -> when to try again
var _try := 1
var _answered := 0.0
var _cards := 0.0 ## the same for the list
var _reached := -1
var _me := Crypto.new().generate_random_bytes(8).hex_encode()
var _tell_until := 0 ## the same match may be running somewhere else too
var _tell_at := 0


static func new_code() -> String:
	var out := ""
	for b in Crypto.new().generate_random_bytes(5):
		out += LETTERS[b % LETTERS.length()]
	return out


## Is this something a host's screen could have shown as a game code?
static func is_code(text: String) -> bool:
	if text.length() != 5:
		return false
	for c in text.to_upper():
		if c not in LETTERS:
			return false
	return true


func setup(p_server: GameServer, p_code: String, p_game_id: String) -> void:
	server = p_server
	code = p_code
	game_id = p_game_id
	for i in (2 if server.opts.open_to_all or server.opts.listed else 1):
		var b := Broker.new()
		if server.opts.broker != "":
			b.address = server.opts.broker
		b.opened.connect(_on_opened.bind(i))
		b.id_taken.connect(_on_taken.bind(b, i))
		b.closed.connect(func() -> void: _retry[b] = Time.get_ticks_msec() + 8000)
		b.note.connect(func(type: String, from: String, data: Dictionary) -> void:
			if type == "OFFER" and from != "":
				var a := _answer(data, i == 0) if i == 0 or not server.opts.listed else _card()
				if not a.is_empty():
					b.send("ANSWER", from, a))
		_brokers.append(b)
		_begin(b)
	for address in RelayPoint.boards():
		var r := RelayPoint.new()
		r.opened.connect(func() -> void: server.say("Findable at %s." % r.name))
		r.closed.connect(func() -> void: _retry[r] = Time.get_ticks_msec() + 8000)
		r.note.connect(_on_board_note.bind(r))
		_boards.append(r)
		_addresses.append(address)
		_begin(r)
	if server.gen > 0:
		tell_others(240, 4000)


## If a host was only gone for a moment while the others went on without them, there are two
## matches now. They find each other here, and the smaller one gives up.
func tell_others(seconds: int, wait_ms := 0) -> void:
	var now := Time.get_ticks_msec()
	_tell_until = maxi(_tell_until, now + seconds * 1000)
	_tell_at = now + wait_ms


## More people win. If it's a tie, the match stays with the earlier host.
static func is_the_real_one(people: int, gen: int, other_people: int, other_gen: int) -> bool:
	return people > other_people if people != other_people else gen < other_gen


func _tell_now() -> void:
	for r in _boards:
		r.send(RelayPoint.code_topic(code), {"t": "same", "from": _me, "game": game_id, "gen": server.gen, "people": server.people_here(), "strict": server.is_strict()})


func _on_same(data: Dictionary) -> void:
	if str(data.get("game", "")) != game_id or str(data.get("from", "")) == _me:
		return
	if server.is_strict() and Wire.yes(data, "strict"):
		return # we can't reach each other anyway
	var people := clampi(Wire.whole(data, "people"), 0, 64)
	var their_gen := clampi(Wire.whole(data, "gen"), 0, 255)
	var ours := server.people_here()
	var we_win := _me < str(data.get("from", "")) if ours == people and their_gen == server.gen else is_the_real_one(ours, server.gen, people, their_gen)
	if we_win:
		var now := Time.get_ticks_msec()
		tell_others(20, clampi(_tell_at - now, 0, 700))
	else:
		server.others_went_on()


func _begin(p: RefCounted) -> void:
	_retry.erase(p)
	if p is Broker:
		(p as Broker).open(Broker.code_name(code) if _brokers.find(p) <= 0 else (Broker.list_name(_try) if server.opts.listed else Broker.lobby_name(_try)))
	else:
		var topics: Array[String] = [RelayPoint.code_topic(code)]
		if server.opts.open_to_all:
			topics.append(RelayPoint.open_topic())
		if server.opts.listed:
			topics.append(RelayPoint.list_topic())
		(p as RelayPoint).open(_addresses[_boards.find(p)], topics)


func _on_opened(i: int) -> void:
	if i == 0:
		server.say("Findable at PeerJS.")
	else:
		slot = _try
		server.say("%s at PeerJS (place %d)." % ["On the list" if server.opts.listed else "Open to Quick Match", slot])


func _on_taken(b: Broker, i: int) -> void:
	var wait := 8000
	if i > 0:
		_try += 1
		wait = 50
		if _try > SLOTS:
			_try = 1
			wait = 20000
	if server.gen > 0 and i == 0:
		wait = 2500 # the old host still has the name for a moment
	_retry[b] = Time.get_ticks_msec() + wait


func reached() -> int:
	var n := 0
	for r in _boards:
		n += int(r.is_open)
	return n + int(_brokers[0].is_open) if not _brokers.is_empty() else n


func _process(dt: float) -> void:
	_answered = maxf(0.0, _answered - dt * 5.0)
	_cards = maxf(0.0, _cards - dt * 12.0)
	var now := Time.get_ticks_msec()
	for b in _brokers:
		b.poll()
	for r in _boards:
		r.poll()
	for p: RefCounted in _retry.keys():
		if now >= int(_retry[p]):
			_begin(p)
	if reached() != _reached:
		_reached = reached()
		server.meeting_changed()
	if now < _tell_until and now >= _tell_at:
		_tell_at = now + 6000
		_tell_now()


func _on_board_note(topic: String, data: Dictionary, r: RelayPoint) -> void:
	var from := str(data.get("from", ""))
	if str(data.get("t", "")) == "same" and topic == RelayPoint.code_topic(code):
		_on_same(data)
		return
	if server.opts.listed and topic == RelayPoint.list_topic():
		if str(data.get("t", "")) == "list" and from.length() == 16 and from.is_valid_hex_number():
			var card := _card()
			if not card.is_empty():
				card["t"] = "card"
				r.send(RelayPoint.reply_topic(from), card)
		return
	if str(data.get("t", "")) != "ask" or from.length() != 16 or not from.is_valid_hex_number():
		return
	var a := _answer(data, topic == RelayPoint.code_topic(code))
	if not a.is_empty():
		a["t"] = "answer"
		r.send(RelayPoint.reply_topic(from), a)


## What the list says about this match. No address: whoever wants in asks again with the code.
func _card() -> Dictionary:
	_cards += 1.0
	if _cards > 60.0:
		return {}
	return {"game": game_id, "gen": server.gen, "name": server.opts.server_name, "place": server.opts.map_path, "people": server.people_here(), "seats": server.seats(), "code": code}


func _answer(data: Dictionary, by_code: bool) -> Dictionary:
	_answered += 1.0
	if _answered > 40.0:
		return {} # somebody is flooding us
	var party := clampi(Wire.whole(data, "party"), 1, GameConst.SQUAD_SIZE)
	var free := server.seats() - server.human_count() - server.missing() - server.held_seats(Wire.whole(data, "squad"))
	var full := free < party and (party > 1 or not server.has_empty_seats())
	var same: bool = Wire.whole(data, "version") == GameConst.NET_VERSION and Wire.whole(data, "map") == MapList.check()
	if same and not full:
		for key: String in ["address", "six"]:
			var theirs := QuickMatch.clean_address(data.get(key, ""), false)
			if theirs != "":
				server.let_in(theirs, 30)
		var spot := QuickMatch.clean_address(data.get("address", ""), false)
		var opened := server.router.state == RouterHelper.State.OPENED
		if spot == "":
			pass
		elif server.router.mapping_varies and not opened:
			if not Wire.yes(data, "varies"): # with two strict routers there's no way
				server.open_doors(spot, 40)
		elif Wire.yes(data, "strict"):
			# If our router opened the port, they'll most likely just walk in.
			server.knock_for(spot, 40, 3.0 if opened else 0.0)
	return {
		"ok": same and not full,
		"why": "" if same and not full else ("full" if same else "version"),
		"game": game_id,
		"gen": server.gen,
		"address": server.join_address(),
		"six": server.external_six,
		"local": server.local_addresses(),
		"people": server.people_here(),
		"seats": server.seats(),
		"varies": server.is_strict(),
		"by_code": by_code,
		"place": server.opts.map_path,
	}


func _exit_tree() -> void:
	for b in _brokers:
		b.close()
	for r in _boards:
		r.close()
