class_name GrenadeViews
extends Node3D
## Draws every grenade in the air and on the ground. Our own flies the moment it leaves our hand;
## everybody else's follows the match clock, like the people who threw them.

class View:
	var g: Grenade
	var node: Node3D
	var mine := false
	var axis := Vector3.RIGHT
	var turn := 0.0
	var puff := 0.0
	var shown := Vector3.ZERO

const GIVE_UP := 90 ## ticks after its time is up without a bang: then it was a dud

var _views: Array[View] = []
var _world: SimWorld
var _effects: Effects


func setup(world: SimWorld, effects: Effects) -> void:
	_world = world
	_effects = effects


## We threw one, and don't wait for the server to say so.
func throw_mine(g: Grenade, color: Color) -> void:
	_add(g, true, color)


## The server says that somebody threw one.
func on_thrown(g: Grenade, me: int, color: Color) -> void:
	if g.owner == me:
		for v in _views:
			if v.mine and v.g.seq == g.seq:
				v.g.id = g.id
				return
	_add(g, false, color)


func blew_up(id: int) -> void:
	for i in _views.size():
		if _views[i].g.id == id:
			_drop(i)
			return


func forget() -> void:
	while not _views.is_empty():
		_drop(0)


## The ones that could hurt us: everybody's but our team's, unless it's our own. Gives back the
## places of those whose blast reaches this far.
func dangers(at: Vector3, team: int, reach: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for v in _views:
		if (v.mine or v.g.team != team) and v.node.visible and v.shown.distance_to(at + Vector3(0, 0.9, 0)) < reach:
			out.append(v.shown)
	return out


func places() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for v in _views:
		if v.node.visible:
			out.append(v.shown)
	return out


func _add(g: Grenade, mine: bool, color: Color) -> void:
	var v := View.new()
	v.g = g
	v.mine = mine
	v.node = Node3D.new()
	v.node.scale = Vector3.ONE * 1.35 # a bit bigger than life, so you can see it coming
	add_child(v.node)
	Things.add(v.node, "grenade", Things.material(color))
	v.node.position = g.pos
	v.node.visible = mine
	v.shown = g.pos
	var flat := Vector3(g.vel.x, 0.0, g.vel.z)
	v.axis = (flat.normalized().cross(Vector3.UP) if flat.length() > 0.1 else Vector3.RIGHT) * -1.0
	_views.append(v)


func _drop(i: int) -> void:
	_views[i].node.queue_free()
	_views.remove_at(i)


## Our own ones go one tick further, together with ourselves.
func step_mine(tick: float) -> void:
	for v in _views:
		if not v.mine:
			continue
		if v.g.is_over():
			# It went off right here. We only hear about it a moment later.
			v.g.before = v.g.pos
			v.g.age += 1
		else:
			_step(v, tick)


func _step(v: View, tick: float) -> void:
	v.g.step(_world, tick)
	if v.g.bump > 1.2 and v.node.visible:
		Sfx.play_at("grenade_bounce", v.g.pos, clampf(-19.0 + v.g.bump * 1.7, -15.0, 0.0), 1.0, 0.09)


## "view" is the moment of the match that is on screen, "part" how far we are into our own tick.
func update(dt: float, view: float, part: float) -> void:
	for i in range(_views.size() - 1, -1, -1):
		var v := _views[i]
		var g := v.g
		var since := view - g.thrown_at
		if not v.mine:
			v.node.visible = since >= 0.0
			while g.age < since and g.age < g.fuse + GIVE_UP + 1:
				_step(v, g.thrown_at + g.age + 1)
			part = clampf(since - (g.age - 1), 0.0, 1.0)
		if g.age > g.fuse + GIVE_UP or (v.mine and g.id == 0 and g.age > 75):
			_drop(i)
			continue
		var at := g.before.lerp(g.pos, clampf(part, 0.0, 1.0))
		var speed := g.vel.length()
		v.turn += dt * (minf(speed, 14.0) * 1.35)
		v.node.position = at
		v.node.basis = (Basis(v.axis, v.turn) * Basis(Vector3.BACK, 0.35)).scaled(Vector3.ONE * 1.35)
		v.shown = at
		v.puff -= dt
		if v.puff <= 0.0 and speed > 3.0 and v.node.visible:
			v.puff = 0.03
			_effects.smoke_trail(at)
