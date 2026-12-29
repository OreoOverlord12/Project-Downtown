class_name Claymore
extends RefCounted
## Rules of the mine that both sides need: where it can stand, and who sets it off.

const REACH := 2.7 ## meters from the eyes to where it goes
const DROP := 1.8 ## how far down to look for the floor
const HALF_ANGLE := 0.90 ## radians to both sides of its laser
const EYE := Vector3(0.0, 0.143, -0.02) ## where the laser comes out
const TOUCH := 0.17 ## shots this close to its middle set it off

## Results of find()
static var at := Transform3D.IDENTITY


## Looks for a spot for the claymore of somebody who looks where "c" says: on the floor or a wall
## within reach. Sets "at", also when it doesn't fit there. Doors and glass don't hold it.
static func find(s: PlayerState, c: PlayerCmd, w: SimWorld, tick: float) -> bool:
	return find_from(s.eye(), c.yaw(), c.aim_dir(), w, tick)


static func find_from(eye: Vector3, yaw: float, dir: Vector3, w: SimWorld, tick: float) -> bool:
	var end := eye + dir * REACH
	var hit := w.ray(eye, end, tick)
	var good := hit and w.ray_door == 0 and w.ray_pane == 0
	var spot := w.ray_pos
	var n := w.ray_normal if hit else Vector3.UP
	if not hit or (good and absf(n.y) < 0.7 and absf(n.y) > 0.30):
		# Nothing there, or too slanted: put it on the floor below.
		var from := spot - dir * 0.12
		good = w.ray(from, from + Vector3.DOWN * DROP, tick) and w.ray_door == 0 and w.ray_pane == 0 and w.ray_normal.y > 0.7
		spot = w.ray_pos
		n = w.ray_normal if good else Vector3.UP
	if n.y > 0.7:
		var ahead := Vector3(-sin(yaw), 0.0, -cos(yaw))
		ahead = (ahead - n * ahead.dot(n)).normalized()
		at = Transform3D(Basis(ahead.cross(n), n, -ahead), spot)
		return good and _has_room(spot + n * 0.10, w, tick)
	if absf(n.y) > 0.30:
		at = Transform3D(Basis(Vector3.UP, yaw), spot)
		return false # the ceiling
	var out := Vector3(n.x, 0.0, n.z).normalized()
	var side := Vector3.UP.cross(-out)
	at = Transform3D(Basis(side, Vector3.UP, -out), spot + out * 0.040 - Vector3(0.0, 0.085, 0.0))
	# The wall has to be there on both sides of it.
	for x: float in [-0.08, 0.08]:
		var p := spot + side * x + out * 0.10
		if not w.ray(p, p - out * 0.16, tick) or w.ray_door != 0 or w.ray_pane != 0:
			return false
	return good


static func _has_room(p: Vector3, w: SimWorld, tick: float) -> bool:
	return p.y > w.water_at(p) and not w.ray(p, p + Vector3.UP * 0.12, tick)


## Would somebody whose feet are here set off a mine that stands at "xf"? "reach" is in meters.
static func sees(xf: Transform3D, reach: float, feet: Vector3, crouch: float) -> bool:
	var from := xf * EYE
	var tall := lerpf(GameConst.HULL_HEIGHT, GameConst.HULL_CROUCHED, crouch)
	var ahead := -xf.basis.z
	for up: float in [0.25, 0.55, 0.85]:
		var to := feet + Vector3(0.0, tall * up, 0.0) - from
		var far := to.length()
		if far < reach + GameConst.HULL_RADIUS and (far < 0.35 or to.dot(ahead) > far * cos(HALF_ANGLE)):
			return true
	return false


## The middle of it, for shots and blasts.
static func middle(xf: Transform3D) -> Vector3:
	return xf * Vector3(0.0, 0.085, 0.0)
