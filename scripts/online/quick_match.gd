class_name QuickMatch
extends Node
## Finds a game: any open one (Quick Match), or the one with a certain game code. Asks on the
## home network, at PeerJS and at the message boards, all at the same time.
##
## When several people press Quick Match at the same moment, only one of them should host.
## So before hosting, a game says so everywhere, and the others wait for it to start.

signal finished(games: Array[Dictionary], reached: bool)

const WAIT_MS := 2800 ## how long a meeting point gets to answer
const LONGEST_MS := 8000 ## how long to wait for meeting points that don't even connect
const ENOUGH_MS := 700 ## once somebody has answered, how long to wait for others
const PATIENCE_MS := 16000 ## how long to wait for somebody else's game to start
const HOME_MS := 1800
const CODE_MS := 13000 ## how long to look for a game code

var code := "" ## the game code to look for, or empty for any open game
var maps: Array[String] = [] ## paths of the maps they want to play
var squad := 0 ## see Squad.tag()
var party := 1 ## how many of us need a place
var would_host := "" ## and of the map we would host on, if there is no game
var refusal := "" ## why a game that answered said no: "full" or "version"
var local_port := 0 ## the port the game must join from, because hosts open their router for it
var six_port := 0
var seen_as := "" ## how the internet sees that port
var seen_six := ""
var varies := false ## our router is a strict one, see ManyDoors
var strict := false ## the same, or we could not find out

var _id := Crypto.new().generate_random_bytes(8).hex_encode()
var _broker := Broker.new()
var _claim := Broker.new()
var _boards: Array[RelayPoint] = []
var _claim_slot := 0
var _answers := {}
var _asked := {} ## meeting point -> when we last asked there
var _failed := {}
var _know_address := false
var _soon := false
var _starting_at := 0
var _enough_at := 0
var _again_at := 0
var _began := 0
var _round_at := 0
var _done := false
var _holding := false


func start(broker_address := "", stun: Array[String] = []) -> void:
	_began = Time.get_ticks_msec()
	_round_at = _began
	NetLog.add("Looking for %s" % ("the game with that code" if code != "" else "an open game"))
	if broker_address != "":
		_broker.address = broker_address
		_claim.address = broker_address
	_broker.opened.connect(func() -> void: _on_reached(_broker, "PeerJS"))
	_broker.closed.connect(func() -> void: _on_lost(_broker, "PeerJS"))
	_broker.id_taken.connect(func() -> void: _on_lost(_broker, "PeerJS"))
	_broker.note.connect(func(type: String, _from: String, data: Dictionary) -> void:
		if type == "ANSWER":
			_on_answer(data, "PeerJS"))
	_claim.opened.connect(_hold.bind("PeerJS"))
	_claim.id_taken.connect(func() -> void: _again_at = Time.get_ticks_msec() + 300)
	_claim.closed.connect(func() -> void:
		if not _done and not _holding:
			_hold("nowhere"))
	_claim.note.connect(func(type: String, from: String, _data: Dictionary) -> void:
		if type == "OFFER":
			_claim.send("ANSWER", from, _soon_note()))
	_broker.open(Broker.random_name())
	for address in RelayPoint.boards():
		var r := RelayPoint.new()
		r.opened.connect(func() -> void: _on_reached(r, r.name))
		r.closed.connect(func() -> void: _on_lost(r, r.name))
		r.note.connect(_on_board_note.bind(r))
		_boards.append(r)
		var topics: Array[String] = [RelayPoint.reply_topic(_id)]
		if code == "":
			topics.append(RelayPoint.open_topic())
		r.open(address, topics)
	var lan := LanFinder.new()
	lan.code = code
	lan.found.connect(_on_lan)
	add_child(lan)
	local_port = randi_range(31000, 45000)
	six_port = randi_range(45001, 59000)
	var a := RouterHelper.new()
	add_child(a)
	var b := RouterHelper.new()
	add_child(b)
	var other := func() -> void: seen_six = await b.find_six(six_port, stun, 1.5)
	other.call()
	seen_as = await a.find_external_address(local_port, stun, 1.6)
	varies = a.mapping_varies
	strict = varies or a.answers() < 2
	if not _done:
		_know_address = true
		NetLog.add("My address: %s%s. Newer kind: %s" % [seen_as if seen_as != "" else "not found", " (changes per visitor)" if varies else (" (not sure)" if strict else ""), seen_six if seen_six != "" else "none"])


func stop() -> void:
	_done = true
	_holding = false
	_broker.close()
	_claim.close()
	for r in _boards:
		r.close()


func reached() -> bool:
	return _broker.is_open or _boards.any(func(r: RelayPoint) -> bool: return r.is_open)


func _on_reached(p: RefCounted, title: String) -> void:
	NetLog.add("%s answers" % title)
	_failed.erase(p)


func _on_lost(p: RefCounted, title: String) -> void:
	if not _done:
		NetLog.add("%s can't be reached" % title)
	_failed[p] = true


func _question() -> Dictionary:
	return {"t": "ask", "from": _id, "version": GameConst.NET_VERSION, "map": MapList.check(), "address": seen_as, "six": seen_six, "varies": varies, "strict": strict, "squad": squad, "party": party}


func _ask(p: RefCounted) -> void:
	var first := not _asked.has(p)
	_asked[p] = Time.get_ticks_msec() if first else int(_asked[p])
	if p is Broker:
		if code != "":
			_broker.send("OFFER", Broker.code_name(code), _question())
		else:
			for slot in range(1, OpenListing.SLOTS + 1):
				_broker.send("OFFER", Broker.lobby_name(slot), _question())
	else:
		(p as RelayPoint).send(RelayPoint.code_topic(code) if code != "" else RelayPoint.open_topic(), _question())


func _process(_dt: float) -> void:
	_claim.poll()
	for r in _boards:
		r.poll()
	if _done:
		return
	_broker.poll()
	var now := Time.get_ticks_msec()
	if _again_at > 0 and now >= _again_at:
		# A new round: ask everybody again.
		_again_at = 0
		_soon = false
		_starting_at = 0
		_asked.clear()
		_round_at = now
	if _enough_at > 0 and now >= _enough_at:
		_finish()
		return
	if _starting_at > 0:
		if now >= _starting_at:
			_starting_at = 0
			_hold("the message boards")
		return
	var settled := true
	var points: Array[RefCounted] = [_broker]
	points.append_array(_boards)
	for p in points:
		if _failed.has(p):
			continue
		if not p.is_open or not _know_address:
			settled = settled and now - _began > LONGEST_MS
		elif not _asked.has(p):
			_ask(p)
			settled = false
		elif now - int(_asked[p]) < WAIT_MS:
			settled = false
			if p is RelayPoint and code == "" and now - int(_asked[p]) > 1200 and not p.has_meta("twice"):
				p.set_meta("twice", true) # a board may drop a note now and then
				_ask(p)
	if now - _began < HOME_MS:
		return # PCs at home get a moment to answer, even if everything else is down
	if not _know_address or _enough_at > 0 or not settled or _claim.is_opening() or _again_at > 0:
		return
	if code != "":
		if now - _began > CODE_MS or refusal != "":
			_finish()
		else:
			_again_at = now + 300
	elif _soon and now - _began < PATIENCE_MS:
		_again_at = now + 700
	else:
		_want_to_host()


## Nobody is playing. Say that we're about to host, unless somebody else is faster.
func _want_to_host() -> void:
	if _broker.is_open and _claim_slot < OpenListing.SLOTS:
		_claim_slot += 1
		_claim.open(Broker.lobby_name(_claim_slot))
	elif _boards.any(func(r: RelayPoint) -> bool: return r.is_open):
		_starting_at = Time.get_ticks_msec() + 1100
		_say_starting()
	else:
		_hold("nowhere")


func _say_starting() -> void:
	for r in _boards:
		r.send(RelayPoint.open_topic(), {"t": "starting", "from": _id, "place": would_host})


func _hold(where: String) -> void:
	if _done:
		return
	_holding = true
	NetLog.add("No open game found, so I'm hosting (told %s)" % where)
	_finish()


## Notes meant for me, and what other searching games say to everyone.
func _on_board_note(topic: String, data: Dictionary, r: RelayPoint) -> void:
	var type := str(data.get("t", ""))
	var from := str(data.get("from", ""))
	if topic == RelayPoint.reply_topic(_id):
		if type == "answer":
			_on_answer(data, r.name)
		return
	if from == _id or from.length() != 16 or not from.is_valid_hex_number():
		return
	if type == "ask" and _holding:
		r.send(RelayPoint.reply_topic(from), _soon_note())
	elif type == "starting" and _suits(data):
		if _holding or _claim.is_open or (_starting_at > 0 and _id < from):
			r.send(RelayPoint.reply_topic(from), _soon_note())
		elif not _done and _starting_at > 0:
			_yield_to_other()


func _soon_note() -> Dictionary:
	return {"t": "answer", "ok": false, "soon": true, "place": would_host}


## Is that game on one of the maps we want to play?
func _suits(data: Dictionary) -> bool:
	return code != "" or maps.is_empty() or str(data.get("place", maps[0])) in maps


func _yield_to_other() -> void:
	_soon = true
	_starting_at = 0
	if _enough_at == 0:
		_again_at = Time.get_ticks_msec() + 700


func _on_lan(g: Dictionary) -> void:
	if _done:
		return
	var right := bool(g.code_ok) if code != "" else bool(g.open)
	if not right or not _suits(g):
		return
	if g.version != GameConst.NET_VERSION or g.map != MapList.check():
		refusal = "version"
		return
	if code == "" and g.people + party > g.seats: # with a code, the host knows better
		refusal = "full"
		return
	var spot := "%s:%d" % [g.ip, g.port]
	if not _answers.has("%s %d" % [g.game, g.gen]):
		NetLog.add("Found a game on the home network at %s" % spot)
	_add(str(g.game), int(g.gen), [spot], int(g.people), false, true)


func _on_answer(data: Dictionary, where: String) -> void:
	if _done or not _suits(data):
		return
	if Wire.yes(data, "soon"):
		if not _soon:
			NetLog.add("Somebody else is about to host; waiting for them")
		_claim_slot = 0
		if _starting_at > 0:
			_yield_to_other()
		_soon = true
		return
	if not Wire.yes(data, "ok"):
		refusal = "full" if str(data.get("why", "")) == "full" else "version"
		NetLog.add("A game answered at %s but said no (%s)" % [where, refusal])
		return
	var public := clean_address(data.get("address", ""), false)
	var six := clean_address(data.get("six", ""), false)
	var spots: Array[String] = []
	var same_house := seen_as == "" or public == "" or public.get_slice(":", 0) == seen_as.get_slice(":", 0)
	var local: Variant = data.get("local", [])
	if same_house and local is Array:
		for a: Variant in (local as Array).slice(0, 4):
			var spot := clean_address(a, true)
			if spot != "":
				spots.append(spot)
	if six != "" and seen_six != "":
		spots.append(six)
	if public != "":
		spots.append(public)
	if spots.is_empty():
		return
	var game := str(data.get("game", "")).left(32)
	var gen := clampi(Wire.whole(data, "gen"), 0, 255)
	if not _answers.has("%s %d" % [game, gen]):
		NetLog.add("Found a game through %s. Ways in: %s" % [where, ", ".join(spots)])
	_add(game, gen, spots, clampi(Wire.whole(data, "people"), 0, 64), Wire.yes(data, "varies") and varies and (six == "" or seen_six == ""), false, Wire.yes(data, "varies"))


## The same match on two hosts: that happens when a host vanished and the others went on without
## them. Those are two games here, and only the right one counts, see _finish().
func _add(game: String, gen: int, spots: Array, people: int, hard: bool, at_home: bool, strict_host := false) -> void:
	var key := "%s %d" % [game, gen]
	if not _answers.has(key):
		if _answers.size() > 30:
			return
		_answers[key] = {"addresses": PackedStringArray(), "people": people, "hard": hard, "home": at_home, "strict_host": strict_host, "game": game, "gen": gen}
	var g: Dictionary = _answers[key]
	var ways: PackedStringArray = g.addresses
	for s: String in spots:
		if s not in ways and ways.size() < 8:
			ways.append(s)
	g.addresses = ways
	g.hard = g.hard and hard
	g.home = g.home or at_home
	if _enough_at == 0:
		_enough_at = Time.get_ticks_msec() + ENOUGH_MS


## Checks an address from the internet before using it. Returns "" if there's anything odd.
static func clean_address(value: Variant, private: bool) -> String:
	if not value is String or (value as String).length() > 60:
		return ""
	var text: String = value
	var parts := GameClient.split_address(text)
	var ip: String = parts[0]
	var port: int = parts[1]
	if not ip.is_valid_ip_address() or port < 1024 or port > 65535:
		return ""
	if text.begins_with("["):
		return "[%s]:%d" % [ip, port] if not private and RouterHelper.is_public_six(ip) else ""
	if text.count(":") != 1 or ip.count(".") != 3 or RouterHelper._is_private(ip) != private:
		return ""
	return "%s:%d" % [ip, port]


func _finish() -> void:
	if _done:
		return
	_done = true
	var ok := reached()
	_broker.close()
	if not _holding:
		_claim.close()
		for r in _boards:
			r.close()
	var games: Array[Dictionary] = []
	games.assign(_answers.values().filter(func(a: Dictionary) -> bool:
		return not _answers.values().any(func(b: Dictionary) -> bool:
			return b.game == a.game and b.gen != a.gen and OpenListing.is_the_real_one(b.people, b.gen, a.people, a.gen))))
	# At home first, then the fullest, and games that probably can't be reached last.
	games.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.hard != b.hard:
			return b.hard
		if a.home != b.home:
			return a.home
		return a.people > b.people)
	finished.emit(games, ok)


func _exit_tree() -> void:
	stop()
