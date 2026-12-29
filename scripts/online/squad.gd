class_name Squad
extends Node
## Friends who play together. One makes a squad and sends the others its code. When the leader starts or
## joins a match, everybody else follows, and they all play on the same team.
##
## There's no server for this: everybody in a squad says now and then on the public message boards that
## they're there, see RelayPoint. Only somebody with the code finds the place where they do. The match
## itself never goes through that.

signal changed ## who is in it, or what they're doing
signal follow(code: String) ## the leader is in a match: join it with this game code
signal ended(why: String) ## we couldn't get in

const LENGTH := 6 ## letters in a code. Game codes have 5, so nobody mixes them up
const BEAT_MS := 4000 ## how often everybody says that they're there
const BEAT_BUSY_MS := 9000 ## and during a match
const GONE_MS := 15000 ## who is silent for that long isn't there anymore
const GONE_BUSY_MS := 50000 ## a slow PC stands still while it loads a map
const LISTEN_MS := 3500 ## how long to wait for an answer when joining
const REACH_MS := 9000 ## and for the message boards

enum State { NONE, JOINING, IN }
enum Doing { MENU, SEARCHING, PLAYING }

class Member:
	var id := ""
	var name := ""
	var turn := 0 ## who came in when. The lowest one leads
	var doing := Doing.MENU
	var game := "" ## the match they're in, and its code
	var code := ""
	var map := ""
	var seen_at := 0

var state := State.NONE
var code := ""
var me := Member.new()

var _others: Dictionary[String, Member] = {}
var _boards: Array[RelayPoint] = []
var _addresses: Array[String] = []
var _again_at: Dictionary[RelayPoint, int] = {} ## boards to try again
var _began := 0
var _heard_boards := 0 ## when the first board answered
var _beat_at := 0
var _followed := "" ## the match we were told to join last
var _wrong_version := false


static func is_code(text: String) -> bool:
	if text.length() != LENGTH:
		return false
	for c in text.to_upper():
		if c not in OpenListing.LETTERS:
			return false
	return true


static func _new_code() -> String:
	var out := ""
	for b in Crypto.new().generate_random_bytes(LENGTH):
		out += OpenListing.LETTERS[b % OpenListing.LETTERS.length()]
	return out


static func _topic(p_code: String) -> String:
	return "clshoot/s/" + ("squad " + p_code).sha256_text().left(20)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func make() -> void:
	_start(_new_code())
	state = State.IN
	me.turn = 0
	changed.emit()


func enter(p_code: String) -> void:
	_start(p_code.strip_edges().to_upper())
	state = State.JOINING
	changed.emit()


func _start(p_code: String) -> void:
	leave()
	code = p_code
	me = Member.new()
	me.id = Crypto.new().generate_random_bytes(8).hex_encode()
	me.turn = 1000000
	me.name = Wire.clean_name(Settings.text("player_name"))
	_began = Time.get_ticks_msec()
	_heard_boards = 0
	_beat_at = 0
	_followed = ""
	_wrong_version = false
	for address in RelayPoint.boards():
		var r := RelayPoint.new()
		r.opened.connect(_on_opened.bind(r))
		r.closed.connect(func() -> void: _again_at[r] = Time.get_ticks_msec() + 6000)
		r.note.connect(func(_topic_: String, data: Dictionary) -> void: _on_note(data))
		_boards.append(r)
		_addresses.append(address)
		_open(r)


func _open(r: RelayPoint) -> void:
	_again_at.erase(r)
	var topics: Array[String] = [_topic(code)]
	r.open(_addresses[_boards.find(r)], topics)


func leave() -> void:
	if state == State.NONE:
		return
	if state == State.IN:
		_say("bye")
	state = State.NONE
	for r in _boards:
		r.close()
	_boards.clear()
	_addresses.clear()
	_again_at.clear()
	_others.clear()
	code = ""
	changed.emit()


func _give_up(why: String) -> void:
	state = State.NONE # nobody has to hear a goodbye from somebody who never was there
	for r in _boards:
		r.close()
	_boards.clear()
	_addresses.clear()
	_again_at.clear()
	_others.clear()
	changed.emit()
	ended.emit(why)


func active() -> bool:
	return state == State.IN


## At least one message board can be reached.
func connected() -> bool:
	return _boards.any(func(r: RelayPoint) -> bool: return r.is_open)


## Everybody, the leader first.
func members() -> Array[Member]:
	var list: Array[Member] = []
	if state == State.IN:
		list.append(me)
		list.append_array(_others.values())
		list.sort_custom(_before)
	return list


static func _before(a: Member, b: Member) -> bool:
	return a.turn < b.turn if a.turn != b.turn else a.id < b.id


func leader() -> Member:
	var list := members()
	return list[0] if not list.is_empty() else null


func i_lead() -> bool:
	return state == State.IN and leader() == me


## Friends come along: they aren't on their own.
func has_company() -> bool:
	return state == State.IN and not _others.is_empty()


## How many of us will want into the match that we're about to look for.
func party() -> int:
	if not i_lead():
		return 1
	return 1 + _others.values().filter(func(m: Member) -> bool: return m.doing == Doing.MENU).size()


## The same number for everybody in the squad, for the host. It doesn't give the code away.
func tag() -> int:
	return ("squad tag " + code).hash() & 0x7FFFFFFF | 1 if state == State.IN else 0


## What we're doing. The others hear about it right away.
func tell(doing: Doing, game := "", game_code := "", map := "") -> void:
	if state != State.IN:
		return
	var name := Wire.clean_name(Settings.text("player_name"))
	if doing == me.doing and game == me.game and game_code == me.code and name == me.name and map == me.map:
		return
	me.doing = doing
	me.game = game
	me.code = game_code
	me.map = map
	me.name = name
	_beat_at = mini(_beat_at, Time.get_ticks_msec() + 60)
	changed.emit()


## Somebody whose match we could join: the leader, or else anybody of us.
func match_to_join() -> Member:
	for m in members():
		if m != me and m.doing == Doing.PLAYING and m.code != "":
			return m
	return null


func _on_opened(_r: RelayPoint) -> void:
	if _heard_boards == 0:
		_heard_boards = Time.get_ticks_msec()
	if state == State.JOINING:
		_say("who")
	else:
		_beat_at = 0
	changed.emit()


func _say(kind: String) -> void:
	var note := {"t": "squad", "k": kind, "from": me.id, "v": GameConst.NET_VERSION}
	if kind == "here":
		note.merge({"name": me.name, "turn": me.turn, "doing": me.doing, "game": me.game, "code": me.code, "map": me.map})
	for r in _boards:
		r.send(_topic(code), note)


func _on_note(data: Dictionary) -> void:
	var from := str(data.get("from", ""))
	if state == State.NONE or str(data.get("t", "")) != "squad" or from == me.id or from.length() != 16 or not from.is_valid_hex_number():
		return
	if Wire.whole(data, "v") != GameConst.NET_VERSION:
		_wrong_version = true
		return
	match str(data.get("k", "")):
		"who":
			if state == State.IN:
				_beat_at = mini(_beat_at, Time.get_ticks_msec() + 40 + randi() % 200)
		"bye":
			if _others.erase(from):
				changed.emit()
				_check_leader()
		"here":
			var is_new := not _others.has(from)
			if is_new and _others.size() >= GameConst.SQUAD_SIZE * 2:
				return
			var m := _others[from] if not is_new else Member.new()
			var before := [m.name, m.turn, m.doing, m.game, m.code, m.map]
			m.id = from
			m.name = Wire.clean_name(str(data.get("name", "")).left(40))
			m.turn = clampi(Wire.whole(data, "turn"), 0, 1000000)
			m.doing = clampi(Wire.whole(data, "doing"), 0, Doing.size() - 1) as Doing
			m.game = str(data.get("game", "")).left(32)
			m.code = str(data.get("code", "")).left(5)
			m.map = str(data.get("map", "")).left(32)
			if not OpenListing.is_code(m.code):
				m.code = ""
			m.seen_at = Time.get_ticks_msec()
			_others[from] = m
			if is_new and state == State.IN:
				_beat_at = mini(_beat_at, Time.get_ticks_msec() + 40 + randi() % 200) # so they hear about us too
			if is_new or before != [m.name, m.turn, m.doing, m.game, m.code, m.map]:
				changed.emit()
			_check_leader()


## Off we go, when the leader is in another match than before.
func _check_leader() -> void:
	var l := leader()
	if l == null or l == me or l.doing != Doing.PLAYING or l.code == "" or l.game == "" or l.game == _followed:
		return
	_followed = l.game
	if me.game != l.game:
		follow.emit(l.code)


func _process(_dt: float) -> void:
	if state == State.NONE:
		return
	for r: RelayPoint in _boards.duplicate():
		r.poll()
		if state == State.NONE: # a note can end it
			return
	var now := Time.get_ticks_msec()
	for r: RelayPoint in _again_at.keys():
		if now >= _again_at[r]:
			_open(r)
	if state == State.JOINING:
		_wait_for_answer(now)
		return
	if now >= _beat_at and connected():
		_beat_at = now + (BEAT_MS if me.doing == Doing.MENU else BEAT_BUSY_MS)
		me.name = Wire.clean_name(Settings.text("player_name"))
		_say("here")
	for id: String in _others.keys():
		var m := _others[id]
		if now - m.seen_at > (GONE_MS if m.doing == Doing.MENU else GONE_BUSY_MS) and connected():
			_others.erase(id)
			changed.emit()
			_check_leader()


func _wait_for_answer(now: int) -> void:
	if _heard_boards == 0:
		if now - _began > REACH_MS:
			_give_up("No connection. Squads need the internet.")
		return
	# A moment longer after the first answer, so that everybody in there gets to say something.
	if now - _heard_boards < (1200 if not _others.is_empty() else LISTEN_MS):
		return
	if _others.is_empty():
		_give_up("Your version of the game and theirs are different. Restart the game on both PCs to update." if _wrong_version else "No squad found with this code.")
		return
	if _others.size() >= GameConst.SQUAD_SIZE:
		_give_up("That squad is full.")
		return
	var last := 0
	for m: Member in _others.values():
		last = maxi(last, m.turn)
	me.turn = last + 1
	state = State.IN
	_beat_at = 0
	changed.emit()
	_check_leader()


func _exit_tree() -> void:
	leave()
