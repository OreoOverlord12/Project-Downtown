class_name Movement
extends RefCounted
## How players move. The player's own game runs this instantly when they press a key, and
## the server runs the exact same code to decide what really happened.
##
## Everything here must depend only on the arguments - no randomness, no clocks.

static var _m := Mover.new()


static func step(s: PlayerState, c: PlayerCmd, d: ClassDef, w: SimWorld, _tick: int, ev: SimEvents) -> void:
	var pressed := c.buttons & ~s.buttons
	var m := _m
	m.pos = s.pos
	m.vel = s.vel
	m.on_ground = s.on_ground
	m.step_height = GameConst.STEP_HEIGHT

	# While driving the RC car, the player just stands there.
	var driving := s.car_on or s.stow_t > 0

	# How far up the water is, measured from the feet. Where it's too deep to stand, it carries them.
	var level := w.water_at(s.pos)
	var deep := level - s.pos.y
	if m.on_ground and deep > GameConst.FLOAT + 0.03:
		m.on_ground = false
		s.coyote = 0
	var swimming := not m.on_ground and deep > GameConst.FLOAT - 0.2
	if s.charging and swimming:
		s.charging = false
		s.ability_t = 0
		s.charge_blocked = 0
		ev.charge_ended = true
	var wade := lerpf(1.0, GameConst.WADE_SPEED, clampf((deep - GameConst.WADE_FROM) / (GameConst.FLOAT - GameConst.WADE_FROM), 0.0, 1.0))

	# Which way does the player want to go?
	var wish := Vector3.ZERO
	var amount := 0.0
	if not driving:
		wish = Vector3(c.move_x / 127.0, 0.0, -c.move_y / 127.0)
		amount = wish.length()
		if amount > 1.0:
			wish /= amount
			amount = 1.0
		elif amount > 0.001:
			wish /= amount
		wish = wish.rotated(Vector3.UP, c.yaw())
	_slide(s, c, pressed, d, m, wish, driving, deep > GameConst.WADE_FROM, ev)
	_crouch(s, c, w, wish, deep)

	# Sprinting only works forwards, standing up, and not while aiming.
	var gun := d.weapon(s.slot)
	var aiming := (c.buttons & PlayerCmd.AIM) != 0 and s.reload_t == 0 and s.draw_t == 0 and not s.holding and gun.kind != WeaponDef.Kind.SWING
	s.sprinting = (c.buttons & PlayerCmd.SPRINT) != 0 and c.move_y > 40 and absi(c.move_x) <= c.move_y + 10 \
		and not aiming and s.crouch == 0 and not driving and not s.charging and deep < 0.7

	# Letting go of sprint slows down bit by bit. A slide can still begin for a while.
	if s.sprinting:
		s.taper = GameConst.TAPER_TICKS
		s.slide_left = GameConst.SLIDE_WINDOW
	elif s.taper > 0:
		s.taper = s.taper - 1 if c.move_y > 40 and absi(c.move_x) <= c.move_y + 10 and not aiming and s.crouch == 0 and not driving and not s.charging else 0

	var speed := lerpf(d.walk_speed, d.sprint_speed, float(s.taper) / GameConst.TAPER_TICKS) * carry_speed(s, d)
	speed *= lerpf(1.0, GameConst.CROUCH_SPEED, GameConst.crouch_amount(s.crouch))
	speed *= lerpf(1.0, gun.aim_speed, s.aim_amount(gun))
	speed *= wade
	if swimming:
		speed = d.walk_speed * GameConst.SWIM_SPEED
	speed *= amount

	# A blast threw us upwards: we're airborne now.
	if m.on_ground and m.vel.y > 1.5:
		m.on_ground = false
		s.coyote = 0

	# Jumping. Pressing slightly early, or just after running off an edge, still counts.
	if s.charging or deep > 1.0:
		s.jump_buffer = 0 # no jumping while charging, or up to the chest in water
	elif (pressed & PlayerCmd.JUMP) and not driving:
		s.jump_buffer = GameConst.JUMP_BUFFER_TICKS
	elif s.jump_buffer > 0:
		s.jump_buffer -= 1
	if m.on_ground:
		s.coyote = GameConst.COYOTE_TICKS
	elif s.coyote > 0:
		s.coyote -= 1
	if s.jump_buffer > 0 and s.coyote > 0:
		m.vel.y = GameConst.JUMP_SPEED * (1.0 - 0.4 * clampf(deep, 0.0, 1.0))
		m.on_ground = false
		s.coyote = 0
		s.jump_buffer = 0
		s.slide_t = 0
		ev.jumped = true
	if deep > 0.4 and (c.buttons & PlayerCmd.JUMP) and amount > 0.3 and not driving and not s.charging:
		_climb_out(m, w, wish, level)

	if s.charging:
		# Straight ahead, wherever the player looks.
		var off := wrapi(c.yaw_q - s.charge_yaw, -32768, 32768)
		s.charge_yaw = (s.charge_yaw + clampi(off, -d.turn_step(), d.turn_step())) & 0xFFFF
		var ahead := charge_ahead(s) * d.ability_speed * wade
		var flat := Vector3(m.vel.x, 0.0, m.vel.z).move_toward(ahead, 100.0 * GameConst.DT)
		m.vel = Vector3(flat.x, m.vel.y, flat.z)
	elif m.on_ground and s.slide_t > 0:
		# It gets slower evenly, down to walking while crouched.
		var flat := Vector3(m.vel.x, 0.0, m.vel.z)
		var now := flat.length()
		if amount > 0.3 and now > 0.1:
			var turn := flat.signed_angle_to(wish, Vector3.UP)
			if absf(turn) < 2.0:
				flat = flat.rotated(Vector3.UP, clampf(turn, -GameConst.SLIDE_STEER, GameConst.SLIDE_STEER))
		var drop := (d.sprint_speed * GameConst.SLIDE_BOOST - d.walk_speed * GameConst.CROUCH_SPEED) * carry_speed(s, d) / GameConst.SLIDE_TICKS
		m.vel = flat * (maxf(now - drop, 0.0) / maxf(now, 0.001))
	elif m.on_ground:
		var flat := Vector3(m.vel.x, 0.0, m.vel.z)
		var now := flat.length()
		if now > 0.0001:
			var drop := maxf(now, GameConst.STOP_SPEED) * GameConst.GROUND_FRICTION * GameConst.DT
			flat *= maxf(now - drop, 0.0) / now
		m.vel = Mover.accelerate(flat, wish, speed, GameConst.GROUND_ACCEL)
	elif swimming:
		var flat := Vector3(m.vel.x, 0.0, m.vel.z) * (1.0 - 4.0 * GameConst.DT)
		m.vel = Mover.accelerate(flat, wish, speed, 5.0) + Vector3(0.0, m.vel.y, 0.0)
	else:
		m.vel = Mover.accelerate(m.vel, wish, speed, GameConst.AIR_ACCEL)
	if not m.on_ground and deep > 0.4:
		# Up to where they float, or down to it, but slowly.
		m.vel.y = move_toward(m.vel.y, clampf((level - GameConst.FLOAT - m.pos.y) * 5.0, -2.6, 1.8), GameConst.WATER_DRAG * GameConst.DT)
	elif not m.on_ground:
		m.vel.y = maxf(m.vel.y - GameConst.GRAVITY * GameConst.DT, -GameConst.MAX_FALL_SPEED)
		if amount > 0.3 and not driving:
			_climb_through(m, w, wish)

	var before := m.pos
	var expected := Vector2(m.vel.x, m.vel.z).length() * GameConst.DT
	m.move(w)
	if m.landed > 0.5 and not (c.buttons & PlayerCmd.CROUCH) and not driving and w.bounces_at(m.pos):
		_bounce(s, m, (c.buttons & PlayerCmd.JUMP) != 0 or s.jump_buffer > 0, ev)
	s.pos = m.pos
	s.vel = m.vel
	s.on_ground = m.on_ground
	ev.landed = m.landed

	if s.charging:
		# Running into something solid ends it.
		var moved := Vector2(m.pos.x - before.x, m.pos.z - before.z).length()
		if expected > 0.015 and moved < expected * 0.4:
			s.charge_blocked += 1
			if s.charge_blocked >= 3:
				s.charging = false
				s.ability_t = 0
				s.charge_blocked = 0
				ev.charge_ended = true
				ev.charge_crashed = true
		else:
			s.charge_blocked = 0

	if s.car_on:
		RcCar.step(s, c, pressed, d, w, ev)


## In water that's too deep to stand, with both hands busy.
static func swims(s: PlayerState, w: SimWorld) -> bool:
	return swims_at(s.pos, s.on_ground, w.water_at(s.pos))


static func swims_at(feet: Vector3, standing: bool, water: float) -> bool:
	return not standing and water - feet.y > GameConst.FLOAT - 0.2


## What is in the hands weighs something: light things make you a bit faster, heavy ones slower.
static func carry_speed(s: PlayerState, d: ClassDef) -> float:
	return 1.0 if s.holding else d.weapon(s.slot).move_speed


## The way Bob runs while charging.
static func charge_ahead(s: PlayerState) -> Vector3:
	var yaw := s.charge_yaw * TAU / 65536.0
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


## Crouching while sprinting, or right after it, starts a slide. So does landing from a jump with
## both held down.
static func _slide(s: PlayerState, c: PlayerCmd, pressed: int, d: ClassDef, m: Mover, wish: Vector3, driving: bool, in_water: bool, ev: SimEvents) -> void:
	if s.slide_wait > 0:
		s.slide_wait -= 1
	if in_water:
		s.slide_t = 0
		s.slide_left = 0
		return
	var flat := Vector3(m.vel.x, 0.0, m.vel.z)
	var speed := flat.length()
	if s.slide_t > 0:
		s.slide_t -= 1
		var let_go := (c.buttons & PlayerCmd.CROUCH) == 0 and s.slide_t < GameConst.SLIDE_TICKS - GameConst.SLIDE_LEAST
		if driving or let_go or speed < d.walk_speed * GameConst.CROUCH_SPEED * 0.8:
			s.slide_t = 0
		return
	var had := s.slide_left
	s.slide_left = maxi(s.slide_left - 1, 0)
	if not s.slides or s.slide_wait > 0 or driving or s.charging or not m.on_ground or (c.buttons & PlayerCmd.AIM) or c.move_y < 0:
		return
	var both := PlayerCmd.CROUCH | PlayerCmd.SPRINT
	var landing := s.coyote < GameConst.COYOTE_TICKS and (c.buttons & both) == both and c.move_y > 40 and speed > d.sprint_speed * 0.7 * carry_speed(s, d)
	var still := speed < 1.2 and wish == Vector3.ZERO
	var in_time := had > (GameConst.SLIDE_WINDOW - GameConst.SLIDE_WINDOW_STILL if still else 0)
	if (in_time and (pressed & PlayerCmd.CROUCH)) or landing:
		# The way they're going, or want to go, or else look.
		if speed < 1.2:
			flat = wish if wish != Vector3.ZERO else Vector3(-sin(c.yaw()), 0.0, -cos(c.yaw()))
			speed = maxf(flat.length(), 0.001)
		s.slide_t = GameConst.SLIDE_TICKS
		s.slide_wait = GameConst.SLIDE_TICKS + GameConst.SLIDE_PAUSE
		s.taper = 0
		s.slide_left = 0
		m.vel = flat / speed * d.sprint_speed * carry_speed(s, d) * GameConst.SLIDE_BOOST + Vector3(0.0, m.vel.y, 0.0)
		ev.slid = true


static func _crouch(s: PlayerState, c: PlayerCmd, w: SimWorld, wish: Vector3, deep: float) -> void:
	if ((c.buttons & PlayerCmd.CROUCH) and not s.charging and deep < GameConst.WET) or s.slide_t > 0 or (deep < 0.4 and _duck_through(s, w, wish)):
		s.crouch = mini(s.crouch + 1, GameConst.CROUCH_TICKS)
	elif s.crouch > 0:
		# Only stand up if there's room above.
		w.use_hull(SimWorld.Hull.CROUCH, s.team, s.charging)
		if w.sweep(s.pos, Vector3(0.0, GameConst.HULL_HEIGHT - GameConst.HULL_CROUCHED, 0.0)):
			s.crouch = mini(s.crouch + 1, GameConst.CROUCH_TICKS)
		else:
			s.crouch -= 1
	w.use_hull(SimWorld.Hull.CROUCH if s.crouch > 0 else SimWorld.Hull.STAND, s.team, s.charging)


## Jumping at a broken window: get the feet over the sill, and don't let the wall below it take
## away all the speed. So it works from any distance, not only with a perfect run-up.
static func _climb_through(m: Mover, w: SimWorld, wish: Vector3) -> void:
	var p := w.window_ahead(m.pos, wish)
	if p == null:
		return
	var up := p.pos.y - p.height * 0.5 + 0.05 - m.pos.y # the sill, seen from the feet
	if up > 0.5:
		return
	if up > 0.0:
		m.vel.y = maxf(m.vel.y, sqrt(2.0 * GameConst.GRAVITY * up) + 0.35)
	else:
		var speed := m.vel.dot(wish)
		if speed < 3.4:
			m.vel += wish * (3.4 - speed)


## In the water with something to hold onto ahead: up onto it in one go, like out of a pool.
static func _climb_out(m: Mover, w: SimWorld, wish: Vector3, level: float) -> void:
	if m.vel.y > 2.0:
		return # already on the way
	var ahead := m.pos + wish * (GameConst.HULL_RADIUS + 0.2)
	if not w.ray_floor(Vector3(ahead.x, level + GameConst.CLIMB_OUT, ahead.z), Vector3(ahead.x, m.pos.y + 0.2, ahead.z)) or w.ray_normal.y < GameConst.MIN_GROUND_Y:
		return
	var up := w.ray_pos.y + 0.08 - m.pos.y
	var wet := clampf(level - 0.4 - m.pos.y, 0.0, up) # that part of the way the water brakes
	m.vel.y = sqrt(2.0 * GameConst.WATER_DRAG * wet + 2.0 * GameConst.GRAVITY * (up - wet))
	m.on_ground = false


## On a trampoline. Holding jump goes higher every time, crouching stops it.
static func _bounce(s: PlayerState, m: Mover, push: bool, ev: SimEvents) -> void:
	var up := minf(m.landed * GameConst.BOUNCE_KEEPS + (GameConst.BOUNCE_JUMP if push else 0.0), GameConst.BOUNCE_MOST)
	if up < GameConst.BOUNCE_LEAST:
		return
	m.vel.y = up
	m.on_ground = false
	m.landed = 0.0
	s.coyote = 0
	s.jump_buffer = 0
	ev.bounced = up


## In the air, with something at head height ahead and an opening below it: pull the head in.
## That way a normal jump goes through a broken window.
static func _duck_through(s: PlayerState, w: SimWorld, wish: Vector3) -> bool:
	if s.on_ground:
		return false
	var ahead := Vector3(s.vel.x, 0.0, s.vel.z)
	var speed := ahead.length()
	ahead = ahead / speed if speed > 1.0 else wish
	if ahead == Vector3.ZERO:
		return false
	w.use_hull(SimWorld.Hull.STAND, s.team, s.charging)
	# Under a low ceiling the head gets stuck before the feet are over the sill.
	if w.window_ahead(s.pos, wish) != null and w.sweep(s.pos, Vector3(0.0, 0.06, 0.0)):
		return true
	if not w.sweep(s.pos, ahead * (0.35 + speed * 0.05)):
		return false
	w.use_hull(SimWorld.Hull.CROUCH, s.team, s.charging)
	return not w.sweep(s.pos, ahead * (0.75 + speed * 0.05))
