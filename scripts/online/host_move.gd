class_name HostMove
extends Node
## Takes this player's game from a host who is leaving, or suddenly gone, over to the next one.
##
##   LEAVING  The old host is still there. We connect to the next one in the background, say when
##            that worked, and go over when the old host tells everybody to.
##   LOST     The old host is gone. Everybody has the same list of who's next, so everybody goes to
##            the same place, or starts to host if it's their turn. If that fails, the next one on
##            the list is up. Meanwhile the game code may tell where the others are.
##   RETURN   The match goes on, just not here: our internet was gone for a moment. Looks for it
##            with the game code, while what we have stays on the screen.

signal ready_to_go ## connected to the next host, and it's time
signal gave_up
signal trying ## somebody else is up, for the text on the screen
signal never_mind ## the old connection works again

enum Why { LEAVING, LOST, RETURN }

const HOST_MS := 30000 ## for our own server to start; the disk may be slow
const FIRST_MS := 12000 ## the first in line may have a slow PC
const NEXT_MS := 10000
const DOORS_MS := 5000 ## more for getting past a strict router
const LOOK_MS := 5000 ## nobody answers for this long: ask for the game code as well
const SEARCHES := 3

var why := Why.LEAVING
var heir := 0
var is_me := false ## we are the next host
var gen := 1
var token := "" ## proves to our own server that we're the host
var baton := PackedByteArray()
var me: Neighbors.Card
var local_port := 0
var six_port := 0
var caller: Caller
var searching := false
var log: MatchLog ## the page of the logbook goes along
var tally: MatchTally ## and so does what we've earned in this match
var wanted_class := 0

var start_server: Callable ## (HostMove) -> bool: starts our own server
var stop_server: Callable ## it's somebody else's turn after all
var server_runs: Callable ## () -> bool
var broker := ""
var stun: Array[String] = []

var _client: GameClient
var _my_id := 0
var _code := ""
var map_path := "" ## the match goes on at the same place
var _list: Array[int] = []
var _first_gen := 1
var _at := -1
var _cards: Dictionary[int, Neighbors.Card] = {}
var _names: Dictionary[int, String] = {}
var _old_host := 0
var _gone: Array[int] = [] ## people who vanished together with the host
var _in_touch: Array[int] = [] ## people we have a direct line to
var _neighbors_ways: Dictionary[int, Array] = {}
var _up := false ## the line to the next host is open
var _told_to_go := false
var _went := false
var _try_at := 0
var _limit := 0
var _search: QuickMatch
var _searches := 0
var _again_at := 0
var _began_at := 0
var _from: Array = [] ## what the search found out about our own connection: [port, six_port, varies, strict]
var _games: Array[Dictionary] = []
var _can_return := false ## the old connection may come back


## "list" is who to try, in that order.
func begin(p_why: Why, client: GameClient, list: Array[int], p_gen: int) -> void:
	why = p_why
	_client = client
	_my_id = client.my_id
	_code = client.game_code
	map_path = client.map_path
	_list = list.duplicate()
	_began_at = Time.get_ticks_msec()
	gen = p_gen
	_first_gen = p_gen
	baton = client.baton
	for e: GameClient.Entry in client.roster.values():
		_names[e.id] = e.name
		if e.is_host:
			_old_host = e.id
	if client.neighbors != null:
		me = client.neighbors.me
		local_port = client.neighbors.local_port
		six_port = client.neighbors.six_port
		for id: int in client.neighbors.people:
			_cards[id] = client.neighbors.people[id].card
			_neighbors_ways[id] = client.neighbors.ways_to(_cards[id])
			if client.neighbors.has_lost(id):
				_gone.append(id)
			elif client.neighbors.reaches(id):
				_in_touch.append(id)
		if why != Why.RETURN:
			client.neighbors.close() # the new connection uses the same ports
	else:
		me = Neighbors.Card.new()
	_next()


func name_of(id: int) -> String:
	return _names.get(id, "Somebody")


## The host and everybody else vanished at the same moment. Then it's more likely that our own
## internet is gone.
func is_cut_off() -> bool:
	return why == Why.LOST and _in_touch.is_empty() and _gone.any(func(id: int) -> bool: return id != _old_host)


## The old host says that everybody goes now.
func go() -> void:
	_told_to_go = true


## The old connection may still recover: then we'd rather stay.
func may_return() -> void:
	_can_return = true


## It didn't work out with this one after all.
func again() -> void:
	_went = false
	_next()


func _hang_up() -> void:
	if caller != null:
		caller.close()
		caller = null


func close() -> void:
	_hang_up()
	_stop_looking()


func _stop_looking() -> void:
	if _search != null:
		_search.queue_free()
		_search = null


func _exit_tree() -> void:
	close()


func _old_host_is_quiet() -> bool:
	return not is_instance_valid(_client) or _client.status != GameClient.Status.PLAYING or _client.quiet_seconds() > 2.5


func _next() -> void:
	_hang_up()
	_up = false
	if is_me:
		stop_server.call()
		is_me = false
	if not _games.is_empty():
		_call_game(_games.pop_front())
		return
	_at += 1
	if why != Why.RETURN and _at < _list.size():
		_call(_list[_at])
		return
	heir = 0
	if _code != "" and (_searches < SEARCHES or _search != null):
		_again_at = Time.get_ticks_msec() + (0 if _searches == 0 else 5000)
		searching = true
		trying.emit()
		return
	NetLog.add("Nobody left to go on with the match")
	gave_up.emit()


func _call(id: int) -> void:
	heir = id
	is_me = id == _my_id
	if why == Why.LOST:
		gen = _first_gen + _at
	_try_at = Time.get_ticks_msec()
	trying.emit()
	caller = Caller.new()
	if is_me:
		_stop_looking()
		_limit = HOST_MS
		token = Crypto.new().generate_random_bytes(12).hex_encode()
		NetLog.add("My PC takes over as host")
		if Baton.from_bytes(baton) == null or not start_server.call(self):
			_failed()
			return
		caller.again_ms = 400
		var here: Array[String] = ["127.0.0.1:%d" % local_port]
		caller.begin(here)
		return
	_limit = FIRST_MS if _at == 0 else NEXT_MS
	var ways: Array[String] = []
	ways.assign(_neighbors_ways.get(id, []))
	if ways.is_empty() or _is_out_of_reach(id):
		_failed()
		return
	NetLog.add("%s takes over as host. Ways in: %s" % ["The next in line", ", ".join(ways)])
	caller.local_port = local_port
	caller.six_port = six_port
	caller.again_ms = 1200
	caller.doors_after_ms = 0
	if _cards[id].varies:
		caller.past = Caller.Past.NOTHING if me.varies else Caller.Past.KNOCK
	elif me.strict:
		caller.past = Caller.Past.OPEN
	caller.begin(ways)
	if caller.tried_doors:
		_limit += DOORS_MS


## Two strict routers never find each other, unless there's another way than the usual one.
func _is_out_of_reach(id: int) -> bool:
	return _cards.has(id) and _cards[id].varies and me.varies and (_neighbors_ways[id] as Array).size() <= 1 and id not in _in_touch


## This one can't do it, or we can't reach them.
func _failed() -> void:
	if heir != 0 and not is_me and heir not in _gone:
		_gone.append(heir)
	if why == Why.LEAVING and not _old_host_is_quiet():
		# The old host picks somebody else.
		if is_me:
			is_me = false
			stop_server.call()
			_client.say_ready(false)
		close()
		return
	if why == Why.LEAVING:
		_carry_on_alone()
	_next.call_deferred()


## The old host is gone before the move was over. Now it's like any other host who vanished.
func _carry_on_alone() -> void:
	why = Why.LOST
	if is_instance_valid(_client):
		for id in _client.heirs_left():
			if id not in _list:
				_list.append(id)


func _physics_process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	if _went:
		return
	if _can_return and is_instance_valid(_client) and _client.quiet_seconds() < 0.3 and not _client.is_cut():
		never_mind.emit()
		return
	if searching:
		if _search == null and now >= _again_at:
			_look_for_it()
		return
	if why == Why.LOST and not is_me and not _up and _search == null and _games.is_empty() and _code != "" and _searches < SEARCHES and now - _began_at > LOOK_MS and now >= _again_at:
		_look_for_it() # while we keep calling
	if caller == null:
		if why == Why.LEAVING and _old_host_is_quiet():
			_carry_on_alone()
			_next()
		return
	if _up:
		if not caller.keep():
			NetLog.add("The line to the next host was cut")
			_up = false
			_failed()
		elif why != Why.LEAVING or _told_to_go or _old_host_is_quiet():
			_went = true
			_finish_baton()
			ready_to_go.emit()
		return
	if caller.step():
		_up = true
		if is_me:
			_send_guests()
		if why == Why.LEAVING and is_instance_valid(_client):
			_client.say_ready()
		return
	if is_me and not server_runs.call():
		NetLog.add("My server didn't start")
		_failed()
	elif now - _try_at > _limit and (why != Why.LEAVING or _old_host_is_quiet() or is_me):
		NetLog.add("No luck with this one")
		_failed()


## Our server has to open the router for everybody who's coming.
func _send_guests() -> void:
	var b := Wire.message(Protocol.C.GUESTS)
	Wire.put_text(b, token)
	var list: Array[Neighbors.Card] = []
	for id: int in _cards:
		if id != _my_id:
			list.append(_cards[id])
	b.put_u8(list.size())
	for c in list:
		c.put(b, false)
	caller.peer.send(GameConst.CH_CONTROL, b.data_array, ENetPacketPeer.FLAG_RELIABLE)
	caller.host.flush()


## The latest there is. Nobody should wait for the old host, and for who vanished with them. If the
## next host is gone again before we hear from it, this is what we go on with, so everybody notes it.
func _finish_baton() -> void:
	if is_instance_valid(_client) and not _client.baton.is_empty():
		baton = _client.baton
	if why != Why.LOST:
		return
	var t := Baton.from_bytes(baton)
	if t != null:
		if is_instance_valid(_client):
			_client.add_what_we_saw(t)
		for s in t.seats:
			if s.id == _old_host or s.id in _gone or (is_me and _is_out_of_reach(s.id)):
				s.away = true
		baton = t.to_bytes()


# --- With the game code ---------------------------------------------------------------------


func _look_for_it() -> void:
	_searches += 1
	_search = QuickMatch.new()
	_search.code = _code
	add_child(_search)
	_search.finished.connect(_on_found)
	_search.start(broker, stun)


func _on_found(games: Array[Dictionary], _reached: bool) -> void:
	var waiting := searching
	searching = false
	_from = [_search.local_port, _search.six_port, _search.varies, _search.strict]
	_stop_looking()
	_again_at = Time.get_ticks_msec() + 4000
	_games = games.filter(func(g: Dictionary) -> bool: return not g.hard)
	if waiting:
		_next()
	elif not _games.is_empty() and not _up and not _went and not is_me:
		_call_game(_games.pop_front()) # somebody goes on with the match already


func _call_game(g: Dictionary) -> void:
	_hang_up()
	heir = 0
	_try_at = Time.get_ticks_msec()
	caller = Caller.new()
	caller.local_port = _from[0]
	caller.six_port = _from[1]
	if g.strict_host:
		caller.past = Caller.Past.NOTHING if _from[2] else Caller.Past.KNOCK
	elif _from[3]:
		caller.past = Caller.Past.OPEN
	var ways: Array[String] = []
	ways.assign(Array(g.addresses as PackedStringArray))
	caller.begin(ways)
	_limit = 20000 if caller.tried_doors else 13000
	trying.emit()
