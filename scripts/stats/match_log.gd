class_name MatchLog
extends RefCounted
## Writes down one match the way this player's game sees it: who killed whom, with what and from
## where, how long everybody lived, and where on the map they spent their time. There are no names
## in it, only the random codes from PlayerCode, and nothing at all to tell bots apart.
##
## The game calls saw() for everybody in every update from the server, and the other functions when
## something happens. page() and add_places() give the finished page for the logbook.

const FORMAT := 1
const CELL := 0.5 ## the map is counted in squares of this many meters
const BOTS := -1 ## all bots of a class share one map of where they went
const VISIT := 1 << 32 ## in "places", the ticks spent in a square are in the lower half and the visits in the upper

## How a life came to its end
enum End { RUNNING, DIED, SWITCHED, LEFT }

class Person:
	var code := "" ## empty for bots
	var is_bot := false
	var team := 0
	var gone := false ## left before the match was over
	var since := 0 ## the update they first showed up in
	var known := false ## we have seen them dead or alive
	var alive := false
	var spawn := -1
	var cls := 0
	var life := -1 ## their latest one, in "lives"
	var last := 0
	var square := -1 ## where they are

class Life:
	var who := 0
	var cls := 0
	var start := 0
	var ticks := 0
	var end := End.RUNNING
	var whole := true ## we saw it begin
	var guns := 0 ## which main gun of the class (0..3), four times which second weapon, and 16 times which melee one

class Death:
	var tick := 0
	var killer := -1 ## -1 = nobody
	var killer_class := 0
	var victim := 0
	var victim_class := 0
	var cause := 0
	var how := 0
	var from := Vector3.ZERO
	var at := Vector3.ZERO

var key := "" ## the same for everybody who was in this match
var match_no := 0
var map_path := ""
var map_check := 0
var began := 0 ## the server's tick when the match started
var goal := 0
var mode := ""
var bot_skill := 1
var numbers := "" ## which class and gun numbers were in use
var own_numbers := false ## not the ones that came with this version
var class_names := PackedStringArray()
var plan: MapPlan
var when := 0 ## unix time at which we started writing

var over := false ## we saw how it ended
var winner := -1 ## team, or -1 = a tie

var people: Array[Person] = []
var lives: Array[Life] = []
var deaths: Array[Death] = []
var specials: Dictionary[int, int] = {} ## who * 16 + class -> times
var places: Dictionary[int, Dictionary] = {} ## (who + 1) * 16 + class -> square -> ticks and visits
var first := -1 ## first and latest update
var last := 0

var _who: Dictionary[int, int] = {} ## number on the server -> number in "people"


func _init() -> void:
	when = int(Time.get_unix_time_from_system())


# --- What the game tells us -----------------------------------------------------------------


## Somebody is on the list of players. Call it as often as you like.
func player(id: int, code: String, is_bot: bool, team: int) -> void:
	if not _who.has(id):
		var p := Person.new()
		p.code = "" if is_bot else code
		p.is_bot = is_bot
		p.since = last
		_who[id] = people.size()
		people.append(p)
	people[_who[id]].team = team


## Everybody still on the list; the others have left.
func only(ids: Array) -> void:
	for id: int in _who.keys():
		if id not in ids:
			var p := people[_who[id]]
			if p.alive:
				_end(p, End.LEFT)
			p.gone = not over
			_who.erase(id)


## A living player in an update from the server. "tick" is the time in the match on the server.
## For "guns" see Life.
func saw(tick: int, id: int, spawn: int, cls: int, pos: Vector3, on_ground: bool, guns := 0) -> void:
	if over or not _who.has(id):
		return
	_clock(tick)
	var who := _who[id]
	var p := people[who]
	var passed := 0
	if not p.alive or p.spawn != spawn:
		if p.alive:
			_end(p, End.SWITCHED)
		var life := Life.new()
		life.who = who
		life.cls = cls
		life.guns = guns
		life.start = tick
		# Somebody who was already running around when we came in: we don't know since when.
		life.whole = p.known or p.since > first + 12 or tick - began < 120
		p.life = lives.size()
		lives.append(life)
		p.alive = true
		p.spawn = spawn
		p.cls = cls
		p.square = -1
	else:
		passed = tick - p.last
		lives[p.life].ticks += passed
	p.known = true
	p.last = tick
	if on_ground and passed > 0:
		var group := (BOTS + 1 if p.is_bot else who + 1) * 16 + cls
		if not places.has(group):
			places[group] = {}
		var square := square_of(pos)
		var more := mini(passed, 30)
		if square != p.square: # just walked in
			p.square = square
			more += VISIT
		places[group][square] = int(places[group].get(square, 0)) + more


## A player who isn't alive in an update.
func saw_dead(tick: int, id: int) -> void:
	if over or not _who.has(id):
		return
	_clock(tick)
	var p := people[_who[id]]
	if p.alive:
		_end(p, End.DIED)
	p.known = true


## Somebody died. "killer" is 0 if nobody did it.
func death(victim: int, victim_class: int, killer: int, killer_class: int, cause: int, how: int, from: Vector3, at: Vector3) -> void:
	if not _who.has(victim) or first < 0:
		return
	var p := people[_who[victim]]
	if p.alive and not over:
		_end(p, End.DIED)
	p.known = true
	if cause == Protocol.Kill.SWITCHED:
		if p.life >= 0:
			lives[p.life].end = End.SWITCHED
		return
	var d := Death.new()
	d.tick = last
	d.victim = _who[victim]
	d.victim_class = victim_class
	if killer != 0 and killer != victim and _who.has(killer):
		d.killer = _who[killer]
		d.killer_class = killer_class
	d.cause = cause
	d.how = how
	d.from = from
	d.at = at
	deaths.append(d)


## Somebody used their ability.
func special(id: int, cls: int) -> void:
	if not over and first >= 0 and _who.has(id):
		var k := _who[id] * 16 + cls
		specials[k] = specials.get(k, 0) + 1


## The match is decided. Late news about the last few deaths is still welcome.
func finish(p_winner: int) -> void:
	over = true
	winner = p_winner


# --- The page for the logbook ----------------------------------------------------------------------


func seconds() -> float:
	return maxf(0.0, (last - first) * GameConst.DT) if first >= 0 else 0.0


## Everything but the places, as plain numbers and text. "until" leaves out what happened after a
## restart.
func page(until := 0x7FFFFFFF) -> Dictionary:
	var who_list := []
	for p in people:
		who_list.append([p.code, p.team, 1 if p.gone else 0])
	var life_list := []
	for l in lives:
		if l.start < until:
			life_list.append([l.who, l.cls, l.start - began, l.ticks, l.end, 1 if l.whole else 0, l.guns])
	var death_list := []
	for d in deaths:
		if d.tick < until:
			death_list.append([d.tick - began, d.killer, d.killer_class, d.victim, d.victim_class, d.cause, d.how,
				roundi(d.from.x * 10.0), roundi(d.from.y * 10.0), roundi(d.from.z * 10.0),
				roundi(d.at.x * 10.0), roundi(d.at.y * 10.0), roundi(d.at.z * 10.0)])
	var special_list := []
	for k in specials:
		special_list.append([k / 16, k % 16, specials[k]])
	return {
		"format": FORMAT, "match": key, "when": when, "game": String(ProjectSettings.get_setting("application/config/version")),
		"numbers": numbers, "own_numbers": own_numbers, "map": map_path, "map_check": map_check,
		"mode": mode, "bot_skill": bot_skill, "goal": goal, "seconds": snappedf(seconds(), 0.1), "over": over, "winner": winner,
		"classes": Array(class_names), "floors": Array(plan.floor_heights) if plan != null else [0.0], "cell": CELL,
		"players": who_list, "lives": life_list, "deaths": death_list, "specials": special_list,
	}


## The square a place is in, with its floor, as one number.
func square_of(pos: Vector3) -> int:
	var f := plan.floor_at(pos.y) if plan != null else 0
	return (f << 24) | (clampi(floori(pos.z / CELL) + 2048, 0, 4095) << 12) | clampi(floori(pos.x / CELL) + 2048, 0, 4095)


## Adds where everybody went, squeezed small. It takes a moment, so it's done in the background.
##
## The data is group after group of four-byte numbers: whose (-1 = all bots), class, how many
## squares; then the squares, each as the step from the one before; then the ticks spent in them;
## then how many times somebody walked into them.
static func add_places(page_: Dictionary, all: Dictionary) -> void:
	var raw := PackedInt32Array()
	for group: int in all:
		var spent: Dictionary = all[group]
		var squares := PackedInt32Array(spent.keys())
		squares.sort()
		var ticks := PackedInt32Array()
		ticks.resize(squares.size())
		var visits := ticks.duplicate()
		var before := 0
		for i in squares.size():
			var s := squares[i]
			var both: int = spent[s]
			ticks[i] = both & 0xFFFFFFFF
			visits[i] = both >> 32
			squares[i] = s - before
			before = s
		raw.append_array([group / 16 - 1, group % 16, squares.size()])
		raw.append_array(squares)
		raw.append_array(ticks)
		raw.append_array(visits)
	var bytes := raw.to_byte_array()
	page_["places_size"] = bytes.size()
	page_["places"] = "" if bytes.is_empty() else Marshalls.raw_to_base64(bytes.compress(FileAccess.COMPRESSION_GZIP))


func _clock(tick: int) -> void:
	if first < 0:
		first = tick
	last = maxi(last, tick)


func _end(p: Person, how: End) -> void:
	p.alive = false
	lives[p.life].end = how
