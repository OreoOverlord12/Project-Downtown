class_name BotBrain
extends RefCounted
## A computer-controlled player. It plays by the same rules as a person: it only gets to
## press buttons and turn the view, and it can't see through walls. Tucker's decoys use
## this too, with worse aim.
##
## Bots of a team split up: each plans its own route across the map (along the left side, the
## middle, the right side, or through the buildings), checks places nobody has looked at for a
## while, and takes another way after every respawn.

const TURN_SPEED: Array[float] = [2.4, 3.6, 5.6] ## radians per second, by skill
const AIM_ERROR: Array[float] = [0.175, 0.118, 0.050] ## radians
const REACTION: Array[int] = [40, 27, 16] ## ticks before it starts shooting
## How far away they like to be with every kind of gun, and the distance beyond which they use its sights.
const PREFERRED_RANGE := {"rifle": 13.0, "shotgun": 4.0, "smg": 8.0, "sniper": 26.0, "pistol": 9.0}
const AIM_FROM := {"rifle": 9.0, "shotgun": 9.0, "smg": 10.0, "sniper": 7.0, "pistol": 9.0}
const MELEE_RANGE := 1.0
const BRAWLERS := 0.10 ## so many of them go for it when somebody is close
const BLIND_FOR := 0.55 ## the part of a concussion in which they see nothing but what's right in front of them
const DODGE_TIME: Array[Vector2i] = [Vector2i(90, 200), Vector2i(75, 170), Vector2i(55, 130)] ## ticks they keep going one way in a fight
const DODGE_WEIGHT: Array[float] = [0.026, 0.032, 0.045] ## how fast they can change their mind: bots have some weight to them
const WALK_WEIGHT := 0.15 ## the same while just walking around
const ABOVE := 2.2 ## meters: somebody that much higher is upstairs
const CROSS_FOR := 900 ## ticks somebody sticks to the bridge they picked
const HUNT_FOR := 1500 ## and to going after somebody who shoots from upstairs

enum Way { LEFT, MIDDLE, RIGHT, INSIDE }

var server: GameServer
var me: GameServer.Player
var skill := 1
var decoy := false

var _rng := RandomNumberGenerator.new()
var _cmd := PlayerCmd.new()
var _yaw := 0.0
var _pitch := 0.0
# Walking
var _path := PackedVector3Array()
var _path_at := 0
var _ways := 0 ## see BotNav.version
var _repath := 0
var _goal := Vector3.INF
var _route: Array[BotMap.Spot] = [] ## places to check, in order
var _spot: BotMap.Spot ## the one we're on our way to
var _way := Way.MIDDLE
var _inside_side := 1.0 ## which side of the main street, when going through buildings
var _coming_back := false
var _wait_until := 0
var _look_at_yaw := 0.0
var _look_wide := 0.6
var _scoping := false
# Fighting
var _target := 0
var _seen_for := 0
var _last_seen := Vector3.ZERO
var _last_seen_tick := -9999
var _ignored := {} ## far away enemies we decided to leave alone, and until when
var _car_target := 0
var _car_decided := {} ## RC cars we made up our mind about
var _strafe := 1.0
var _going := Vector3.ZERO ## the way they are really moving, which follows what they want with a delay
var _dodging := false
var _strafe_until := 0
var _error := Vector2.ZERO
var _error_to := Vector2.ZERO
var _error_until := 0
var _climb := 0.0 ## recoil it hasn't pulled down yet
var _go_for_head := false
var _slot := GameConst.Slot.MAIN as int ## what we want in our hands
var _brawler := false ## likes to hit people
var _crouch_until := 0
var _burst_until := 0
var _pause_until := 0
var _hide_until := 0
var _hide_at := Vector3.INF
var _hid_this_life := 0
var _bank := Vector3.INF ## out of the water there
var _bank_check := 0
var _press_ability := false
var _next_ability := 0
# Getting across the water, and up to people who shoot from upstairs
var _over: BotMap.Crossing
var _over_until := 0
var _nest: BotMap.Nest
var _nest_until := 0
var _lookout := false ## likes to watch from upstairs
# Things that break
var _through_until := 0 ## goes on shooting at somebody who just went behind a fence or a door
var _through_for := -1 ## the moment we saw them last, so it's only decided once
var _smash := 0 ## the thing in our way that has to go
var _smash_until := 0

# Getting unstuck
var _stuck_pos := Vector3.ZERO
var _stuck_check := 0
var _stuck_until := 0
var _stuck_count := 0
# Decoys
var _run_until := 0
var _run_yaw := 0.0

static var THROW_GUESS: Array[float] = [0.34, 0.26, 0.16] ## how far off, for every meter of the way
var _next_throw := 0 ## when to think about a grenade again
var _throw_until := 0
var _throw_look := Vector2.ZERO
var _throw_goal := Vector3.INF ## where we'd like it to go off
var _throw_tries: Array[float] = [] ## how high to throw, still to be checked
var _throw_off := INF ## how far off the best one is
var _throw_def: GrenadeDef ## what to throw
var _throw_button := PlayerCmd.GRENADE
var _mine_until := 0 ## busy putting down a claymore
var _in_doubt := {} ## claymores of the others that we saw, and whether we do something about them
var _noticed := {} ## grenades that lie close, and when we react to them


func _init(p_server: GameServer, p_me: GameServer.Player, p_skill: int) -> void:
	server = p_server
	me = p_me
	skill = clampi(p_skill, 0, 2)
	_rng.randomize()
	_way = _rng.randi() % 4 as Way


func on_spawn(yaw: float) -> void:
	_yaw = yaw
	_pitch = 0.0
	_path.clear()
	_goal = Vector3.INF
	_spot = null
	_route.clear()
	_ignored.clear()
	_target = 0
	_car_target = 0
	_car_decided.clear()
	_seen_for = 0
	_slot = GameConst.Slot.MAIN
	_brawler = not decoy and _rng.randf() < BRAWLERS
	_wait_until = 0
	_hide_until = 0
	_hid_this_life = 0
	_coming_back = false
	_last_seen_tick = -9999
	_next_ability = server.tick + _rng.randi_range(120, 500)
	_next_throw = server.tick + _rng.randi_range(120, 400)
	_throw_until = 0
	_throw_goal = Vector3.INF
	_throw_tries.clear()
	_mine_until = 0
	_noticed.clear()
	_in_doubt.clear()
	_over = null
	_nest = null
	_lookout = not decoy and _rng.randf() < server.map.lookouts
	_stuck_check = server.tick + 60
	_stuck_count = 0
	_stuck_pos = me.state.pos
	_going = Vector3.ZERO
	_pick_way()
	# Try something else now and then.
	if _rng.randf() < 0.3:
		me.next_class = server.pick_bot_class(me)


func start_decoy(yaw: float, way: float) -> void:
	decoy = true
	_yaw = yaw
	_run_yaw = way + _rng.randf_range(-0.2, 0.2)
	_run_until = server.tick + _rng.randi_range(55, 90)
	_stuck_check = server.tick + 30
	_stuck_pos = me.state.pos
	_pick_way()


func on_hurt(by: GameServer.Player) -> void:
	_wait_until = 0
	var gap := by.state.pos - me.state.pos
	if not decoy and by.team != me.team:
		server.bot_map.note_trouble(me.team, me.state.pos, 0.15, server.tick)
		if gap.y > ABOVE and Vector2(gap.x, gap.z).length() > 9.0:
			server.bot_map.note_nest(me.team, by.state.pos, server.tick)
	_ignored.erase(by.id)
	if _target == 0:
		_last_seen = by.state.pos
		_last_seen_tick = server.tick


func think() -> PlayerCmd:
	var c := _cmd
	c.move_x = 0
	c.move_y = 0
	c.buttons = 0
	if not me.alive:
		return c
	var tick := server.tick
	var s := me.state
	var d := server.def_of(me)
	if (tick + me.id) % 6 == 0:
		_look_for_enemies()
		if not decoy and (tick + me.id) % 12 == 0:
			server.bot_map.look_around(me.team, s.pos, tick)

	var enemy: GameServer.Player = server.players.get(_target)
	if enemy != null and not enemy.alive:
		enemy = null
		_target = 0
	if s.car_on:
		return _drive(c, d)
	if tick < _throw_until:
		# Stand still for a moment, so it goes where we mean it to.
		_yaw = _throw_look.x
		_pitch = _throw_look.y
		if tick < _throw_until - 8:
			c.buttons |= _throw_button
		c.buttons |= PlayerCmd.slot(_slot)
		_steer(c, Vector3.ZERO)
		return c
	if tick < _mine_until or s.holding:
		return _put_down_mine(c, tick)
	if not decoy:
		_think_about_throwing(d, enemy, tick)

	var move := Vector3.ZERO
	var sprint := false
	_dodging = false
	var swims := Movement.swims(s, server.world)
	if swims and (enemy != null or tick < _hide_until):
		move = _out_of_the_water(enemy, tick)
	elif tick < _hide_until:
		move = _take_cover(c, d, enemy)
		sprint = move.length_squared() > 0.01
	elif enemy != null and tick >= _run_until - 30:
		move = _fight(c, d, enemy)
		sprint = move.length_squared() > 2.0 # far away: just run
	else:
		_seen_for = 0
		var car := _find_car_target()
		if tick < _run_until:
			move = Vector3(-sin(_run_yaw), 0.0, -cos(_run_yaw))
			sprint = true
			_turn_to(_run_yaw, 0.0)
		elif car != Vector3.INF:
			_shoot_at_car(c, d, car)
		elif tick < _smash_until and _smash_it(c, d):
			pass
		elif not decoy and _shoot_through(c, d, tick):
			pass
		elif tick < _wait_until:
			_turn_to(_look_at_yaw + sin(tick * 0.021 + me.id) * _look_wide, 0.0, 0.35)
			if d.primary.scope:
				c.buttons |= PlayerCmd.CROUCH
				if _scoping:
					c.buttons |= PlayerCmd.AIM
		else:
			move = _travel(tick)
			sprint = true
			if move.length_squared() > 0.01:
				_turn_to(_look_ahead(move), 0.0, 0.8)
		if tick % 20 == 0 and tick >= _smash_until:
			# Carl needs a gun in the hands to load it: the launcher first, then the other one.
			var load_second := not decoy and d.primary.kind == WeaponDef.Kind.LAUNCH and s.ammo > 0 and s.pistol_ammo < d.secondary.magazine * 0.5
			_slot = GameConst.Slot.SECOND if load_second else GameConst.Slot.MAIN
		var loaded_with := d.weapon(s.slot)
		if s.loaded() < loaded_with.magazine * (0.99 if loaded_with.one_at_a_time or loaded_with.magazine < 4 else 0.5) and s.reload_t == 0:
			c.buttons |= PlayerCmd.RELOAD
		if decoy and _rng.randf() < 0.01:
			c.buttons |= PlayerCmd.JUMP
		elif not decoy:
			_quiet_ability(d, tick)

	if not decoy and not server.grenades.is_empty():
		var away := _away_from_grenades(tick)
		if away != Vector3.ZERO:
			move = away
			sprint = enemy == null
			if enemy == null:
				_turn_to(_look_ahead(away), 0.0)
			c.buttons &= ~PlayerCmd.CROUCH

	if not server.blazes.is_empty():
		var out := _out_of_fire(move)
		if out != Vector3.INF:
			move = out

	if not decoy and server.car_fires.burning > 0:
		var off := _away_from_cars(tick)
		if off != Vector3.ZERO:
			move = off
			sprint = enemy == null
			if enemy == null:
				_turn_to(_look_ahead(off), 0.0)
			c.buttons &= ~PlayerCmd.CROUCH

	if _dodging and server.nav.has_water():
		move = _stay_dry(move)

	# Give teammates some room.
	for o: GameServer.Player in server.sides[me.team]:
		if o != me and o.alive:
			var gap := s.pos - o.state.pos
			gap.y = 0.0
			var near := gap.length_squared()
			if near < 1.4 and near > 0.0001:
				move += gap.normalized() * 0.35

	# In a pool: up onto the edge, see Movement._climb_out().
	var level := server.world.water_at(s.pos)
	if level > server.world.water and level - s.pos.y > 0.4:
		c.buttons |= PlayerCmd.JUMP

	# Stuck on something? Hop and shuffle.
	if tick >= _stuck_check:
		_stuck_check = tick + 45
		var wet := server.nav.wet_at(s.pos) > 0 # everything takes longer in there
		if _dodging:
			# Backed into something in the middle of a fight: just go the other way.
			if s.pos.distance_to(_stuck_pos) < 0.35 and _going.length_squared() > 0.3:
				_turn_around(tick)
			_stuck_count = 0
		elif move.length_squared() > 0.1 and s.pos.distance_to(_stuck_pos) < (0.2 if wet else 0.5):
			_stuck_until = tick + 25 + _rng.randi_range(0, 20)
			_strafe = -_strafe if _strafe != 0.0 else 1.0
			_path.clear()
			_repath = tick + (6 if wet else 30)
			_run_until = 0
			_hide_until = 0
			_stuck_count += 1
			if _stuck_count > 1 and not decoy:
				_look_what_blocks(tick)
			if _stuck_count > 3:
				_last_seen_tick = -9999 # whatever we were after, forget it
				_spot = null
				_route.clear()
			if _stuck_count > 16:
				server.restart_bot(me)
		else:
			_stuck_count = 0
		_stuck_pos = s.pos
	if tick < _stuck_until:
		move = move.rotated(Vector3.UP, (1.1 + 0.25 * mini(_stuck_count, 7)) * _strafe)
		if tick % 12 == 0:
			c.buttons |= PlayerCmd.JUMP

	if move.length_squared() > 1.0:
		move = move.normalized()
	if sprint and not (c.buttons & (PlayerCmd.AIM | PlayerCmd.CROUCH)):
		c.buttons |= PlayerCmd.SPRINT
	c.buttons |= PlayerCmd.slot(_slot)
	if _press_ability:
		c.buttons |= PlayerCmd.ABILITY
		_press_ability = false
	_steer(c, move)
	return c


func _steer(c: PlayerCmd, move: Vector3) -> void:
	_going = _going.move_toward(move, DODGE_WEIGHT[skill] if _dodging else WALK_WEIGHT)
	var local := _going.rotated(Vector3.UP, -_yaw)
	c.move_x = clampi(roundi(local.x * 127.0), -127, 127)
	c.move_y = clampi(roundi(-local.z * 127.0), -127, 127)
	c.set_look(_yaw, _pitch)


# --- Grenades --------------------------------------------------------------------------------


## Somebody who just ducked behind something, or who stands still far enough away, is worth one.
## The same goes for Carl's Molotov. Pings go to where nobody has looked yet, and claymores to
## places where somebody might come through.
func _think_about_throwing(d: ClassDef, enemy: GameServer.Player, tick: int) -> void:
	if not _throw_tries.is_empty():
		_try_throw(tick)
		return
	var s := me.state
	if tick < _next_throw or s.throw_t > 0 or s.charging or not s.on_ground:
		return
	_next_throw = tick + _rng.randi_range(18, 40)
	_throw_goal = Vector3.INF
	var special := d.ability_type == ClassDef.Ability.MOLOTOV and s.ability_cd == 0
	if s.grenades <= 0 and not special:
		return
	if special and s.grenades > 0 and _rng.randf() < 0.4:
		special = false
	_throw_def = d.ability_throws if special else d.grenade
	_throw_button = PlayerCmd.ABILITY if special else PlayerCmd.GRENADE
	var luck := _rng.randf()
	match _throw_def.kind:
		GrenadeDef.Kind.CLAYMORE:
			if enemy == null and luck < 0.22 and (tick < _wait_until or _at_a_door()):
				_mine_until = tick + 34
			return
		GrenadeDef.Kind.PING:
			if enemy == null and luck < 0.10:
				_throw_goal = server.nav.closest(me.team, s.pos + Vector3(-sin(_yaw), 0.0, -cos(_yaw)) * _rng.randf_range(11.0, 18.0))
		_:
			if enemy != null:
				if _seen_for > 25 and enemy.state.vel.length() < 1.5 and luck < 0.30 or special and _seen_for > 25 and luck < 0.12:
					_throw_goal = enemy.state.pos
			elif tick - _last_seen_tick > 15 and tick - _last_seen_tick < 200 and luck < 0.55:
				_throw_goal = _last_seen
	if _throw_goal == Vector3.INF:
		return
	var eye := s.eye()
	var far := Vector2(_throw_goal.x - eye.x, _throw_goal.z - eye.z).length()
	if far < _throw_def.radius + 3.0 and _throw_def.kind != GrenadeDef.Kind.PING or far > 27.0:
		return
	# Nobody knows exactly where that is. The further away, the more they're off.
	if _throw_def.kind != GrenadeDef.Kind.PING:
		var guess := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * far * THROW_GUESS[skill]
		_throw_goal += Vector3(guess.x, 0.0, guess.y)
		far = Vector2(_throw_goal.x - eye.x, _throw_goal.z - eye.z).length()
	# Which heights would come down about there? Those get a closer look, one every tick.
	var list: Array[Vector2] = []
	for i in 14:
		var high := -0.20 + i * 0.075
		var up := sin(high) * _throw_def.throw_speed + Grenade.LOB
		var under := up * up + 2.0 * _throw_def.gravity * (eye.y - _throw_goal.y)
		if under > 0.0:
			var reach := cos(high) * _throw_def.throw_speed * (up + sqrt(under)) / _throw_def.gravity
			list.append(Vector2(absf(reach * (1.12 if not _throw_def.bursts() else 1.0) + (1.0 if not _throw_def.bursts() else 0.0) - far), high))
	list.sort()
	for q in list.slice(0, 4):
		_throw_tries.append(q.y)
	_throw_off = 3.2 if _throw_def.kind != GrenadeDef.Kind.PING else 7.0


## Follows one possible throw all the way to the bang.
func _try_throw(tick: int) -> void:
	var c := PlayerCmd.new()
	var eye := me.state.eye()
	var yaw := atan2(eye.x - _throw_goal.x, eye.z - _throw_goal.z)
	c.set_look(yaw, _throw_tries.pop_front())
	var g := Grenade.throw(me.state, c, _throw_def, server.world, tick, c.aim_dir())
	g.vel -= Vector3(me.state.vel.x, 0.0, me.state.vel.z) * Grenade.CARRY # we'll be standing still
	while not g.is_over() and not g.resting:
		g.step(server.world, tick)
	var off := g.pos.distance_to(_throw_goal)
	if off < _throw_off and (g.pos.distance_to(me.state.pos) > _throw_def.radius + 0.8 or _throw_def.kind == GrenadeDef.Kind.PING):
		_throw_off = off
		_throw_look = Vector2(c.yaw(), c.pitch())
	if not _throw_tries.is_empty():
		return
	if _throw_off < (3.2 if _throw_def.kind != GrenadeDef.Kind.PING else 7.0):
		var miss: float = [0.09, 0.05, 0.02][skill]
		_throw_look += Vector2(_rng.randf_range(-miss, miss), _rng.randf_range(-miss, miss))
		_throw_until = tick + 16
	else:
		_next_throw = tick + 90 # no way to get it there from here


## Did we just come through a door that isn't our own?
func _at_a_door() -> bool:
	for door in server.world.doors:
		if door.keeps_out < 0 and door.pos.distance_squared_to(me.state.pos) < 6.0:
			return true
	return false


## Takes the claymore out, looks at the floor in front, and puts it down.
func _put_down_mine(c: PlayerCmd, tick: int) -> PlayerCmd:
	var s := me.state
	var left := _mine_until - tick
	_turn_to(_look_at_yaw if tick < _wait_until else _yaw, -0.75)
	if not s.holding:
		if left > 26 and s.grenades > 0:
			c.buttons |= PlayerCmd.GRENADE
		elif left < 20:
			_mine_until = 0
	elif left < 12:
		c.buttons |= (PlayerCmd.FIRE if left > 0 else PlayerCmd.GRENADE) if tick % 2 == 0 else 0
		if left < -20:
			_mine_until = 0
	c.buttons |= PlayerCmd.slot(_slot)
	_steer(c, Vector3.ZERO)
	return c


## Somebody's fire is in the way: get out of it, or wait in front of it. INF if there is none.
func _out_of_fire(move: Vector3) -> Vector3:
	var pos := me.state.pos
	for z in server.blazes:
		if z.team == me.team and z.owner != me.id:
			continue
		var gap := pos - z.middle
		if absf(gap.y) > 2.5 or Vector2(gap.x, gap.z).length() > z.def.radius + 2.0:
			continue
		if server.in_blaze(z, pos):
			gap.y = 0.0
			return gap.normalized() if gap.length() > 0.3 else Vector3(sin(_yaw), 0.0, cos(_yaw))
		if move.length_squared() > 0.01 and server.in_blaze(z, pos + move.normalized() * 1.0):
			return Vector3.ZERO
	return Vector3.INF


## Which way to get away from a burning car that's about to blow up, or one we're too close to.
func _away_from_cars(tick: int) -> Vector3:
	var fires := server.car_fires
	for i in fires.cars.size():
		var car := fires.cars[i]
		if car.state != Protocol.CarState.BURNING and car.state != Protocol.CarState.FLARING:
			continue
		var gap := me.state.pos - server.map.vehicles.middle(i)
		if absf(gap.y) > 3.0:
			continue
		gap.y = 0.0
		var reach: float = CarFires.RADIUS[server.map.vehicles.kinds[i]] if car.state == Protocol.CarState.FLARING else 0.0
		if gap.length() >= reach and server.map.vehicles.distance(i, me.state.pos + Vector3.UP * 0.6) >= CarFires.TOUCH + 0.5:
			continue
		var key := -1 - i
		if car.state == Protocol.CarState.FLARING:
			if not _noticed.has(key) or int(_noticed[key]) < car.since:
				var slow: int = [80, 45, 24][skill]
				_noticed[key] = car.since + _rng.randi_range(slow / 2, slow * 2) if _rng.randf() < [0.6, 0.85, 0.97][skill] else car.since + 9999
			if tick < int(_noticed[key]):
				continue
		return gap.normalized() if gap.length() > 0.2 else Vector3(sin(_yaw), 0.0, cos(_yaw))
	return Vector3.ZERO


## Which way to run from a grenade nearby, once we noticed it.
func _away_from_grenades(tick: int) -> Vector3:
	for g in server.grenades:
		if g.team == me.team and g.owner != me.id or g.kind not in [GrenadeDef.Kind.NORMAL, GrenadeDef.Kind.CONCUSSION]:
			continue
		var gap := me.state.pos - g.pos
		if absf(gap.y) > 2.6:
			continue
		gap.y = 0.0
		if gap.length() > 6.5:
			continue
		if not _noticed.has(g.id):
			var slow: int = [55, 32, 16][skill]
			_noticed[g.id] = tick + _rng.randi_range(slow / 2, slow * 2) if _rng.randf() < [0.5, 0.75, 0.95][skill] else tick + 9999
		if tick >= int(_noticed[g.id]):
			return gap.normalized() if gap.length() > 0.2 else Vector3(sin(_yaw), 0.0, cos(_yaw))
	return Vector3.ZERO


# --- Getting around ------------------------------------------------------------------------


## Which way across the map to take this time: not the one from last time, and rather one that
## no teammate is on. Tucker likes the sides, Bob the buildings.
func _pick_way() -> void:
	var best := _way
	var best_score := -INF
	for w: int in Way.values():
		var score := _rng.randf()
		if w == _way:
			score -= 1.2
		for o: GameServer.Player in server.players.values():
			if o != me and o.is_bot and o.team == me.team and o.decoy_of == 0 and o.brain._way == w:
				score -= 0.7
		match server.defs[me.class_index].ability_type:
			ClassDef.Ability.DECOY: score += 0.6 if w == Way.LEFT or w == Way.RIGHT else 0.0
			ClassDef.Ability.CHARGE: score += 0.7 if w == Way.INSIDE else 0.0
		if score > best_score:
			best_score = score
			best = w as Way
	_way = best
	_inside_side = 1.0 if _rng.randf() < 0.5 else -1.0


## Plans the way across the map: a stop every few houses, plus some rooms next to them. When we
## get to the other side we come back another way, instead of waiting at somebody's front door.
func _plan() -> void:
	_route.clear()
	var map := server.bot_map
	if map.spots.is_empty():
		return
	var team := me.team
	var here := map.progress(team, me.state.pos)
	if here > 0.70 and not _coming_back:
		_coming_back = true
		_pick_way()
	elif here < 0.36 and _coming_back:
		_coming_back = false
		_pick_way()
	var sniper := server.defs[me.class_index].primary.scope
	var step := -1.0 if _coming_back else 1.0
	var t := clampf(here + step * 0.10, 0.25, 0.83)
	var last := me.state.pos
	while t > 0.24 and t < 0.84 and _route.size() < 3: # the rest of the way when we get there
		var next := _best_near(t, last, sniper)
		if next == null:
			break
		_route.append(next)
		last = next.pos
		if sniper:
			break # one good lookout at a time
		# Clear the rooms around it too.
		if next.inside or _way == Way.INSIDE:
			for i in _rng.randi_range(1, 3) if _way == Way.INSIDE else _rng.randi_range(0, 1):
				var room := _next_room(last)
				if room == null:
					break
				_route.append(room)
				last = room.pos
		t += step * _rng.randf_range(0.13, 0.22)


## The best place to check around "t" of the way across, on our side of the map.
func _best_near(t: float, last: Vector3, sniper: bool) -> BotMap.Spot:
	var team := me.team
	var want := 0.0
	match _way:
		Way.LEFT: want = -0.88
		Way.RIGHT: want = 0.88
		Way.INSIDE: want = 0.48 * _inside_side
	var best: BotMap.Spot = null
	var best_score := -INF
	var taken: Array[Vector3] = [] # where the others are going
	for o: GameServer.Player in server.players.values():
		if o != me and o.is_bot and o.team == team and o.decoy_of == 0 and o.brain._spot != null:
			taken.append(o.brain._spot.pos)
	for q: BotMap.Spot in server.bot_map.at_line(team, t):
		if q in _route or q == _spot:
			continue
		var score := _rng.randf() * 0.5 - 5.0 * absf(q.ahead[team] - t) - 1.9 * absf(q.side[team] - want) - q.pos.distance_to(last) / 60.0
		score += 0.8 * minf((server.tick - q.checked[team]) / 2700.0, 1.0) # nobody looked there for a while
		if _way == Way.INSIDE:
			score += 0.7 if q.inside else -0.3
		elif _way != Way.MIDDLE:
			score -= 0.35 if q.inside else 0.0
		if sniper:
			score += (1.1 if q.pos.y > 2.0 else (0.7 if q.inside else 0.2)) if q.view > 24.0 else -1.0
		elif _lookout and q.pos.y > 2.4 and q.view > 14.0:
			score += 1.2
		if score <= best_score:
			continue
		for p in taken:
			if p.distance_squared_to(q.pos) < 110.0:
				score -= 0.6
		if score > best_score:
			best_score = score
			best = q
	return best


## Another room close by, upper floors included.
func _next_room(from: Vector3) -> BotMap.Spot:
	var best: BotMap.Spot = null
	var best_score := -INF
	for q: BotMap.Spot in server.bot_map.around(from):
		if not q.inside or q in _route:
			continue
		var far := q.pos.distance_to(from)
		if far > 11.0:
			continue
		var score := _rng.randf() * 0.6 - far / 14.0 + minf((server.tick - q.checked[me.team]) / 2700.0, 1.0)
		if score > best_score:
			best_score = score
			best = q
	return best


## One step of walking around when nobody is in sight.
func _travel(tick: int) -> Vector3:
	var goal := _errand(tick)
	if goal != Vector3.INF:
		return _walk_to(goal, tick)
	if _spot != null and me.state.pos.distance_squared_to(_spot.pos) < 3.0:
		_arrived(tick)
		return Vector3.ZERO
	if _spot == null and tick >= _repath:
		_repath = 0
		if _route.is_empty():
			_plan()
		if _route.is_empty():
			_repath = tick + 20
			return Vector3.ZERO
		_spot = _route.pop_front()
	return _walk_to(_spot.pos, tick) if _spot != null else Vector3.ZERO


## Something more important than the route: health, or an enemy we just saw or heard.
func _errand(tick: int) -> Vector3:
	var missing := server.defs[me.class_index].health - me.health
	if not decoy and missing >= 30:
		# Somebody left a little first aid kit right here, and there's still time to get it.
		for drop in server.drops:
			var way := drop.pos - me.state.pos
			if absf(way.y) < 1.4 and way.length() < minf(7.0, (drop.gone_at - tick) * GameConst.DT * 4.0):
				return drop.pos
	if not decoy and me.health < server.defs[me.class_index].health * 0.5:
		var best := Vector3.INF
		var best_dist := 28.0
		for pack in server.packs:
			var dist := pack.pos.distance_to(me.state.pos)
			if pack.ready_at == 0 and dist < best_dist and pack.only in [-1, me.team]:
				best = pack.pos
				best_dist = dist
		if best != Vector3.INF:
			return best
	# Somebody keeps shooting at us from up there: one or two go in and get them.
	if _nest != null:
		var close := me.state.pos.distance_squared_to(_nest.pos) < 7.0
		if close:
			_nest.until = 0 # nobody there any more
		if close or tick > _nest_until or tick > _nest.until:
			_nest = null
		else:
			return _nest.pos
	elif not decoy and not server.bot_map.nests.is_empty() and (tick + me.id) % 30 == 0 and not server.defs[me.class_index].primary.scope and _rng.randf() < 0.4:
		_nest = server.bot_map.nest_near(me.team, me.state.pos, tick, _hunters)
		_nest_until = tick + HUNT_FOR
		if _nest != null:
			return _nest.pos
	if tick - _last_seen_tick < 270:
		var far := me.state.pos.distance_to(_last_seen)
		if far > 2.0 and far < 24.0:
			return _last_seen
		_last_seen_tick = -9999
	# Somebody's ping grenade shows an enemy close by.
	if (tick + me.id) % 20 == 0 and not decoy:
		for o: GameServer.Player in server.players.values():
			if o.team != me.team and o.alive and tick < o.marked_until and o.state.pos.distance_to(me.state.pos) < 26.0:
				_last_seen = o.state.pos
				_last_seen_tick = tick - 20
				return _last_seen
	# Heard a fight right around the corner? Some go and have a look.
	if (tick + me.id) % 40 == 0 and _rng.randf() < (0.4 if _way == Way.MIDDLE else 0.15):
		var noise := server.nearest_noise(me.state.pos, me.team, 17.0)
		if noise != Vector3.INF:
			_last_seen = noise
			_last_seen_tick = tick - 100
			return noise
	return Vector3.INF


## How many of us are after that one already?
func _hunters(n: BotMap.Nest) -> int:
	var count := 0
	for o: GameServer.Player in server.players.values():
		if o.is_bot and o.alive and o.decoy_of == 0 and o.brain != null and o.brain._nest == n:
			count += 1
	return count


## At the place we wanted to check: look around, and move on. Snipers settle in where they can
## see far.
func _arrived(tick: int) -> void:
	_spot.checked[me.team] = tick
	_path.clear()
	if server.defs[me.class_index].primary.scope and _spot.view > 20.0:
		_look_at_yaw = _spot.view_yaw
		_look_wide = 0.28
		_wait_until = tick + _rng.randi_range(300, 780)
	elif _lookout and _spot.pos.y > 2.4 and _spot.view > 14.0:
		# A window with a view.
		_look_at_yaw = _spot.view_yaw
		_look_wide = 0.45
		_wait_until = tick + _rng.randi_range(150, 480)
	elif _spot.inside:
		# Most rooms get a quick look. Now and then somebody waits there for a while.
		_look_at_yaw = _yaw + _rng.randf_range(-1.2, 1.2)
		_look_wide = 0.9
		_wait_until = tick + (_rng.randi_range(120, 260) if _rng.randf() < 0.12 else _rng.randi_range(10, 60))
	else:
		_look_at_yaw = _spot.view_yaw
		_look_wide = 0.7
		_wait_until = tick + (_rng.randi_range(20, 60) if _rng.randf() < 0.4 else 0)
	_scoping = server.defs[me.class_index].primary.scope and _spot.view > 20.0
	_spot = null


func _walk_to(goal: Vector3, tick: int) -> Vector3:
	if tick >= _repath and (goal.distance_squared_to(_goal) > 1.0 or _path_at >= _path.size() or _ways != server.nav.version) and server.nav.may_ask(tick):
		_repath = tick + _rng.randi_range(25, 45)
		_ways = server.nav.version
		_goal = goal
		_path = _way_to(goal, tick)
		_path_at = 0
		if _path.is_empty() or _path[-1].distance_to(goal) > 3.0:
			_spot = null # can't get there
			_last_seen_tick = -9999
	return _next_step(me.state.pos)


## There's more than one way over the water. Everybody picks one, and sticks to it for a while.
func _way_to(goal: Vector3, tick: int) -> PackedVector3Array:
	var pos := me.state.pos
	var map := server.bot_map
	if decoy or map.crossings.is_empty() or pos.distance_squared_to(goal) < 300.0 or server.nav.wet_at(pos) > 0 or map.bank(pos) == map.bank(goal):
		_over = null
		return server.nav.path(me.team, pos, goal)
	if _over == null or tick > _over_until or (_over.bridge != null and _over.bridge.broken):
		_over = map.pick_crossing(me.team, pos, goal, tick, _rng)
		_over_until = tick + CROSS_FOR
	if _over != null:
		var way := server.nav.path(me.team, pos, _over.pos)
		var rest := server.nav.path(me.team, _over.pos, goal)
		if not way.is_empty() and not rest.is_empty() and way[-1].distance_to(_over.pos) < 1.6:
			way.append_array(rest.slice(1))
			return way
	return server.nav.path(me.team, pos, goal)


func _next_step(pos: Vector3) -> Vector3:
	while _path_at < _path.size():
		var gap := _path[_path_at] - pos
		if gap.x * gap.x + gap.z * gap.z < 0.3 and absf(gap.y) < 1.6:
			_path_at += 1
			continue
		gap.y = 0.0
		return gap.normalized()
	return Vector3.ZERO


## Looks a few steps ahead along the way instead of at the next corner's edge.
func _look_ahead(move: Vector3) -> float:
	var at := me.state.pos + move
	var left := 5.0
	for i in range(_path_at, _path.size()):
		var gap := _path[i] - at
		var far := gap.length()
		if far >= left:
			at += gap * (left / far)
			break
		at = _path[i]
		left -= far
	var to := at - me.state.pos
	return atan2(-to.x, -to.z) if to.x * to.x + to.z * to.z > 0.05 else atan2(-move.x, -move.z)


# --- Fighting ------------------------------------------------------------------------------


func _fight(c: PlayerCmd, d: ClassDef, enemy: GameServer.Player) -> Vector3:
	var tick := server.tick
	var s := me.state
	var g := d.weapon(s.slot)
	_seen_for += 1
	if _seen_for == 1:
		_go_for_head = _rng.randf() < [0.0, 0.10, 0.35][skill]
	_last_seen = enemy.state.pos
	_last_seen_tick = tick
	_wait_until = 0
	var ed := server.def_of(enemy)
	var down := GameConst.crouch_amount(enemy.state.crouch)
	var eye := s.eye()
	var tall := ed.height(down)
	var aim := enemy.state.pos + Vector3(0.0, tall * (0.88 if _go_for_head else 0.62), 0.0)
	var dist := (aim - eye).length()
	if g.kind == WeaponDef.Kind.LAUNCH:
		# At their feet, a bit ahead of them, and higher the further away they are.
		var time := dist / g.shell.throw_speed
		aim = enemy.state.pos + Vector3(enemy.state.vel.x, 0.0, enemy.state.vel.z) * time * [0.2, 0.55, 0.9][skill] + Vector3(0.0, 0.35 + 0.5 * g.shell.gravity * time * time, 0.0)
	var gap := aim - eye
	var steady := lerpf(1.0, 0.17 if g.scope else 0.8, s.aim_amount(g))
	if g.pellets > 1 or g.kind != WeaponDef.Kind.BULLETS:
		steady *= 1.3 # one good hit is enough with these
	_wander_aim(tick, 2.2 if decoy else steady)
	var off := _turn_to(atan2(-gap.x, -gap.z) + _error.x, atan2(gap.y, Vector2(gap.x, gap.z).length()) + _error.y + _climb)

	# Badly hurt, or out of ammo in front of somebody: get out of sight for a moment.
	if not decoy and skill > 0 and _hid_this_life < 2 and (tick + me.id) % 10 == 0:
		var weak := me.health < d.health * 0.38 and enemy.health > me.health
		var empty := s.reload_t > 25 and dist < 22.0
		if (weak and _rng.randf() < 0.5) or (empty and _rng.randf() < 0.25):
			_hide_at = _find_cover(enemy.state.eye())
			if _hide_at != Vector3.INF:
				_hid_this_life += 1
				_hide_until = tick + _rng.randi_range(120, 210)
				_path.clear()
				_repath = 0

	# Keep moving while fighting.
	if tick >= _strafe_until:
		var stop: float = 0.0 if decoy else [0.35, 0.22, 0.10][skill] # now and then they plant their feet
		_strafe = 0.0 if _rng.randf() < stop else [-1.0, 1.0][_rng.randi() % 2]
		_strafe_until = tick + _rng.randi_range(DODGE_TIME[skill].x, DODGE_TIME[skill].y)
		if d.primary.scope and dist > 16.0 and _rng.randf() < 0.55:
			_strafe = 0.0
			_crouch_until = _strafe_until
	var toward := Vector3(gap.x, 0.0, gap.z).normalized()
	var side := toward.cross(Vector3.UP)
	if _strafe != 0.0 and (tick + me.id) % 8 == 0:
		var knee := s.pos + Vector3(0, 0.7, 0)
		if server.world.ray_world(knee, knee + side * _strafe * 1.1):
			_turn_around(tick) # a wall there
	# Right in front of somebody a full-speed dodge is nearly impossible to follow.
	side *= _strafe * lerpf(0.48 + 0.12 * skill, 1.0, clampf((dist - 3.0) / 9.0, 0.0, 1.0))
	var kind: String = WeaponModel.KINDS.get(d.primary.model, "rifle") if d.primary.kind != WeaponDef.Kind.LAUNCH else "smg" # not as close as a shotgun
	var ideal: float = PREFERRED_RANGE.get(kind, 10.0)
	if _slot == GameConst.Slot.MELEE:
		ideal = MELEE_RANGE
	elif _slot == GameConst.Slot.SECOND and d.secondary.pellets > 1:
		ideal = 2.5
	# Somebody upstairs, and too far away for this gun: no use standing in the open. Get out of sight, and go in there.
	if not decoy and skill > 0 and enemy.state.pos.y - s.pos.y > ABOVE and dist > ideal + 8.0 and not d.primary.scope and _seen_for > 45 and _hid_this_life < 3 and (tick + me.id) % 15 == 0 and server.map.lookouts > 0.0 and _rng.randf() < 0.3:
		_hide_at = _find_cover(enemy.state.eye())
		if _hide_at != Vector3.INF:
			_hid_this_life += 1
			_hide_until = tick + _rng.randi_range(60, 130)
			_path.clear()
			_repath = 0
			server.bot_map.note_nest(me.team, enemy.state.pos, tick)
	var push := clampf((dist - ideal) / 5.0, -1.0, 1.0)
	var move := side + toward * push
	_dodging = true
	if dist > ideal + 9.0 and not d.primary.scope and _way == Way.MIDDLE:
		move = _walk_to(enemy.state.pos, tick) * 1.6 + side * 0.4 # longer than 1.4 means: run
		_dodging = false
		if off > 0.6:
			return move
	if tick < _crouch_until and not decoy:
		c.buttons |= PlayerCmd.CROUCH
	if _rng.randf() < [0.0006, 0.0012, 0.0024][skill] * (2.0 if decoy else 1.0):
		c.buttons |= PlayerCmd.JUMP

	# Pull out the second weapon when the main gun runs dry, or when a sniper gets jumped. Carl uses
	# his launcher whenever it's loaded and nobody is too close for it. Fists and bats are for when both
	# are empty and somebody stands right there. Some just like them.
	var second := _slot == GameConst.Slot.SECOND
	var scatter := d.secondary.pellets > 1
	if not decoy and _slot == GameConst.Slot.MELEE:
		if dist > (7.0 if _brawler else 4.0) or (not _brawler and (s.ammo > 0 or s.pistol_ammo > 0) and _rng.randf() < 0.02):
			_slot = GameConst.Slot.MAIN
	elif not decoy and dist < (4.5 if _brawler else 2.6) and (_brawler or s.loaded() == 0 and (s.ammo == 0 and s.pistol_ammo == 0 or s.reload_t > 30)):
		_slot = GameConst.Slot.MELEE
	elif not decoy and d.primary.kind == WeaponDef.Kind.LAUNCH:
		var near := 7.0 if scatter else (75.0 if d.secondary.automatic else 25.0)
		if not second and ((s.ammo == 0 and dist < near) or dist < 4.5 or (dist > 32.0 and dist < near)):
			_slot = GameConst.Slot.SECOND
		elif second and dist > near + 2.0:
			_slot = GameConst.Slot.MAIN
		elif second and s.ammo > 0 and dist > 6.0 and dist < 32.0 and tick % 10 == 0 and _rng.randf() < 0.35:
			_slot = GameConst.Slot.MAIN
	elif not decoy and skill > 0:
		var reach := 7.0 if scatter else 16.0
		if not second and ((s.ammo == 0 and dist < reach) or (d.primary.scope and dist < minf(6.0, reach))):
			_slot = GameConst.Slot.SECOND
		elif second and (s.pistol_ammo == 0 or dist > (12.0 if d.primary.scope else 22.0) * reach / 16.0):
			_slot = GameConst.Slot.MAIN

	var far: float = AIM_FROM.get(WeaponModel.KINDS.get(g.model, "rifle"), 10.0)
	var sights := dist > far and not decoy
	if sights:
		c.buttons |= PlayerCmd.AIM
	var tolerance := 0.05 + 0.5 / maxf(dist, 1.0)
	if decoy:
		tolerance *= 2.5
	var in_range := dist < (minf(24.0, minf(g.falloff_full * 0.8, 100.0 / maxf(g.pattern + g.hip_spread * 0.35, 0.1))) if g.pellets > 1 else 75.0) # no use spraying a wide one from far off
	if g.kind == WeaponDef.Kind.SWING:
		in_range = dist < g.max_range + 0.2
		tolerance = 0.5
	elif g.kind == WeaponDef.Kind.LAUNCH:
		in_range = dist > 4.5
	# Shoot in bursts, like people do. The aim climbs meanwhile, and they are slow to correct it.
	if tick >= _pause_until and tick >= _burst_until:
		_burst_until = tick + _rng.randi_range(20, 50)
		_pause_until = _burst_until + _rng.randi_range(12, 34) * (3 if decoy else 1)
	_climb *= 0.965
	if _seen_for > REACTION[skill] and off < tolerance and in_range and tick < _burst_until:
		if not sights or not g.scope or s.aim_amount(g) > 0.95:
			if g.automatic or tick % 11 == 0:
				c.buttons |= PlayerCmd.FIRE
				if s.cooling() <= 1 and g.automatic:
					_climb += deg_to_rad(g.kick_up) * [0.8, 0.5, 0.3][skill]
	if not decoy:
		_use_ability(d, enemy, dist, off)
	return move


## Somebody just went behind something thin. Better bots send a few bullets after them.
func _shoot_through(c: PlayerCmd, d: ClassDef, tick: int) -> bool:
	var s := me.state
	var g := d.weapon(s.slot)
	if skill == 0 or tick - _last_seen_tick > 40 or g.kind != WeaponDef.Kind.BULLETS or s.reload_t > 0 or s.loaded() == 0:
		return false
	var eye := s.eye()
	var to := _last_seen + Vector3(0.0, 1.0, 0.0) - eye
	if _through_for != _last_seen_tick:
		_through_for = _last_seen_tick
		_through_until = 0
		if _rng.randf() < [0.0, 0.35, 0.6][skill] and to.length() < 30.0:
			Piercing.trace(server.world, eye, to.normalized(), to.length(), g.pierce, server.tick, func(_o: SimWorld.Door) -> bool: return false)
			if not Piercing.stopped and not Piercing.holes.is_empty() and Piercing.strength(INF) >= 0.4:
				_through_until = tick + _rng.randi_range(15, 35)
	if tick >= _through_until:
		return false
	_wander_aim(tick, 1.6)
	var off := _turn_to(atan2(-to.x, -to.z) + _error.x, atan2(to.y, Vector2(to.x, to.z).length()) + _error.y)
	if off < 0.10 and (g.automatic or tick % 11 == 0):
		c.buttons |= PlayerCmd.FIRE
	return true


## Not getting anywhere: is it something that can break?
func _look_what_blocks(tick: int) -> void:
	var way := Vector3(_going.x, 0.0, _going.z)
	if way.length_squared() < 0.01:
		return
	var knee := me.state.pos + Vector3(0.0, 0.45, 0.0)
	if server.world.ray_world(knee, knee + way.normalized() * 1.3) and server.world.ray_prop != 0:
		var p := server.world.get_prop(server.world.ray_prop)
		if p.def.light or p.def.health < 200.0:
			_smash = p.id
			_smash_until = tick + 90


## Shoots or hits what's in the way.
func _smash_it(c: PlayerCmd, d: ClassDef) -> bool:
	var p := server.world.get_prop(_smash)
	var g := d.weapon(me.state.slot)
	if p == null or p.broken or p.distance_to(me.state.pos) > 3.0:
		_smash_until = 0
		return false
	if not decoy and p.distance_to(me.state.pos) < 1.4 and p.distance_to(me.state.eye()) < d.melee.max_range:
		_slot = GameConst.Slot.MELEE # that's what they're for
	if g.kind == WeaponDef.Kind.LAUNCH:
		return true
	var to := p.middle - me.state.eye()
	var off := _turn_to(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
	if off < 0.15 and (g.automatic or server.tick % 11 == 0):
		c.buttons |= PlayerCmd.FIRE
	return true


func _turn_around(tick: int) -> void:
	_strafe = -_strafe if _strafe != 0.0 else [-1.0, 1.0][_rng.randi() % 2]
	_strafe_until = tick + _rng.randi_range(DODGE_TIME[skill].x, DODGE_TIME[skill].y)


## A place nearby that the enemy can't see right now.
func _find_cover(from_eye: Vector3) -> Vector3:
	var pos := me.state.pos
	var away := pos - from_eye
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.01 else Vector3.FORWARD
	var best := Vector3.INF
	var best_far := INF
	for i in 20:
		var p := server.nav.ground(me.team, pos + away.rotated(Vector3.UP, _rng.randf_range(-1.9, 1.9)) * _rng.randf_range(3.0, 10.0))
		if p == Vector3.INF:
			continue # not walkable
		var far := p.distance_to(pos)
		if far < best_far and far > 1.5 and server.world.ray_sight(from_eye, p + Vector3(0, 1.5, 0), server.tick) and server.world.ray_sight(from_eye, p + Vector3(0, 0.6, 0), server.tick):
			best = p
			best_far = far
	return best


## Nobody can shoot back in there. Head for the nearest bank, and rather not for the one they are on.
func _out_of_the_water(enemy: GameServer.Player, tick: int) -> Vector3:
	var pos := me.state.pos
	if tick >= _bank_check:
		_bank_check = tick + 30
		_bank = Vector3.INF
		var best := INF
		for k in 16:
			var yaw := TAU * k / 16.0
			var dir := Vector3(-sin(yaw), 0.0, -cos(yaw))
			for i in range(1, 9):
				var p := server.nav.ground(me.team, Vector3(pos.x, server.world.water_at(pos), pos.z) + dir * i * 1.2)
				if p == Vector3.INF:
					continue
				var score := i * 1.2
				if enemy != null:
					score += maxf(9.0 - p.distance_to(enemy.state.pos), 0.0)
				if score < best:
					best = score
					_bank = p
				break
	if _bank == Vector3.INF:
		return _going
	var way := _bank - pos
	way.y = 0.0
	_turn_to(atan2(-way.x, -way.z), 0.0, 0.6)
	if way.length_squared() < 0.6: # and on, up the bank
		_bank += way.normalized() * 1.5
	return way.normalized()


## In a fight on the edge of the creek: don't dodge into it.
func _stay_dry(move: Vector3) -> Vector3:
	if move.length_squared() < 0.02 or server.nav.wet_at(me.state.pos) > 0:
		return move
	var ahead := move.normalized() * 1.5
	for turn: float in [0.0, 0.8, -0.8, 1.6, -1.6]:
		var p := me.state.pos + ahead.rotated(Vector3.UP, turn)
		if server.nav.wet_at(Vector3(p.x, server.world.water - 0.5, p.z)) == 0 or server.nav.ground(me.team, p) != Vector3.INF: # or on a bridge
			if turn != 0.0 and signf(turn) != signf(_strafe):
				_strafe = -_strafe
			return move.rotated(Vector3.UP, turn)
	return Vector3.ZERO


## Runs for cover, reloads there, and comes back out.
func _take_cover(c: PlayerCmd, d: ClassDef, enemy: GameServer.Player) -> Vector3:
	var tick := server.tick
	var s := me.state
	if s.loaded() < d.weapon(s.slot).magazine and s.reload_t == 0:
		c.buttons |= PlayerCmd.RELOAD
	if s.pos.distance_squared_to(_hide_at) > 1.2:
		var move := _walk_to(_hide_at, tick)
		if move == Vector3.ZERO:
			_hide_until = 0
		else:
			_turn_to(atan2(-move.x, -move.z), 0.0)
		return move
	# There. Watch the way we came.
	var to := _last_seen - s.pos
	_turn_to(atan2(-to.x, -to.z), 0.0)
	if enemy != null:
		_hide_until = 0 # they followed us
	elif s.reload_t == 0 and s.loaded() >= d.weapon(s.slot).magazine and tick > _hide_until - 60:
		_hide_until = 0
	return Vector3.ZERO


func _look_for_enemies() -> void:
	var eye := me.state.eye()
	var facing := PlayerCmd.dir_from_angles(_yaw, 0.0)
	var blind := _is_blind()
	var best := 0
	var best_score := INF
	for o: GameServer.Player in server.players.values():
		if o.team == me.team or not o.alive or server.tick < o.protect_until:
			continue
		var to := o.state.pos + Vector3(0.0, 1.0, 0.0) - eye
		var dist := to.length()
		if dist > (75.0 if not blind else 2.5):
			continue
		var ahead := facing.dot(to / maxf(dist, 0.01))
		if ahead < 0.25 and dist > 4.0 and o.id != _target:
			continue # behind us
		if int(_ignored.get(o.id, 0)) > server.tick and dist > 14.0:
			continue
		if server.world.ray_sight(eye, eye + to, server.tick):
			var top := server.def_of(o).height(GameConst.crouch_amount(o.state.crouch)) - 0.12
			if server.world.ray_sight(eye, o.state.pos + Vector3(0.0, top, 0.0), server.tick):
				continue # something's in the way
		var score := dist * (0.6 if o.id == _target else 1.0)
		if score < best_score:
			best_score = score
			best = o.id
	# Not every speck at the end of the street is worth stopping for.
	if best != 0 and best != _target and not decoy and not server.defs[me.class_index].primary.scope:
		var far: float = server.players[best].state.pos.distance_to(me.state.pos)
		if _rng.randf() < clampf((far - 20.0) / 40.0, 0.0, 0.65):
			_ignored[best] = server.tick + _rng.randi_range(150, 400)
			best = 0
	if best != _target:
		_seen_for = 0
		_climb = 0.0
	_target = best


## An enemy's RC car coming our way. Better bots notice it more often.
func _find_car_target() -> Vector3:
	if decoy:
		return Vector3.INF
	if (server.tick + me.id) % 9 == 0:
		_car_target = 0
		var eye := me.state.eye()
		for o: GameServer.Player in server.players.values():
			if o.team == me.team or not o.state.car_on:
				_car_decided.erase(o.id)
				continue
			var at := RcCar.middle(o.state.car_pos)
			if at.distance_squared_to(eye) > 400.0 or server.world.ray_sight(eye, at + Vector3(0, 0.1, 0), server.tick):
				continue
			if not _car_decided.has(o.id):
				_car_decided[o.id] = _rng.randf() < [0.3, 0.6, 0.9][skill]
			if _car_decided[o.id]:
				_car_target = o.id
		for m in server.mines: # a claymore of theirs is worth a shot too
			var at := Claymore.middle(m.at)
			if m.team == me.team or m.trips_at > 0 or at.distance_squared_to(eye) > 250.0 or at.distance_squared_to(eye) < 30.0 or server.world.ray_sight(eye, at + (eye - at).normalized() * 0.2, server.tick):
				continue
			if not _in_doubt.has(m.id):
				_in_doubt[m.id] = _rng.randf() < [0.2, 0.5, 0.85][skill]
			if _in_doubt[m.id]:
				return at
	elif not server.mines.is_empty():
		for m in server.mines:
			if m.team != me.team and _in_doubt.get(m.id, false) and Claymore.middle(m.at).distance_squared_to(me.state.eye()) < 250.0:
				return Claymore.middle(m.at)
	var who: GameServer.Player = server.players.get(_car_target)
	return RcCar.middle(who.state.car_pos) if who != null and who.state.car_on else Vector3.INF


func _shoot_at_car(c: PlayerCmd, d: ClassDef, at: Vector3) -> void:
	var gap := at - me.state.eye()
	_wander_aim(server.tick, 0.8)
	var off := _turn_to(atan2(-gap.x, -gap.z) + _error.x, atan2(gap.y, Vector2(gap.x, gap.z).length()) + _error.y)
	_seen_for += 1
	if _seen_for > REACTION[skill] and off < 0.05 + 0.4 / maxf(gap.length(), 1.0) and (d.weapon(me.state.slot).automatic or server.tick % 11 == 0):
		c.buttons |= PlayerCmd.FIRE


## A concussion grenade got us, and it's still all white.
func _is_blind() -> bool:
	return server.tick < me.dazed_until - roundi(me.dazed_for * (1.0 - BLIND_FOR))


func _wander_aim(tick: int, scale: float) -> void:
	if tick >= _error_until:
		_error_until = tick + _rng.randi_range(12, 34)
		var size := AIM_ERROR[skill] * scale * (4.0 if server.tick < me.dazed_until else 1.0)
		_error_to = Vector2(_rng.randfn(0.0, size), _rng.randfn(0.0, size * 0.6))
	_error = _error.lerp(_error_to, 0.12)


## Turns the view toward an angle and returns how far off it still is.
func _turn_to(yaw: float, pitch: float, rate := 1.0) -> float:
	var most := TURN_SPEED[skill] * GameConst.DT * rate * (0.4 if server.tick < me.dazed_until else 1.0)
	var dy := wrapf(yaw - _yaw, -PI, PI)
	var dp := pitch - _pitch
	# Fast when far away, gentle at the end, like a hand on a mouse.
	_yaw = wrapf(_yaw + clampf(dy * 0.22, -most, most), -PI, PI)
	_pitch = clampf(_pitch + clampf(dp * 0.22, -most, most), -1.4, 1.4)
	return absf(wrapf(yaw - _yaw, -PI, PI)) + absf(pitch - _pitch)


# --- Abilities -------------------------------------------------------------------------------


## In the middle of a fight.
func _use_ability(d: ClassDef, enemy: GameServer.Player, dist: float, off: float) -> void:
	var s := me.state
	if s.ability_cd > 0 or s.stow_t > 0 or s.ability_t > 0:
		if s.charging: # steer into them
			_turn_to(atan2(-(enemy.state.pos.x - s.pos.x), -(enemy.state.pos.z - s.pos.z)), 0.0, 2.0)
		return
	var eager := 0.6 + 0.5 * skill
	match d.ability_type:
		ClassDef.Ability.CHARGE:
			if dist > 2.0 and dist < d.ability_speed * d.ability_duration * 0.95 and off < 0.35 and absf(enemy.state.pos.y - s.pos.y) < 1.2 and _rng.randf() < 0.05 * eager:
				_press_ability = true
		ClassDef.Ability.DECOY:
			if dist > 6.0 and dist < 35.0 and _rng.randf() < 0.012 * eager:
				_press_ability = true
		ClassDef.Ability.HELLFIRE:
			if s.slot == 0 and dist > 6.0 and off < 0.4 and _rng.randf() < 0.02 * eager:
				_press_ability = true


## With nobody in sight: Jim sends his RC car ahead towards the last trouble he saw or heard, or
## just down the road.
func _quiet_ability(d: ClassDef, tick: int) -> void:
	var s := me.state
	if s.ability_cd > 0 or s.stow_t > 0 or s.ability_t > 0 or tick < _next_ability:
		return
	match d.ability_type:
		ClassDef.Ability.RC_CAR:
			_next_ability = tick + 45
			var noise := server.nearest_noise(s.pos, me.team, 60.0)
			var trouble := _last_seen if tick - _last_seen_tick < 400 else noise
			var far := trouble.distance_to(s.pos) if trouble != Vector3.INF else 0.0
			if (far > 10.0 and far < 60.0 and _rng.randf() < 0.6) or _rng.randf() < 0.08:
				_last_seen = trouble if trouble != Vector3.INF else Vector3.ZERO
				_press_ability = true


## Driving the RC car toward whoever is closest to it.
func _drive(c: PlayerCmd, _d: ClassDef) -> PlayerCmd:
	var s := me.state
	var tick := server.tick
	var from := s.car_pos
	var goal := _last_seen
	var best := INF
	for o: GameServer.Player in server.players.values():
		if o.team != me.team and o.alive:
			var dist := o.state.pos.distance_to(from)
			if dist < best and (dist < 25.0 or o.id == _target):
				best = dist
				goal = o.state.pos
	if best == INF and from.distance_squared_to(goal) < 9.0:
		# Nobody here any more. Carry on towards their side.
		goal = from + server.enemy_direction(me.team, from) * 14.0
		_last_seen = server.nav.closest(me.team, goal)
	if tick >= _repath and server.nav.may_ask(tick):
		_repath = tick + 25
		_path = server.nav.path(me.team, from, goal, true)
		_path_at = 0
	var way := _next_step(from)
	if way == Vector3.ZERO:
		way = Vector3(goal.x - from.x, 0.0, goal.z - from.z).normalized()
	_turn_to(atan2(-way.x, -way.z), 0.0, 1.6)
	c.set_look(_yaw, _pitch)
	c.move_y = 127
	if best < 1.9 or (best < 2.8 and _rng.randf() < 0.08) or s.ability_t < 4:
		c.buttons |= PlayerCmd.ABILITY if (tick & 1) else 0
	if s.car_vel.length_squared() < 0.3 and s.ability_t < 700 and tick % 30 == 0:
		c.buttons |= PlayerCmd.JUMP
	return c
