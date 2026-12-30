class_name Loadout
extends RefCounted
## Guns, reloading, aiming and abilities. Shared by the server and the player's own game,
## like Movement.

const FIRE_BUFFER := 7 ## a click slightly before the gun is ready still counts
const HEAT_FADE := 4 ## how fast extra spread fades, in 1/100 degree per tick
const THROW_TICKS := 32 ## how long throwing a grenade keeps your hands busy
const THROW_LEAVES := 20 ## with this much of it left, the grenade leaves the hand
const PLACE_TICKS := 18 ## how long the hands are busy after putting down a claymore
# A grenade that's held in the hand, with the key for it: a click only lobs it, holding the button pulls it back.
const PULL_TICKS := 72 ## until it's all the way back
const TAKE_TICKS := 15 ## until it can leave the hand after taking it out
const HAND_TICKS := 20 ## how long the throw takes
const HAND_LEAVES := 14 ## with this much of it left, it leaves the hand


static func step(s: PlayerState, c: PlayerCmd, d: ClassDef, w: SimWorld, tick: int, ev: SimEvents) -> void:
	var pressed := c.buttons & ~s.buttons
	if s.fire_cd > 0:
		s.fire_cd -= 1
	if s.pistol_cd > 0:
		s.pistol_cd -= 1
	if s.melee_cd > 0:
		s.melee_cd -= 1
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

	# Nobody swims with a gun in the hands. It comes out again on the other side.
	var swims := Movement.swims(s, w)
	if swims:
		if s.holding and s.throw_t == 0:
			_put_away(s, d)
		_stop_reload(s)
		s.draw_t = d.weapon(s.slot).draw_ticks()

	# Switching between the weapons. That also puts a grenade away.
	var want := c.want()
	var to_grenade := want == GameConst.Slot.GRENADE
	if s.holding and s.throw_t == 0 and not to_grenade and (want != s.slot or s.picked):
		_put_away(s, d)
	if not swims or s.car_on or s.charging:
		_ability(s, c, pressed, d, w, ev)
	elif pressed & PlayerCmd.ABILITY:
		ev.ability_denied = true
	if not swims or s.throw_t > 0:
		_grenade(s, c, pressed, d, w, tick, ev)
	elif pressed & PlayerCmd.GRENADE:
		ev.no_grenade = true
	var hands_full := s.car_on or s.stow_t > 0 or s.throw_t > 0 or s.holding or swims
	if want != s.slot and not to_grenade and not hands_full:
		s.slot = want
		s.draw_t = d.weapon(want).draw_ticks()
		s.reload_t = 0
		s.closing = false
		s.pump = false
		s.aim_t = 0
		s.heat = 0
		s.swing_t = 0
		ev.switched = true
	var g := d.weapon(s.slot)

	if pressed & PlayerCmd.FIRE:
		s.fire_buffer = FIRE_BUFFER
	elif s.fire_buffer > 0:
		s.fire_buffer -= 1

	if s.reload_t > 0:
		_reload(s, pressed, g, ev)
	var cooling := s.cooling()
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
		s.swing_t = 0
		return
	if s.swing_t > 0:
		s.swing_t -= 1
		ev.struck = s.swing_t == 0
	var trigger := s.fire_buffer > 0 or (g.automatic and (c.buttons & PlayerCmd.FIRE) != 0)
	if trigger and s.reload_t == 0 and s.draw_t == 0 and cooling == 0 and s.loaded() > 0:
		var wait := g.fire_ticks(g.magazine - s.loaded())
		if g.kind == WeaponDef.Kind.SWING: # nothing to load, but a heavy one takes a moment to land
			s.swing_t = g.swing_ticks()
			ev.struck = s.swing_t == 0
		else:
			s.set_loaded(s.loaded() - 1)
		s.set_cooling(wait)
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


## The quick throw: the gun stays in one hand while the other one throws, so nothing else works meanwhile.
##
## With the key for the slot it's the other way around: the gun goes away and the grenade is in the hand
## until it's thrown, see _pull(). Then the last weapon comes back by itself.
##
## A claymore needs both hands. Either of the two takes it out, and a click puts it down.
static func _grenade(s: PlayerState, c: PlayerCmd, pressed: int, d: ClassDef, w: SimWorld, tick: int, ev: SimEvents) -> void:
	var asked := c.want() == GameConst.Slot.GRENADE
	if not asked:
		s.used_up = false
	var is_mine := d.grenade.kind == GrenadeDef.Kind.CLAYMORE
	if s.throw_t > 0:
		s.throw_t -= 1
		if not s.holding:
			ev.thrown = s.throw_t == THROW_LEAVES
			return
		ev.thrown = s.throw_t == HAND_LEAVES
		if s.throw_t == 0:
			s.used_up = asked
			_put_away(s, d)
		return
	if s.holding:
		if (is_mine and (pressed & PlayerCmd.GRENADE)) or s.charging or s.car_on or s.grenades <= 0:
			s.used_up = asked and not s.charging and not s.car_on
			_put_away(s, d)
		elif not is_mine:
			_pull(s, c, pressed, d, ev)
		elif pressed & PlayerCmd.FIRE:
			if not Claymore.find(s, c, w, tick):
				ev.no_spot = true
				return
			s.holding = false
			s.picked = false
			s.used_up = asked
			_use_grenade(s, d)
			s.throw_t = PLACE_TICKS
			ev.mine_placed = true
			ev.mine_at = Claymore.at
		return
	if s.car_on:
		return
	var quick := (pressed & PlayerCmd.GRENADE) != 0
	var take := asked and not s.used_up
	if not quick and not take:
		return
	if s.grenades <= 0:
		ev.no_grenade = true
		s.used_up = asked
		return
	if s.charging or s.stow_t > 0: # with the key it comes out as soon as the hands are free
		ev.no_grenade = quick
		return
	_stop_reload(s)
	if is_mine or take:
		s.holding = true
		s.picked = take
		s.pull_t = 0
		s.aim_t = 0
		if not is_mine:
			s.draw_t = TAKE_TICKS
		return
	_use_grenade(s, d)
	s.throws_special = false
	s.throw_t = THROW_TICKS
	ev.throw_started = true


## With a grenade in the hand: holding the button pulls it back, letting go throws it. Aiming calls it off.
static func _pull(s: PlayerState, c: PlayerCmd, pressed: int, d: ClassDef, ev: SimEvents) -> void:
	if pressed & PlayerCmd.GRENADE: # the quick throw works from here too, as strong as always
		s.pull_t = maxi(s.pull_t, d.grenade.quick_pull())
	elif pressed & PlayerCmd.AIM:
		ev.pull_ended = s.pull_t > 0
		s.pull_t = 0
		return
	elif s.pull_t == 0:
		if pressed & PlayerCmd.FIRE:
			s.pull_t = 1
			ev.pull_started = true
		return
	elif c.buttons & PlayerCmd.FIRE:
		s.pull_t = mini(s.pull_t + 1, PULL_TICKS)
		return
	if s.draw_t > 0:
		return
	_use_grenade(s, d)
	s.throws_special = false
	s.throw_t = HAND_TICKS
	ev.throw_started = true


## Is this throw out of the hand that held the grenade? Otherwise it's the quick one.
static func from_hand(s: PlayerState) -> bool:
	return s.holding and s.throw_t > 0


static func _put_away(s: PlayerState, d: ClassDef) -> void:
	s.holding = false
	s.picked = false
	s.pull_t = 0
	s.draw_t = d.weapon(s.slot).draw_ticks()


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
	if s.holding and d.ability_type != ClassDef.Ability.DECOY:
		# Hellfire is for the gun. After the others a grenade comes back when the hands are free.
		s.used_up = c.want() == GameConst.Slot.GRENADE and d.ability_type == ClassDef.Ability.HELLFIRE
		_put_away(s, d)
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


## How far this shot can stray, in degrees. For shotguns that is about the middle of the pellets, see WeaponDef.pattern.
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
