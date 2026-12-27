class_name PlayerState
extends RefCounted
## Everything about a player that their own game predicts ahead of the server.
## The server sends its version back; if they differ, the server's version wins.

var team := 0
var pos := Vector3.ZERO ## feet
var vel := Vector3.ZERO
var on_ground := false
var buttons := 0 ## last tick's buttons, to notice new presses
var coyote := 0
var jump_buffer := 0
var crouch := 0 ## 0 = standing .. CROUCH_TICKS = all the way down
var sprinting := false
var slides := false ## whether this player can slide at all: some classes and all bots don't
var slide_t := 0 ## ticks left of a slide
var slide_wait := 0 ## ticks until the next one can begin
var slide_left := 0 ## ticks left to begin one after sprinting
var taper := 0 ## ticks in which the speed of sprinting still fades after letting go of it

var slot := 0 ## GameConst.Slot: the main gun, the second weapon or the melee one. A grenade is in "holding"
var ammo := 0 ## in the main gun
var pistol_ammo := 0
var draw_t := 0 ## ticks until what we switched to is ready
var fire_cd := 0 ## main gun
var pistol_cd := 0
var melee_cd := 0
var swing_t := 0 ## ticks until a heavy swing lands
var fire_buffer := 0
var reload_t := 0
var closing := false ## shells are in, the gun is coming back up
var pump := false ## the gun was completely empty, so it needs a pump before the next shot
var aim_t := 0 ## how far the sights are up, in ticks
var heat := 0 ## extra spread from sustained fire, in 1/100 degree

var grenades := 0
var grenade_t := 0 ## ticks until there is a new one
var throw_t := 0 ## ticks left of throwing one; it leaves the hand on the way
var throws_special := false ## it's Carl's Molotov
var holding := false ## a grenade is in the hand, ready to be thrown, or the claymore to be put down
var picked := false ## it was taken out with the key for it, so it goes away with the key of something else
var used_up := false ## that key was for one that is gone now. Another one takes another press
var pull_t := 0 ## how far the grenade is pulled back, in ticks

var ability_cd := 0
var ability_t := 0 ## time left of a running ability

# Bob's charge
var charging := false
var charge_yaw := 0 ## which way he runs, 0..65535 like in PlayerCmd
var charge_blocked := 0

# Jim's RC car
var car_on := false
var car_pos := Vector3.ZERO
var car_vel := Vector3.ZERO
var car_yaw := 0.0
var car_ground := false
var stow_t := 0 ## putting the controller away


func reset(p_pos: Vector3, d: ClassDef, p_team: int) -> void:
	team = p_team
	pos = p_pos
	vel = Vector3.ZERO
	on_ground = false
	buttons = PlayerCmd.ALL & ~PlayerCmd.SLOTS # nothing counts as a fresh press until it is released once
	coyote = 0
	jump_buffer = 0
	crouch = 0
	sprinting = false
	slides = d.can_slide
	slide_t = 0
	slide_wait = 0
	slide_left = 0
	taper = 0
	slot = 0
	ammo = d.primary.magazine
	pistol_ammo = d.secondary.magazine
	draw_t = 0
	fire_cd = 0
	pistol_cd = 0
	melee_cd = 0
	swing_t = 0
	fire_buffer = 0
	reload_t = 0
	closing = false
	pump = false
	aim_t = 0
	heat = 0
	grenades = d.grenade.count if d.grenade != null else 0
	grenade_t = 0
	throw_t = 0
	throws_special = false
	holding = false
	picked = false
	used_up = false
	pull_t = 0
	ability_cd = d.first_wait_ticks()
	ability_t = 0
	charging = false
	charge_yaw = 0
	charge_blocked = 0
	car_on = false
	car_pos = Vector3.ZERO
	car_vel = Vector3.ZERO
	car_yaw = 0.0
	car_ground = false
	stow_t = 0


func copy_from(o: PlayerState) -> void:
	team = o.team
	pos = o.pos
	vel = o.vel
	on_ground = o.on_ground
	buttons = o.buttons
	coyote = o.coyote
	jump_buffer = o.jump_buffer
	crouch = o.crouch
	sprinting = o.sprinting
	slides = o.slides
	slide_t = o.slide_t
	slide_wait = o.slide_wait
	slide_left = o.slide_left
	taper = o.taper
	slot = o.slot
	ammo = o.ammo
	pistol_ammo = o.pistol_ammo
	draw_t = o.draw_t
	fire_cd = o.fire_cd
	pistol_cd = o.pistol_cd
	melee_cd = o.melee_cd
	swing_t = o.swing_t
	fire_buffer = o.fire_buffer
	reload_t = o.reload_t
	closing = o.closing
	pump = o.pump
	aim_t = o.aim_t
	heat = o.heat
	grenades = o.grenades
	grenade_t = o.grenade_t
	throw_t = o.throw_t
	throws_special = o.throws_special
	holding = o.holding
	picked = o.picked
	used_up = o.used_up
	pull_t = o.pull_t
	ability_cd = o.ability_cd
	ability_t = o.ability_t
	charging = o.charging
	charge_yaw = o.charge_yaw
	charge_blocked = o.charge_blocked
	car_on = o.car_on
	car_pos = o.car_pos
	car_vel = o.car_vel
	car_yaw = o.car_yaw
	car_ground = o.car_ground
	stow_t = o.stow_t


## Rounds in what's in the hands. A melee weapon always has one.
func loaded() -> int:
	match slot:
		GameConst.Slot.MELEE: return 1
		GameConst.Slot.SECOND: return pistol_ammo
	return ammo


func set_loaded(n: int) -> void:
	match slot:
		GameConst.Slot.MELEE: pass
		GameConst.Slot.SECOND: pistol_ammo = n
		_: ammo = n


## Ticks until what's in the hands can be used again.
func cooling() -> int:
	match slot:
		GameConst.Slot.MELEE: return melee_cd
		GameConst.Slot.SECOND: return pistol_cd
	return fire_cd


func set_cooling(ticks: int) -> void:
	match slot:
		GameConst.Slot.MELEE: melee_cd = ticks
		GameConst.Slot.SECOND: pistol_cd = ticks
		_: fire_cd = ticks


## How far a grenade is pulled back: 0 = in front of the body, 1 = all the way.
func pulled() -> float:
	return clampf(float(pull_t) / Loadout.PULL_TICKS, 0.0, 1.0)


func eye() -> Vector3:
	return pos + Vector3(0.0, GameConst.eye_height(crouch), 0.0)


## 0 = gun at the hip, 1 = looking straight down the sights.
func aim_amount(w: WeaponDef) -> float:
	return clampf(float(aim_t) / w.aim_ticks(), 0.0, 1.0)


## What everybody else can see us doing: the F_ flags in Protocol.
func shown_flags() -> int:
	var flags := Protocol.F_ALIVE
	if on_ground: flags |= Protocol.F_GROUND
	if reload_t > 0: flags |= Protocol.F_RELOAD
	if aim_t > 4: flags |= Protocol.F_AIM
	if sprinting: flags |= Protocol.F_SPRINT
	if slot == GameConst.Slot.SECOND: flags |= Protocol.F_PISTOL
	if slot == GameConst.Slot.MELEE: flags |= Protocol.F_MELEE
	if charging: flags |= Protocol.F_CHARGE
	if car_on: flags |= Protocol.F_CAR
	if slide_t > 0: flags |= Protocol.F_SLIDE
	if holding: flags |= Protocol.F_HOLDING | (roundi(pulled() * Protocol.F_PULL_BITS) << Protocol.F_PULL_SHIFT)
	return flags


func write(b: StreamPeerBuffer) -> void:
	Wire.put_vec3(b, pos)
	Wire.put_vec3(b, vel)
	b.put_u16((1 if on_ground else 0) | (2 if sprinting else 0) | (4 if slot & 1 else 0) | (8 if charging else 0) | (16 if car_on else 0) | (32 if car_ground else 0) | (64 if team == 1 else 0)
		| (128 if closing else 0) | (256 if pump else 0) | (512 if slides else 0)
		| (1024 if holding else 0) | (2048 if throws_special else 0) | (4096 if slot & 2 else 0) | (8192 if picked else 0) | (16384 if used_up else 0))
	b.put_u16(buttons)
	b.put_u8(coyote)
	b.put_u8(jump_buffer)
	b.put_u8(crouch)
	b.put_u8(slide_t)
	b.put_u8(slide_wait)
	b.put_u8(slide_left)
	b.put_u8(taper)
	b.put_u8(ammo)
	b.put_u8(pistol_ammo)
	b.put_u8(mini(draw_t, 255))
	b.put_u16(fire_cd)
	b.put_u16(pistol_cd)
	b.put_u16(melee_cd)
	b.put_u8(swing_t)
	b.put_u8(fire_buffer)
	b.put_u16(reload_t)
	b.put_u8(aim_t)
	b.put_u16(heat)
	b.put_u8(grenades)
	b.put_u16(grenade_t)
	b.put_u8(throw_t)
	b.put_u8(pull_t)
	b.put_u16(ability_cd)
	b.put_u16(ability_t)
	b.put_u8(charge_blocked)
	b.put_u16(charge_yaw)
	b.put_u8(stow_t)
	if car_on:
		Wire.put_vec3(b, car_pos)
		Wire.put_vec3(b, car_vel)
		b.put_float(car_yaw)


func read(b: StreamPeerBuffer) -> void:
	pos = Wire.get_vec3(b)
	vel = Wire.get_vec3(b)
	var flags := b.get_u16()
	on_ground = (flags & 1) != 0
	sprinting = (flags & 2) != 0
	slot = mini((1 if (flags & 4) else 0) | (2 if (flags & 4096) else 0), GameConst.Slot.MELEE)
	charging = (flags & 8) != 0
	car_on = (flags & 16) != 0
	car_ground = (flags & 32) != 0
	team = 1 if (flags & 64) else 0
	closing = (flags & 128) != 0
	pump = (flags & 256) != 0
	slides = (flags & 512) != 0
	holding = (flags & 1024) != 0
	throws_special = (flags & 2048) != 0
	picked = (flags & 8192) != 0
	used_up = (flags & 16384) != 0
	buttons = b.get_u16()
	coyote = b.get_u8()
	jump_buffer = b.get_u8()
	crouch = b.get_u8()
	slide_t = b.get_u8()
	slide_wait = b.get_u8()
	slide_left = b.get_u8()
	taper = b.get_u8()
	ammo = b.get_u8()
	pistol_ammo = b.get_u8()
	draw_t = b.get_u8()
	fire_cd = b.get_u16()
	pistol_cd = b.get_u16()
	melee_cd = b.get_u16()
	swing_t = b.get_u8()
	fire_buffer = b.get_u8()
	reload_t = b.get_u16()
	aim_t = b.get_u8()
	heat = b.get_u16()
	grenades = b.get_u8()
	grenade_t = b.get_u16()
	throw_t = b.get_u8()
	pull_t = b.get_u8()
	ability_cd = b.get_u16()
	ability_t = b.get_u16()
	charge_blocked = b.get_u8()
	charge_yaw = b.get_u16()
	stow_t = b.get_u8()
	if car_on:
		car_pos = Wire.get_vec3(b)
		car_vel = Wire.get_vec3(b)
		car_yaw = b.get_float()


## True when the prediction was close enough that nothing needs correcting.
func matches(o: PlayerState) -> bool:
	return pos.distance_squared_to(o.pos) < 0.0001 \
		and vel.distance_squared_to(o.vel) < 0.01 \
		and on_ground == o.on_ground and crouch == o.crouch and sprinting == o.sprinting and slide_t == o.slide_t and slide_wait == o.slide_wait and slide_left == o.slide_left and taper == o.taper \
		and slot == o.slot and draw_t == o.draw_t \
		and ammo == o.ammo and pistol_ammo == o.pistol_ammo \
		and fire_cd == o.fire_cd and pistol_cd == o.pistol_cd and melee_cd == o.melee_cd and swing_t == o.swing_t and stow_t == o.stow_t and reload_t == o.reload_t and closing == o.closing and pump == o.pump and aim_t == o.aim_t and heat == o.heat \
		and grenades == o.grenades and grenade_t == o.grenade_t and throw_t == o.throw_t and throws_special == o.throws_special and holding == o.holding \
		and picked == o.picked and used_up == o.used_up and pull_t == o.pull_t \
		and ability_cd == o.ability_cd and ability_t == o.ability_t \
		and charging == o.charging and charge_yaw == o.charge_yaw and car_on == o.car_on \
		and (not car_on or (car_pos.distance_squared_to(o.car_pos) < 0.0004 and absf(wrapf(car_yaw - o.car_yaw, -PI, PI)) < 0.02))


## Which values differ, for tracking down prediction mistakes.
func difference(o: PlayerState) -> String:
	var out: Array[String] = []
	for p in get_property_list():
		if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var a: Variant = get(p.name)
			var b: Variant = o.get(p.name)
			var same: bool = (a as Vector3).distance_to(b) < 0.01 if a is Vector3 else (absf(a - b) < 0.001 if a is float else a == b)
			if not same:
				out.append("%s %s should be %s" % [p.name, a, b])
	return ", ".join(out)
