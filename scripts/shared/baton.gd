class_name Baton
extends RefCounted
## Everything the next host has to know to go on with a match: the rules, the score, the clock,
## and who plays with how many kills. The host sends this to whoever is next in line all the
## time, so it's already there when it's needed.

const FORMAT := 9
const LONGEST := 3600 ## bytes; a message to a server can't be longer than 4000
const MOST_SEATS := 40
const MOST_BITS := 500 ## bytes for what is broken: a map can have 4000 things, windows and doors

class Seat:
	var id := 0 ## the same number as before, so nobody's game gets confused
	var name := ""
	var is_bot := false
	var away := false ## not expected back, but welcome: the old host, or somebody who dropped out
	var deployed := false
	var team := 0
	var class_index := 0
	var look := 0
	var home := 0 ## the spawn they have picked, 0 to 15
	var number := 0
	var kills := 0
	var deaths := 0
	var assists := 0
	var damage := 0
	var played := 0 ## seconds in this match, see GameServer._count_time
	var wait := 0 ## seconds until the special of that class is ready
	var proof := "" ## see proof_of()
	var stat_code := ""
	var since := 0 ## when they left, on this PC's clock; isn't sent

# The rules
var server_name := ""
var map_path := ""
var team_size := GameConst.MAX_TEAM
var bot_fill := 6
var bots := true
var bot_skill := 1
var score_limit := 50
var time_limit_minutes := 15
var open_to_all := false
var listed := false

# The match
var gen := 0 ## how many times it has moved already
var code := ""
var game_id := ""
var places := "" ## maps that take turns, see GameServer.Place
var tick := 0
var phase := 0
var phase_end_tick := 0
var scores: Array[int] = [0, 0]
var winner := -1
var match_no := 0
var match_began := 0
var wreck := PackedByteArray() ## what is broken, see Wear.gone
var hurt := PackedInt32Array() ## and what is damaged, see Wear.hurt
var cars := PackedByteArray() ## the parked cars and the like that are hurt, see CarFires.save
var seats: Array[Seat] = []


## Everybody's game makes up a secret when it starts. The host keeps only this fingerprint of it,
## so that the next host can recognize people, but can't pretend to be them.
static func proof_of(secret: String) -> String:
	return ("class shooter seat " + secret).sha256_text().left(16) if secret != "" else ""


func to_bytes() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(FORMAT)
	b.put_u8(gen & 255)
	Wire.put_text(b, server_name)
	Wire.put_text(b, map_path)
	b.put_u8(team_size)
	b.put_u8(bot_fill)
	b.put_u8((1 if bots else 0) | (2 if open_to_all else 0) | (4 if listed else 0))
	b.put_u8(bot_skill)
	b.put_u16(score_limit)
	b.put_u16(time_limit_minutes)
	Wire.put_text(b, code)
	Wire.put_text(b, game_id)
	Wire.put_text(b, places)
	b.put_u32(tick)
	b.put_u8(phase)
	b.put_u32(phase_end_tick)
	b.put_u16(scores[0])
	b.put_u16(scores[1])
	b.put_8(winner)
	b.put_u16(match_no & 0xFFFF)
	b.put_u32(match_began)
	b.put_u16(mini(wreck.size(), MOST_BITS))
	b.put_data(wreck.slice(0, MOST_BITS))
	b.put_u16(mini(cars.size(), MOST_BITS))
	b.put_data(cars.slice(0, MOST_BITS))
	var count_at := b.get_position()
	b.put_u8(0)
	var count := 0
	for s in seats:
		if count >= MOST_SEATS or b.get_position() > LONGEST - 90:
			break
		count += 1
		b.put_u8(s.id)
		b.put_u8((1 if s.is_bot else 0) | (2 if s.away else 0) | (4 if s.deployed else 0) | (8 if s.team == 1 else 0) | (clampi(s.home, 0, 15) << 4))
		b.put_u8(s.class_index)
		b.put_u8(s.look)
		b.put_u8(s.number)
		b.put_u16(mini(s.kills, 65535))
		b.put_u16(mini(s.deaths, 65535))
		b.put_u16(mini(s.assists, 65535))
		b.put_u32(s.damage)
		b.put_u16(mini(s.played, 65535))
		b.put_u8(clampi(s.wait, 0, 255))
		Wire.put_text(b, s.name)
		if not s.is_bot:
			Wire.put_text(b, s.proof)
			Wire.put_text(b, s.stat_code)
	# Last, so that it gets all the room that's left.
	var worn := Wear.pack(hurt, LONGEST - b.get_position() - 2)
	b.put_u16(worn.size())
	b.put_data(worn)
	var raw := b.data_array
	raw[count_at] = count
	return raw


## Null if there's anything odd about it.
static func from_bytes(raw: PackedByteArray) -> Baton:
	if raw.size() < 40 or raw.size() > 4000:
		return null
	var b := Wire.reader(raw)
	if b.get_u8() != FORMAT:
		return null
	var t := Baton.new()
	t.gen = b.get_u8()
	t.server_name = Wire.clean_name(Wire.get_text(b))
	t.map_path = Wire.get_text(b)
	t.team_size = clampi(b.get_u8(), 1, GameConst.MAX_TEAM)
	t.bot_fill = clampi(b.get_u8(), 0, GameConst.MAX_TEAM)
	var flags := b.get_u8()
	t.bots = (flags & 1) != 0
	t.open_to_all = (flags & 2) != 0
	t.listed = (flags & 4) != 0
	t.bot_skill = clampi(b.get_u8(), 0, 2)
	t.score_limit = b.get_u16()
	t.time_limit_minutes = b.get_u16()
	t.code = Wire.get_text(b)
	t.game_id = Wire.get_text(b)
	t.places = Wire.get_text(b).left(200)
	if b.get_available_bytes() < 23:
		return null
	t.tick = b.get_u32() & 0x3FFFFFFF
	t.phase = clampi(b.get_u8(), 0, 1)
	t.phase_end_tick = b.get_u32() & 0x3FFFFFFF
	t.scores = [b.get_u16(), b.get_u16()]
	t.winner = clampi(b.get_8(), -1, 1)
	t.match_no = b.get_u16()
	t.match_began = b.get_u32() & 0x3FFFFFFF
	var bits := b.get_u16()
	if bits > MOST_BITS or b.get_available_bytes() <= bits:
		return null
	if bits > 0:
		t.wreck = b.get_data(bits)[1]
	var cars_long := b.get_u16()
	if cars_long > MOST_BITS or b.get_available_bytes() <= cars_long:
		return null
	if cars_long > 0:
		t.cars = b.get_data(cars_long)[1]
	for i in b.get_u8():
		if b.get_available_bytes() < 20:
			return null
		var s := Seat.new()
		s.id = b.get_u8()
		var f := b.get_u8()
		s.is_bot = (f & 1) != 0
		s.away = (f & 2) != 0
		s.deployed = (f & 4) != 0
		s.team = 1 if (f & 8) else 0
		s.home = f >> 4
		s.class_index = b.get_u8()
		s.look = b.get_u8() % GameConst.LOOKS
		s.number = b.get_u8()
		s.kills = b.get_u16()
		s.deaths = b.get_u16()
		s.assists = b.get_u16()
		s.damage = b.get_u32()
		s.played = b.get_u16()
		s.wait = b.get_u8()
		s.name = Wire.clean_text(Wire.get_text(b), 24)
		if not s.is_bot:
			s.proof = Wire.get_text(b)
			s.stat_code = PlayerCode.clean(Wire.get_text(b))
		t.seats.append(s)
	var worn := b.get_u16() if b.get_available_bytes() >= 2 else 0
	if worn > 0 and b.get_available_bytes() >= worn:
		t.hurt = Wear.unpack(b.get_data(worn)[1])
	if not MapList.has(t.map_path):
		return null
	return t if t.game_id.length() == 16 and t.game_id.is_valid_hex_number() else null
