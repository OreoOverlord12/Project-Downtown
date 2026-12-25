class_name Mover
extends RefCounted
## Walks, slides, climbs steps and falls. Used for people and for Jim's RC car.
## Everything here must depend only on the arguments: no randomness, no clocks.

var pos := Vector3.ZERO ## feet
var vel := Vector3.ZERO
var on_ground := false
var step_height := GameConst.STEP_HEIGHT
var landed := 0.0
var bumped := 0.0 ## how hard we ran into a wall

var _ground_pos := Vector3.ZERO
var _ground_normal := Vector3.UP


static func accelerate(v: Vector3, dir: Vector3, wish_speed: float, accel: float) -> Vector3:
	var add := wish_speed - (v.x * dir.x + v.z * dir.z)
	if add <= 0.0 or wish_speed <= 0.0:
		return v
	return v + dir * minf(accel * wish_speed * GameConst.DT, add)


## One tick of moving with the current speed, on the ground or in the air.
func move(w: SimWorld) -> void:
	landed = 0.0
	bumped = 0.0
	var was_grounded := on_ground
	if on_ground:
		_slide(w)
	else:
		_fly(w)
	# Find out what we're standing on now.
	if was_grounded and vel.y <= 1.5:
		# Stick to the floor when walking down slopes and small steps.
		if _find_ground(w, step_height + 0.05):
			pos = _ground_pos
			on_ground = true
			vel.y = 0.0
		else:
			on_ground = false
	elif not on_ground and vel.y <= 0.01:
		if _find_ground(w, 0.03):
			pos = _ground_pos
			landed = maxf(landed, -vel.y)
			on_ground = true
			vel.y = 0.0


func _slide(w: SimWorld) -> void:
	vel.y = 0.0
	if vel.length_squared() < 0.000001:
		vel = Vector3.ZERO
		return

	# Follow the slope we're standing on.
	var ground := Vector3.UP
	if _find_ground(w, 0.06):
		ground = _ground_normal
	var motion := _on_slope(vel * GameConst.DT, ground)

	var last_wall := Vector3.ZERO
	for i in 5:
		if motion.length_squared() < 0.0000001:
			break
		if not w.sweep(pos, motion):
			pos += w.travel
			break
		pos += w.travel
		motion = w.remainder
		var n := w.normal
		if n.y >= GameConst.MIN_GROUND_Y:
			motion = _on_slope(Vector3(motion.x, 0.0, motion.z), n)
			continue
		if _step_up(w, motion):
			break
		var wall := Vector3(n.x, 0.0, n.z)
		if wall.length_squared() < 0.0001:
			break
		wall = wall.normalized()
		bumped = maxf(bumped, -vel.dot(wall))
		if last_wall != Vector3.ZERO and last_wall.dot(wall) < 0.99:
			# Wedged into a corner. Only keep motion that leaves both walls alone.
			var m2 := Vector3(motion.x, 0.0, motion.z).slide(wall)
			if m2.dot(last_wall) < -0.00001:
				vel = Vector3.ZERO
				break
		last_wall = wall
		motion = Vector3(motion.x, 0.0, motion.z).slide(wall)
		if vel.dot(wall) < 0.0:
			vel = vel.slide(wall)


static func _on_slope(flat: Vector3, n: Vector3) -> Vector3:
	return Vector3(flat.x, -(n.x * flat.x + n.z * flat.z) / maxf(n.y, 0.1), flat.z)


## Tries to walk up onto a low ledge or stair.
func _step_up(w: SimWorld, motion: Vector3) -> bool:
	var flat := Vector3(motion.x, 0.0, motion.z)
	if flat.length_squared() < 0.0000001:
		return false
	var toward := Vector3(-w.normal.x, 0.0, -w.normal.z)
	if toward.length_squared() < 0.0001:
		return false
	toward = toward.normalized()
	# Look straight down just behind the edge: is there a floor to step onto?
	var probe := w.point + toward * 0.04
	var top := Vector3(probe.x, pos.y + step_height + 0.02, probe.z)
	if not w.ray_floor(top, Vector3(probe.x, pos.y + 0.005, probe.z)):
		return false
	var rise := w.ray_pos.y - pos.y
	if rise <= 0.0 or rise > step_height or w.ray_normal.y < GameConst.MIN_GROUND_Y:
		return false
	# Up...
	w.sweep(pos, Vector3(0.0, rise + 0.03, 0.0))
	var lifted := pos + w.travel
	if lifted.y - pos.y < rise:
		return false
	# ...forward...
	w.sweep(lifted, flat)
	var forward := Vector3(w.travel.x, 0.0, w.travel.z)
	if forward.length_squared() < flat.length_squared() * 0.04:
		return false
	lifted += w.travel
	# ...and back down.
	w.sweep(lifted, Vector3(0.0, -(rise + 0.08), 0.0))
	pos = lifted + w.travel
	return true


func _fly(w: SimWorld) -> void:
	var motion := vel * GameConst.DT
	var last_plane := Vector3.ZERO
	for i in 5:
		if motion.length_squared() < 0.0000001:
			break
		if not w.sweep(pos, motion):
			pos += w.travel
			break
		pos += w.travel
		motion = w.remainder
		var n := w.normal
		if n.y >= GameConst.MIN_GROUND_Y and vel.y <= 0.0:
			# Landed. Keep the sideways speed.
			landed = maxf(landed, -vel.y)
			on_ground = true
			vel.y = 0.0
			motion = _on_slope(Vector3(motion.x, 0.0, motion.z), n)
			w.sweep(pos, motion)
			pos += w.travel
			break
		motion = motion.slide(n)
		if vel.dot(n) < 0.0:
			bumped = maxf(bumped, -Vector3(vel.x, 0.0, vel.z).dot(n))
			vel = vel.slide(n)
		if last_plane != Vector3.ZERO and vel.dot(last_plane) < -0.001:
			# Two surfaces at once: slide along the crease between them.
			var crease := last_plane.cross(n)
			if crease.length_squared() > 0.0001:
				crease = crease.normalized()
				vel = crease * vel.dot(crease)
				motion = crease * motion.dot(crease)
			else:
				vel = Vector3.ZERO
				break
		last_plane = n


func _find_ground(w: SimWorld, distance: float) -> bool:
	if not w.sweep(pos, Vector3(0.0, -distance, 0.0)):
		return false
	# Only take the up/down part, otherwise players creep downhill while standing still.
	_ground_pos = Vector3(pos.x, pos.y + w.travel.y, pos.z)
	_ground_normal = w.normal
	if w.normal.y >= GameConst.MIN_GROUND_Y:
		return true
	# The round bottom of the body is touching an edge. If there's flat floor right behind
	# that edge, we're standing on it.
	var out := Vector3(-w.normal.x, 0.0, -w.normal.z)
	if out.length_squared() < 0.0001:
		return false
	var probe := w.point + out.normalized() * 0.03
	if w.ray_floor(probe + Vector3(0.0, 0.08, 0.0), probe - Vector3(0.0, 0.08, 0.0)) and w.ray_normal.y >= GameConst.MIN_GROUND_Y:
		_ground_normal = Vector3.UP
		return true
	return false
