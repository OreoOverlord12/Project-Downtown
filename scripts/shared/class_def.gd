class_name ClassDef
extends Resource
## One playable class. Open classes/jim.tres (and the others) in Godot and change the
## numbers in the Inspector. Nobody has to touch code to rebalance the game.
##
## The host's numbers are sent to everyone who joins, so the host's version always wins.

enum Ability { RC_CAR, CHARGE, DECOY, HELLFIRE }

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
@export var primary: WeaponDef
@export var secondary: WeaponDef
@export var grenade: GrenadeDef

@export_group("Ability")
@export var ability_name := "Ability"
@export var ability_type := Ability.RC_CAR
@export_multiline var ability_text := ""
@export_range(0.0, 120.0, 0.5) var ability_cooldown := 12.0
## Seconds it has to charge after every spawn before it can be used for the first time.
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


func weapon(slot: int) -> WeaponDef:
	return secondary if slot == 1 else primary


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


## Everything the host needs to send so other players use the same numbers.
func to_dict() -> Dictionary:
	return _pack(self)


func apply_dict(values: Dictionary) -> void:
	_unpack(self, values)


## A short code for all the numbers of all classes and guns together, so the logbook can tell
## whether two matches were played by the same ones.
static func numbers_code(defs: Array[ClassDef]) -> String:
	var all: Array[String] = []
	for d in defs:
		all.append(JSON.stringify(d.to_dict(), "", true))
	return "%08x" % ("\n".join(all).hash() & 0xFFFFFFFF)


static func _fields(r: Resource) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in r.get_script().get_script_property_list():
		if (int(p.usage) & PROPERTY_USAGE_STORAGE) and (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE):
			out.append(p)
	return out


static func _pack(r: Resource) -> Dictionary:
	var out := {}
	for p in _fields(r):
		var v: Variant = r.get(p.name)
		if v is WeaponDef or v is GrenadeDef:
			out[p.name] = _pack(v)
		elif not v is Object:
			out[p.name] = v
	return out


static func _unpack(r: Resource, values: Dictionary) -> void:
	for p in _fields(r):
		if not values.has(p.name):
			continue
		var v: Variant = values[p.name]
		if r.get(p.name) is WeaponDef or r.get(p.name) is GrenadeDef:
			if v is Dictionary:
				_unpack(r.get(p.name), v)
		elif typeof(v) == int(p.type):
			r.set(p.name, _sane(v, p))


## Numbers from someone else's computer stay inside the limits written above every setting.
static func _sane(v: Variant, p: Dictionary) -> Variant:
	if v is String:
		return (v as String).left(400)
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


## Loads fresh copies of all classes, so host values never overwrite the files.
static func load_all() -> Array[ClassDef]:
	var out: Array[ClassDef] = []
	for path in GameConst.class_paths():
		var d := (load(path) as ClassDef).duplicate() as ClassDef
		d.primary = d.primary.duplicate() as WeaponDef
		d.secondary = d.secondary.duplicate() as WeaponDef
		d.grenade = d.grenade.duplicate() as GrenadeDef if d.grenade != null else GrenadeDef.new()
		out.append(d)
	return out
