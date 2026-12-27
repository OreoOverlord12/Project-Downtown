class_name Piercing
extends RefCounted
## The way of a bullet through thin things. The server and the player who shoots work it out the same
## way, so what you see is what counts.
##
## A gun has a certain push (WeaponDef.pierce). Everything a bullet goes through takes some of that:
## see Breakable. The damage goes down along with it. When too little is left, the bullet stays in
## there. Walls, floors, cars and everything else that can't break always stop it.

const LEAST := 0.2 ## with less than this much of its damage left, a bullet stops
const MOST := 2 ## things it can go through at most, windows and chain-link not counted
const MOST_GLASS := 3

class Hole:
	var at := 0.0 ## meters from the eye
	var pos := Vector3.ZERO
	var normal := Vector3.UP
	var out := Vector3.ZERO ## where it comes out again
	var door := 0
	var pane := 0
	var prop := 0
	var before := 1.0 ## how strong the bullet was when it got there, 0 to 1
	var after := 1.0

# Results of the last trace(). What stopped the bullet is in SimWorld.ray_door, ray_pos and so on.
static var holes: Array[Hole] = []
static var reach := 0.0
static var stopped := false


## Follows a bullet. "open" is asked about every closed door in its way, and says whether the shooter is
## walking through that one.
static func trace(w: SimWorld, eye: Vector3, dir: Vector3, far: float, pierce: float, tick: float, open: Callable) -> void:
	holes = []
	var skip: Array[RID] = []
	var left := pierce
	var solid := 0
	var glass := 0
	while true:
		stopped = w.ray_through(eye, eye + dir * far, tick, skip, true)
		reach = far
		if not stopped:
			return
		reach = eye.distance_to(w.ray_pos)
		var cost := INF
		var clear := false
		var long := 0.03
		if w.ray_door != 0:
			var d := w.get_door(w.ray_door)
			if open.call(d):
				skip.append(w.ray_body)
				continue
			clear = d.glass
			if clear:
				cost = Breakable.GLASS_STOPS
			elif d.keeps_out < 0: # the doors of the houses stop everything
				cost = Breakable.METAL_DOOR_STOPS if d.style == MapDoor.Style.METAL else Breakable.DOOR_STOPS
		elif w.ray_pane != 0:
			clear = true
			cost = Breakable.GLASS_STOPS
		elif w.ray_prop != 0:
			var p := w.get_prop(w.ray_prop)
			long = p.way_through(eye, dir)
			# The face of a sign or a few leaves take less out of it than the thing itself.
			cost = p.def.stops * clampf(long / p.def.thick, 0.2 if p.only_parts(eye, dir) else 0.6, 2.0)
			clear = p.def.sheer
		if clear:
			glass += 1
		else:
			solid += 1
		if left - cost < pierce * LEAST or pierce <= 0.0 or solid > MOST or glass > MOST_GLASS:
			return
		var h := Hole.new()
		h.at = reach
		h.pos = w.ray_pos
		h.normal = w.ray_normal
		h.out = w.ray_pos + dir * long
		h.door = w.ray_door
		h.pane = w.ray_pane
		h.prop = w.ray_prop
		h.before = left / pierce
		left -= cost
		h.after = left / pierce
		holes.append(h)
		if w.ray_prop != 0:
			skip.append_array(SimWorld.bodies_of(w.get_prop(w.ray_prop)))
		else:
			skip.append(w.ray_body)


## How much of its damage the bullet still has this many meters away.
static func strength(at: float) -> float:
	var out := 1.0
	for h in holes:
		if h.at < at:
			out = h.after
	return out
