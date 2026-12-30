class_name RcCar
extends RefCounted
## Jim's little car with the bomb on it. Part of what the player's own game predicts, so
## driving it feels instant even on a bad connection.

const TURN_RATE := 6.5
const ACCEL := 16.0
const BRAKE := 24.0
const HOP := 4.4
const BUSH_DRAG := 10.0 ## leaves take this share of its speed per second: the longer it is in there, the slower
const STEP := 0.24
const STOW_TICKS := 22 ## time to put the controller away afterwards

static var _m := Mover.new()


## Puts the car down in front of the player's feet.
static func start(s: PlayerState, yaw: float, w: SimWorld) -> void:
	w.use_hull(SimWorld.Hull.CAR, s.team)
	var from := s.pos + Vector3(0.0, 0.4, 0.0)
	w.sweep(from, Vector3(-sin(yaw), 0.0, -cos(yaw)) * 0.9)
	from += w.travel
	w.sweep(from, Vector3(0.0, -1.0, 0.0))
	s.car_on = true
	s.car_pos = from + w.travel
	s.car_vel = Vector3.ZERO
	s.car_yaw = yaw
	s.car_ground = false


static func stop(s: PlayerState, d: ClassDef) -> void:
	s.car_on = false
	s.ability_t = 0
	s.ability_cd = d.cooldown_ticks()
	s.stow_t = STOW_TICKS
	s.fire_buffer = 0


static func step(s: PlayerState, c: PlayerCmd, pressed: int, d: ClassDef, w: SimWorld, ev: SimEvents) -> void:
	w.use_hull(SimWorld.Hull.CAR, s.team)
	var x := c.move_x / 127.0
	var y := c.move_y / 127.0
	var amount := minf(sqrt(x * x + y * y), 1.0)
	var ahead := Vector3(-sin(s.car_yaw), 0.0, -cos(s.car_yaw))
	var speed := s.car_vel.dot(ahead)
	var throttle := 0.0
	if amount > 0.12:
		# It drives where you look; left and right turn it, back reverses.
		var off := atan2(-x, y)
		var heading := c.yaw() + off
		throttle = amount
		if absf(off) > 1.95:
			heading += PI
			throttle = -amount * 0.55
		var turn := wrapf(heading - s.car_yaw, -PI, PI)
		var most := TURN_RATE * GameConst.DT * clampf(0.3 + absf(speed) / 3.5, 0.0, 1.0)
		if s.car_ground:
			s.car_yaw = wrapf(s.car_yaw + clampf(turn * 0.25, -most, most), -PI, PI)
			ahead = Vector3(-sin(s.car_yaw), 0.0, -cos(s.car_yaw))
	var m := _m
	m.pos = s.car_pos
	m.vel = s.car_vel
	m.on_ground = s.car_ground
	m.step_height = STEP
	if m.on_ground:
		var right := Vector3(-ahead.z, 0.0, ahead.x)
		var sideways := m.vel.dot(right) * 0.84
		var want := throttle * d.ability_speed
		var braking := absf(want) < absf(speed) or want * speed < 0.0
		speed = move_toward(speed, want, (BRAKE if braking else ACCEL) * GameConst.DT)
		m.vel = ahead * speed + right * sideways
		if pressed & PlayerCmd.JUMP:
			m.vel.y = HOP
			m.on_ground = false
	if not m.on_ground:
		m.vel.y = maxf(m.vel.y - GameConst.GRAVITY * GameConst.DT, -GameConst.MAX_FALL_SPEED)
	if w.in_bush(middle(m.pos)):
		var kept := exp(-BUSH_DRAG * GameConst.DT)
		m.vel = Vector3(m.vel.x * kept, m.vel.y, m.vel.z * kept)
	m.move(w)
	s.car_pos = m.pos
	s.car_vel = m.vel
	s.car_ground = m.on_ground
	if w.water_at(s.car_pos) - s.car_pos.y > GameConst.WET * 0.5:
		ev.car_drowned = true # that's not a boat
		ev.car_at = middle(s.car_pos)
		stop(s, d)
	elif m.bumped > 2.0:
		ev.car_bump = m.bumped
	elif m.landed > 3.0:
		ev.car_bump = m.landed * 0.6


static func middle(p: Vector3) -> Vector3:
	return p + Vector3(0.0, SimWorld.CAR_RADIUS, 0.0)
