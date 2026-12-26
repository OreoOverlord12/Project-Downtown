class_name Loadout
extends RefCounted
## Guns, reloading, aiming and abilities. Shared by the server and the player's own game,
## like Movement.

const FIRE_BUFFER := 7 ## a click slightly before the gun is ready still counts
const HEAT_FADE := 4 ## how fast extra spread fades, in 1/100 degree per tick
const THROW_TICKS := 32 ## how long throwing a grenade keeps your hands busy
const THROW_LEAVES := 20 ## with this much of it left, the grenade leaves the hand
const PLACE_TICKS := 18 ## how long the hands are busy after putting down a claymore


static func step(s: PlayerState, c: PlayerCmd, d: ClassDef, w: SimWorld, tick: int, ev: SimEvents) -> void:
	var pressed := c.buttons & ~s.buttons
	if s.fire_cd > 0:
		s.fire_cd -= 1
	if s.pistol_cd > 0:
		s.pistol_cd -= 1
	if s.draw_t > 0:
		s.draw_t -= 1
	if s.stow_t > 0:
		s.stow_t -= 1
		if s.stow_t == 0:
			s.draw_t = d.weapon(s.slot).draw_ticks()
	s.heat = maxi(s.heat - HEAT_FADE, 0)
	# The cooldown only starts once the ability is over.
	if s.ability_t > 0:
		s.ability_t -= 1
	elif s.ability_cd > 0:
		s.ability_cd -= 1
	if s.grenade_t > 0:
		s.grenade_t -= 1
		if s.grenade_t == 0 and s.grenades < d.grenade.count:
			s.grenades += 1
			s.grenade_t = d.grenade.again_ticks() if s.grenades < d.grenade.count else 0
			ev.grenade_back = true

	# Switching between the main gun and the second one. That also puts a claymore away.
	var want := 1 if (c.buttons & PlayerCmd.PISTOL) else 0
	if want != s.slot:
		s.holding = false
	_ability(s, c, pressed, d, w, ev)
	_grenade(s, c, pressed, d, w, tick, ev)
	var hands_full := s.car_on or s.stow_t > 0 or s.throw_t > 0 or s.holding
	if want != s.slot and not hands_full:
		s.slot = want
		s.draw_t = d.weapon(want).draw_ticks()
		s.reload_t = 0
		s.closing = false
		s.pump = false
		s.aim_t = 0
		s.heat = 0
		ev.switched = true
	var g := d.weapon(s.slot)

	if pressed & PlayerCmd.FIRE:
		s.fire_buffer = FIRE_BUFFER
	elif s.fire_buffer > 0:
		s.fire_buffer -= 1

	if s.reload_t > 0:
		_reload(s, pressed, g, ev)
	var cooling := s.pistol_cd if s.slot == 1 else s.fire_cd
	if s.reload_t == 0 and s.loaded() < g.magazine and s.draw_t == 0 and not hands_full:
		if (pressed & PlayerCmd.RELOAD) or (s.loaded() == 0 and cooling == 0):
			s.reload_t = g.reload_ticks() + g.tip_ticks() if g.one_at_a_time else g.whole_ticks(s.loaded())
			s.closing = false
			s.pump = g.pumped and s.loaded() == 0
			ev.reload_started = true

	if (c.buttons & PlayerCmd.AIM) and s.reload_t == 0 and s.draw_t == 0 and not hands_full and not s.charging and g.kind != WeaponDef.Kind.SWING:
		s.aim_t = mini(s.aim_t + 1, g.aim_ticks())
	else:
		s.aim_t = maxi(s.aim_t - 2, 0)

	if hands_full or s.charging:
		s.fire_buffer = 0
		return
	var trigger := s.fire_buffer > 0 or (g.automatic and (c.buttons & PlayerCmd.FIRE) != 0)
	if trigger and s.reload_t == 0 and s.draw_t == 0 and cooling == 0 and s.loaded() > 0:
		var wait := g.fire_ticks(g.magazine - s.loaded())
		if g.kind != WeaponDef.Kind.SWING:
			s.set_loaded(s.loaded() - 1)
		if s.slot == 1:
			s.pistol_cd = wait
		else:
			s.fire_cd = wait
		s.fire_buffer = 0
		ev.fired = true
		ev.spread = spread_degrees(s, g)
		s.heat = mini(s.heat + roundi(g.bloom * 100.0), roundi(g.bloom_limit * 100.0))
	elif (pressed & PlayerCmd.FIRE) and s.reload_t > 0 and not s.closing:
		ev.dry_fire = true


## Most guns change the whole magazine at the end. Bob's shotgun and the revolver take one after another,
## and pulling the trigger stops that early.
static func _reload(s: PlayerState, pressed: int, g: WeaponDef, ev: SimEvents) -> void:
	if g.one_at_a_time and not s.closing and (pressed & PlayerCmd.FIRE) and s.loaded() > 0:
		_close(s, g, ev)
		s.fire_buffer = s.reload_t + 2 # that click still counts once the gun is up
		return
	s.reload_t -= 1
	if s.reload_t > 0:
		return
	if not g.one_at_a_time:
		s.set_loaded(g.magazine)
		ev.reload_finished = true
	elif s.closing:
		s.closing = false
		s.pump = false
		ev.reload_finished = true
	else:
		s.set_loaded(s.loaded() + 1)
		ev.shell_in = true
		if s.loaded() < g.magazine:
			s.reload_t = g.reload_ticks()
		else:
			_close(s, g, ev)


static func _close(s: PlayerState, g: WeaponDef, ev: SimEvents) -> void:
	s.closing = true
	s.reload_t = g.close_ticks(s.pump)
	ev.pumped = s.pump


## The gun stays in one hand while the other one throws, so nothing else works meanwhile. A
## claymore needs both hands: the first press takes it out, a click puts it down.
static func _grenade(s: PlayerState, c: PlayerCmd, pressed: int, d: ClassDef, w: SimWorld, tick: int, ev: SimEvents) -> void:
	if s.throw_t > 0:
		s.throw_t -= 1
		ev.thrown = s.throw_t == THROW_LEAVES
		return
	if s.holding:
		if (pressed & PlayerCmd.GRENADE) or s.charging or s.car_on or s.grenades <= 0:
			s.holding = false
			s.draw_t = d.weapon(s.slot).draw_ticks()
			ev.mine_away = true
		elif pressed & PlayerCmd.FIRE:
			if not Claymore.find(s, c, w, tick):
				ev.no_spot = true
				return
			s.holding = false
			_use_grenade(s, d)
			s.throw_t = PLACE_TICKS
			ev.mine_placed = true
			ev.mine_at = Claymore.at
		return
	if not (pressed & PlayerCmd.GRENADE) or s.car_on:
		return
	if s.grenades <= 0 or s.charging or s.stow_t > 0:
		ev.no_grenade = true
		return
	_stop_reload(s)
	if d.grenade.kind == GrenadeDef.Kind.CLAYMORE:
		s.holding = true
		s.aim_t = 0
		ev.mine_out = true
		return
	_use_grenade(s, d)
	s.throws_special = false
	s.throw_t = THROW_TICKS
	ev.throw_started = true


static func _use_grenade(s: PlayerState, d: ClassDef) -> void:
	s.grenades -= 1
	if s.grenade_t == 0:
		s.grenade_t = d.grenade.again_ticks()


static func _stop_reload(s: PlayerState) -> void:
	s.reload_t = 0
	s.closing = false
	s.pump = false


static func _ability(s: PlayerState, c: PlayerCmd, pressed: int, d: ClassDef, w: SimWorld, ev: SimEvents) -> void:
	var press := (pressed & PlayerCmd.ABILITY) != 0
	if d.ability_type == ClassDef.Ability.RC_CAR and s.car_on:
		if press or (pressed & PlayerCmd.FIRE) or s.ability_t == 0:
			RcCar.stop(s, d)
			ev.car_boom = true
		return
	if s.charging:
		if s.ability_t == 0:
			s.charging = false
			s.charge_blocked = 0
			ev.charge_ended = true
		return
	if not press:
		return
	if s.ability_cd > 0 or s.stow_t > 0 or s.throw_t > 0:
		ev.ability_denied = true
		return
	if d.ability_type == ClassDef.Ability.CHARGE and not s.on_ground and s.coyote == 0:
		ev.ability_denied = true # not out of a jump
		return
	s.ability_t = d.duration_ticks()
	s.ability_cd = d.cooldown_ticks()
	if s.holding:
		s.holding = false
		s.draw_t = d.weapon(s.slot).draw_ticks()
	match d.ability_type:
		ClassDef.Ability.RC_CAR:
			RcCar.start(s, c.yaw(), w)
			_stop_reload(s)
			s.aim_t = 0
			ev.car_started = true
		ClassDef.Ability.CHARGE:
			s.charging = true
			s.charge_yaw = c.yaw_q
			s.charge_blocked = 0
			s.aim_t = 0
			ev.charge_started = true
			if s.ammo == 0:
				s.ammo = 1 # one for the end of the run
				ev.refilled = true
				if s.slot == 0:
					_stop_reload(s)
		ClassDef.Ability.MOLOTOV:
			s.throws_special = true
			s.throw_t = THROW_TICKS
			_stop_reload(s)
			ev.throw_started = true
		ClassDef.Ability.DECOY:
			ev.decoy = true
		ClassDef.Ability.HELLFIRE:
			ev.hellfire = true


## How far this shot can stray, in degrees.
static func spread_degrees(s: PlayerState, g: WeaponDef) -> float:
	var hip := g.hip_spread
	var aimed := g.aim_spread
	if not s.on_ground:
		hip *= GameConst.SPREAD_AIR
		aimed = aimed * GameConst.SPREAD_AIR + 0.4
	elif s.sprinting:
		hip *= GameConst.SPREAD_SPRINT
	elif s.vel.x * s.vel.x + s.vel.z * s.vel.z > 2.0:
		hip *= GameConst.SPREAD_MOVE
	var steady := lerpf(1.0, GameConst.SPREAD_CROUCH, GameConst.crouch_amount(s.crouch)) if s.slide_t == 0 else 1.0
	var up := s.aim_amount(g)
	return lerpf(hip, aimed, up * up) * steady + s.heat * 0.01 * lerpf(1.0, 0.6, up) * steady


## James's Hellfire: does the bullet that was just fired explode? Only those of his main gun do.
static func bullets_explode(s: PlayerState, d: ClassDef) -> bool:
	return d.ability_type == ClassDef.Ability.HELLFIRE and s.ability_t > 0 and s.slot == 0


## Those bullets also bend a little, but only with an eye at the scope.
static func bullets_bend(s: PlayerState, d: ClassDef) -> bool:
	var g := d.weapon(s.slot)
	return bullets_explode(s, d) and g.scope and g.pellets == 1 and s.aim_amount(g) > 0.9
