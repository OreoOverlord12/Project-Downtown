class_name LogPage
extends RefCounted
## One match out of the logbook, packed small so that hundreds of them fit in memory.

const LIFE := 7 ## numbers per life: who, class, start, ticks, how it ended, seen from the start, weapons (see MatchLog.Life)
const DEATH := 13 ## tick, killer, their class, victim, their class, cause, how, from x y z, at x y z
const SPECIAL := 3 ## who, class, times
## With the weapons of a life, for pages from before the bat became a melee weapon in 0.8.1:
const NO_SECOND := 64 ## they had the bat instead of a second weapon
const NO_MELEE := 128 ## there was no such thing yet
const BAT := 2 ## its place among the melee weapons

var key := "" ## the same for everybody who was in that match
var when := 0
var version := "" ## of the game, with a note if somebody changed the classes or guns
var map_path := ""
var seconds := 0.0
var over := false
var winner := -1
var classes := PackedStringArray()
var codes := PackedStringArray() ## one per player, empty for bots
var teams := PackedByteArray()
var left_early := PackedByteArray()
var lives := PackedInt32Array()
var deaths := PackedInt32Array()
var specials := PackedInt32Array()
var cell := 0.5
var _places := PackedByteArray()
var _places_size := 0


## Null if it isn't a page this version understands.
static func from(d: Dictionary) -> LogPage:
	if int(d.get("format", 0)) != MatchLog.FORMAT or not d.has_all(["when", "game", "map", "classes", "players", "lives", "deaths", "specials"]):
		return null
	var p := LogPage.new()
	p.key = String(d.get("match", ""))
	p.when = int(d.when)
	p.version = String(d.game) + (", own numbers" if d.get("own_numbers", false) else "")
	p.map_path = String(d.map)
	p.seconds = float(d.get("seconds", 0.0))
	p.over = bool(d.get("over", false))
	p.winner = int(d.get("winner", -1))
	p.cell = float(d.get("cell", 0.5))
	for c: Variant in d.classes:
		p.classes.append(String(c))
	for q: Array in d.players:
		p.codes.append(String(q[0]))
		p.teams.append(int(q[1]))
		p.left_early.append(int(q[2]))
	p.lives = _flat(d.lives, LIFE)
	p.deaths = _flat(d.deaths, DEATH)
	p.specials = _flat(d.specials, SPECIAL)
	if Updater.is_newer("0.7.2", String(d.game)):
		p._swap_carl()
	if Updater.is_newer("0.8.1", String(d.game)):
		p._move_bat()
	p._places_size = int(d.get("places_size", 0))
	if p._places_size > 0 and p._places_size < 64000000:
		p._places = Marshalls.base64_to_raw(String(d.get("places", "")))
	return p


## Up to 0.7.1 Carl's SMG was his main gun and the launcher his second one.
func _swap_carl() -> void:
	var carl := classes.find("Carl")
	for i in range(0, deaths.size(), DEATH):
		if carl >= 0 and deaths[i + 2] == carl and LogStats.by_gun(deaths[i + 5], deaths[i + 6]):
			deaths[i + 6] ^= Protocol.HOW_PISTOL


## Up to 0.8.0 the bat was the last of the second weapons.
func _move_bat() -> void:
	var carl := classes.find("Carl")
	for i in range(0, lives.size(), LIFE):
		if (lives[i + 6] >> 2) & 3 == (3 if lives[i + 1] == carl else 2):
			lives[i + 6] = (lives[i + 6] & 3) | (BAT << 4) | NO_SECOND
		else:
			lives[i + 6] |= NO_MELEE
	for i in range(0, deaths.size(), DEATH):
		var how := deaths[i + 6]
		var with := (how >> Protocol.HOW_GUN_SHIFT) & 3
		if deaths[i + 5] == Protocol.Kill.MELEE or (deaths[i + 5] == Protocol.Kill.HEADSHOT and how & Protocol.HOW_PISTOL and with == (3 if deaths[i + 2] == carl else 2)):
			deaths[i + 6] = (how & ~(Protocol.HOW_PISTOL | (3 << Protocol.HOW_GUN_SHIFT))) | (BAT << Protocol.HOW_GUN_SHIFT) | Protocol.HOW_MELEE


static func _flat(rows: Array, width: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for row: Array in rows:
		if row.size() == width:
			out.append_array(PackedInt32Array(row))
		elif width == LIFE and row.size() == 6: # before 0.7.0 every class had only one gun
			out.append_array(PackedInt32Array(row + [0]))
	return out


## Where everybody went; see MatchLog.add_places() for what the numbers mean.
func places() -> PackedInt32Array:
	return _places.decompress(_places_size, FileAccess.COMPRESSION_GZIP).to_int32_array() if not _places.is_empty() else PackedInt32Array()
