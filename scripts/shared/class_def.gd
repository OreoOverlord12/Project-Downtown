class_name ClassDef
extends Resource
## One playable class. Open classes/jim.tres (and the others) in Godot and change the
## numbers in the Inspector. Nobody has to touch code to rebalance the game.
##
## The host's numbers are sent to everyone who joins, so the host's version always wins.

enum Ability { RC_CAR, CHARGE, DECOY, HELLFIRE, MOLOTOV }

const MOST_NUMBERS := 400000 ## bytes; more than this from a host can't be right

@export var display_name := "Class"
@export_multiline var description := ""

@export_group("Body")
## Which character in the "models" folder to use.
@export var body := "jim"
## Hit points.
@export_range(1, 1000, 1) var health := 150
## Normal speed in meters per second.
@export_range(1.0, 20.0, 0.1) var walk_speed := 5.0
## Speed while holding sprint.
@export_range(1.0, 20.0, 0.1) var sprint_speed := 7.0
## Crouching while sprinting starts a slide.
@export var can_slide := true
## Size of the area bullets can hit. Bigger is easier to hit.
@export_range(0.2, 1.0, 0.01) var body_radius := 0.30
@export_range(1.0, 2.5, 0.01) var body_height := 1.80
@export_range(0.08, 0.4, 0.01) var head_radius := 0.14

@export_group("Guns")
## What players can choose from on the Weapons page. The first one is what everybody starts with.
@export var primaries: Array[WeaponDef] = []
@export var secondaries: Array[WeaponDef] = []
@export var melees: Array[WeaponDef] = []
@export var grenades: Array[GrenadeDef] = []

@export_group("Ability")
@export var ability_name := "Ability"
@export var ability_type := Ability.RC_CAR
@export_multiline var ability_text := ""
@export_range(0.0, 120.0, 0.5) var ability_cooldown := 12.0
## Seconds it has to charge when a match starts, or when somebody joins. After a death, what was
## left of the last cooldown goes on, see GameConst.DEATH_DISCOUNT.
@export_range(0.0, 120.0, 0.5) var ability_first_wait := 10.0
## Seconds it lasts: longest RC drive, charge length, how long Hellfire burns. The cooldown
## starts when it ends. Decoys stay until somebody shoots them, so theirs starts right away.
@export_range(0.0, 60.0, 0.1) var ability_duration := 1.5
## RC car: bomb damage. Charge: damage per person hit. Decoy: hit points. Hellfire: damage of a
## direct hit (a head shot always kills).
@export var ability_power := 80.0
## RC car: top speed. Charge: speed. Decoy: damage of each of its bullets.
## Hellfire: damage right next to where a bullet blows up.
@export var ability_speed := 11.0
## RC car and Hellfire: blast radius in meters. Charge: how hard people get shoved.
@export var ability_range := 4.0
## Decoy: how many copies run off at once.
@export_range(1, 5, 1) var ability_count := 1
## Charge: how fast the way he runs can be turned, in degrees per second. 0 means no limit.
@export_range(0.0, 720.0, 1.0) var ability_turn := 0.0
## Charge: how much damage you shrug off while it lasts. 0.667 means only a third gets through.
@export_range(0.0, 1.0, 0.001) var ability_armor := 0.0
## Hellfire: a shot through the scope that misses somebody's body by less than this many meters
## bends onto it. 0.1 is a hand's width. It never bends around cover.
@export_range(0.0, 0.5, 0.005) var homing_body := 0.0
## The same for the head, which also catches shots that would only have hit the body.
@export_range(0.0, 0.5, 0.005) var homing_head := 0.0
## Molotov: the bottle that gets thrown.
@export var ability_throws: GrenadeDef

# What one player picked from the lists above, see outfit()
var primary: WeaponDef
var secondary: WeaponDef
var melee: WeaponDef
var grenade: GrenadeDef
var main_pick := 0
var second_pick := 0
var melee_pick := 0
var nade_pick := 0

var _outfits: Dictionary[int, ClassDef] = {}


## This class with these weapons and this grenade. A pick that doesn't exist counts as the first one.
func outfit(main: int, second: int, nade: int, close := 0) -> ClassDef:
	main = main if main >= 0 and main < primaries.size() else 0
	second = second if second >= 0 and second < secondaries.size() else 0
	nade = nade if nade >= 0 and nade < grenades.size() else 0
	close = close if close >= 0 and close < melees.size() else 0
	var key := main | (second << 4) | (nade << 8) | (close << 12)
	var o: ClassDef = _outfits.get(key)
	if o == null:
		o = duplicate() as ClassDef
		o._carry(main, second, nade, close)
		_outfits[key] = o
	return o


func _carry(main: int, second: int, nade: int, close := 0) -> void:
	primary = primaries[main]
	secondary = secondaries[second]
	melee = melees[close]
	grenade = grenades[nade]
	main_pick = main
	second_pick = second
	melee_pick = close
	nade_pick = nade


## See GameConst.Slot. A grenade isn't a weapon in this sense.
func weapon(slot: int) -> WeaponDef:
	match slot:
		GameConst.Slot.MELEE: return melee
		GameConst.Slot.SECOND: return secondary
	return primary


## Every weapon this class can have, in the order of the slots.
func all_weapons() -> Array[WeaponDef]:
	return primaries + secondaries + melees


func cooldown_ticks() -> int:
	return roundi(ability_cooldown * GameConst.TICK_RATE)


func first_wait_ticks() -> int:
	return roundi(ability_first_wait * GameConst.TICK_RATE)


func duration_ticks() -> int:
	return maxi(1, roundi(ability_duration * GameConst.TICK_RATE))


## How far a charge can turn per tick, in the units of PlayerCmd.yaw_q.
func turn_step() -> int:
	return roundi(ability_turn / 360.0 * 65536.0 * GameConst.DT) if ability_turn > 0.0 else 32768


func height(crouch: float) -> float:
	return lerpf(body_height, body_height * 0.68, crouch)


## Everything the host needs to send so other players use the same numbers. Guns that several
## classes share are only in there once.
static func numbers(defs: Array[ClassDef]) -> Dictionary:
	var things: Array[Resource] = []
	var classes: Array[Dictionary] = []
	for d in defs:
		classes.append(_pack(d, things))
	var out: Array[Dictionary] = []
	var i := 0
	while i < things.size(): # a launcher adds its round to the list
		out.append(_pack(things[i], things))
		i += 1
	return {"classes": classes, "things": out}


static func pack_numbers(defs: Array[ClassDef]) -> PackedByteArray:
	return var_to_bytes(numbers(defs)).compress(FileAccess.COMPRESSION_GZIP)


## Takes over the host's numbers. Both sides have the same version of the game, so the lists are
## the same ones; anything that doesn't fit is left alone.
static func apply_numbers(defs: Array[ClassDef], raw: PackedByteArray) -> void:
	var all: Variant = bytes_to_var(raw.decompress_dynamic(MOST_NUMBERS, FileAccess.COMPRESSION_GZIP)) if raw.size() > 20 else null
	if not all is Dictionary or not (all as Dictionary).get("classes") is Array or not (all as Dictionary).get("things") is Array:
		return
	var classes: Array = all.classes
	var sent: Array = all.things
	var things: Array[Resource] = []
	for i in defs.size():
		_pack(defs[i], things)
		if i < classes.size() and classes[i] is Dictionary:
			_unpack(defs[i], classes[i])
		defs[i]._outfits.clear()
	var k := 0
	while k < things.size():
		_pack(things[k], things)
		if k < sent.size() and sent[k] is Dictionary:
			_unpack(things[k], sent[k])
		k += 1
	for d in defs:
		d._carry(0, 0, 0)


## A short code for all the numbers of all classes and guns together, so the logbook can tell
## whether two matches were played by the same ones.
static func numbers_code(defs: Array[ClassDef]) -> String:
	return "%08x" % (JSON.stringify(numbers(defs), "", true).hash() & 0xFFFFFFFF)


static func _fields(r: Resource) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in r.get_script().get_script_property_list():
		if (int(p.usage) & PROPERTY_USAGE_STORAGE) and (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE):
			out.append(p)
	return out


## All numbers and texts of one file. Guns and grenades in it become their place in "things".
static func _pack(r: Resource, things: Array[Resource]) -> Dictionary:
	var out := {}
	for p in _fields(r):
		var v: Variant = r.get(p.name)
		if v is WeaponDef or v is GrenadeDef:
			out[p.name] = _place(v, things)
		elif v is Array:
			var places: Array[int] = []
			for q: Resource in v:
				places.append(_place(q, things))
			out[p.name] = places
		elif not v is Object:
			out[p.name] = v
	return out


static func _place(r: Resource, things: Array[Resource]) -> int:
	if not things.has(r):
		things.append(r)
	return things.find(r)


static func _unpack(r: Resource, values: Dictionary) -> void:
	for p in _fields(r):
		var now: Variant = r.get(p.name)
		if now is Resource or now is Array or now is String or int(p.type) == TYPE_OBJECT:
			continue # what it is made of never changes, only the numbers
		if values.has(p.name) and typeof(values[p.name]) == int(p.type):
			r.set(p.name, _sane(values[p.name], p))


## Numbers from someone else's computer stay inside the limits written above every setting.
static func _sane(v: Variant, p: Dictionary) -> Variant:
	if not (v is float or v is int):
		return v
	var low := 0.0
	var high := 1000.0
	if int(p.hint) == PROPERTY_HINT_RANGE:
		var parts := String(p.hint_string).split(",")
		low = float(parts[0])
		high = float(parts[1])
	elif int(p.hint) == PROPERTY_HINT_ENUM:
		high = String(p.hint_string).split(",").size() - 1
	if v is float:
		return clampf(v, low, high) if is_finite(v) else low
	return clampi(v, int(low), int(high))


## Loads fresh copies of all classes, so host values never overwrite the files. A gun that several
## classes have is the same copy for all of them.
static func load_all() -> Array[ClassDef]:
	var out: Array[ClassDef] = []
	var copies: Dictionary[Resource, Resource] = {}
	for path in GameConst.class_paths():
		var d := (load(path) as ClassDef).duplicate() as ClassDef
		var mains: Array[WeaponDef] = []
		var seconds: Array[WeaponDef] = []
		var close: Array[WeaponDef] = []
		var nades: Array[GrenadeDef] = []
		for w in d.primaries:
			mains.append(_copy(w, copies) as WeaponDef)
		for w in d.secondaries:
			seconds.append(_copy(w, copies) as WeaponDef)
		for w in d.melees:
			close.append(_copy(w, copies) as WeaponDef)
		for g in d.grenades:
			nades.append(_copy(g, copies) as GrenadeDef)
		d.primaries = mains
		d.secondaries = seconds
		d.melees = close
		d.grenades = nades
		if d.ability_throws != null:
			d.ability_throws = _copy(d.ability_throws, copies) as GrenadeDef
		d._carry(0, 0, 0)
		out.append(d)
	return out


static func _copy(r: Resource, copies: Dictionary[Resource, Resource]) -> Resource:
	if not copies.has(r):
		var c := r.duplicate()
		if c is WeaponDef and (c as WeaponDef).shell != null:
			(c as WeaponDef).shell = _copy((c as WeaponDef).shell, copies) as GrenadeDef
		copies[r] = c
	return copies[r]
