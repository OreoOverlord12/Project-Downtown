class_name GrenadeViews
extends Node3D
## Draws everything that was thrown or shot in an arc: grenades, Carl's bottles and the rounds of
## his launcher. Our own flies the moment it leaves our hand; everybody else's follows the match
## clock, like the people who threw them.

## One of our own that goes off by touching something just did, on this screen.
signal burst_here(g: Grenade)

class View:
	var g: Grenade
	var node: Node3D
	var mine := false
	var axis := Vector3.RIGHT
	var turn := 0.0
	var puff := 0.0
	var shown := Vector3.ZERO
	var size := 1.35
	var done := false ## it went off here already, before the server said so

const GIVE_UP := 90 ## ticks after its time is up without a bang: then it was a dud

var _views: Array[View] = []
var water: WaterViews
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


## The server says it went off at "at". True if we have shown that already.
func blew_up(id: int, at: Vector3) -> bool:
	for i in _views.size():
		if _views[i].g.id == id:
			var before := _views[i].done and _views[i].g.pos.distance_to(at) < 1.5
			_drop(i)
			return before
	return false


## What they lay on is gone.
func loosen(p: SimWorld.Prop) -> void:
	var list: Array[Grenade] = []
	for v in _views:
		list.append(v.g)
	Wreckage.loosen(list, p)


func forget() -> void:
	while not _views.is_empty():
		_drop(0)


## The ones that could hurt us: everybody's but our team's, unless it's our own. Gives back the
## places of those whose blast reaches this far, each with the size of the blast.
func dangers(at: Vector3, team: int) -> Array[Array]:
	var out: Array[Array] = []
	for v in _views:
		if (v.mine or v.g.team != team) and v.node.visible and v.g.kind in [GrenadeDef.Kind.NORMAL, GrenadeDef.Kind.CONCUSSION] and v.shown.distance_to(at + Vector3(0, 0.9, 0)) < v.g.def.radius + 1.2:
			out.append([v.shown, v.g.def.radius])
	return out


func places() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for v in _views:
		if v.node.visible and not v.g.bursts:
			out.append(v.shown)
	return out


func _add(g: Grenade, mine: bool, color: Color) -> void:
	var v := View.new()
	v.g = g
	v.mine = mine
	v.node = Node3D.new()
	v.size = 1.35 if g.kind != GrenadeDef.Kind.MOLOTOV else 1.15 # a bit bigger than life, so you can see it coming
	v.node.scale = Vector3.ONE * v.size
	add_child(v.node)
	var made := Things.add(v.node, g.def.model if g.def != null else "grenade", Things.material(color))
	if g.kind == GrenadeDef.Kind.SHELL: # it points where it flies, and its middle is on the way
		made.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0, 0.05))
	elif g.kind == GrenadeDef.Kind.MOLOTOV:
		v.node.add_child(ViewModel.burning_rag(false))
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
			if v.g.burst and not v.done:
				v.done = true
				v.node.visible = false
				burst_here.emit(v.g)


func _step(v: View, tick: float) -> void:
	v.g.step(_world, tick)
	if v.g.before.y > _world.water and v.g.pos.y <= _world.water and v.node.visible and not v.g.bursts:
		water.plop(v.g.pos.lerp(v.g.before, clampf((_world.water - v.g.pos.y) / maxf(v.g.before.y - v.g.pos.y, 0.001), 0.0, 1.0)), -3.0, 0.35)
	if v.g.bump > 1.2 and v.node.visible:
		Sfx.play_at("grenade_bounce", v.g.pos, clampf(-19.0 + v.g.bump * 1.7, -15.0, 0.0), 1.0, 0.09)


## "view" is the moment of the match that is on screen, "part" how far we are into our own tick.
func update(dt: float, view: float, part: float) -> void:
	for i in range(_views.size() - 1, -1, -1):
		var v := _views[i]
		var g := v.g
		var since := view - g.thrown_at
		if not v.mine:
			v.node.visible = since >= 0.0 and not v.g.burst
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
		if g.kind == GrenadeDef.Kind.SHELL:
			if speed > 0.1:
				v.node.basis = Basis.looking_at(g.vel, Vector3.UP if absf(g.vel.normalized().y) < 0.98 else Vector3.RIGHT).scaled(Vector3.ONE * v.size)
		else:
			v.node.basis = (Basis(v.axis, v.turn) * Basis(Vector3.BACK, 0.35)).scaled(Vector3.ONE * v.size)
		v.shown = at
		v.puff -= dt
		if v.puff <= 0.0 and speed > 3.0 and v.node.visible:
			v.puff = 0.03 if not g.bursts else 0.014
			_effects.smoke_trail(at, g.kind == GrenadeDef.Kind.MOLOTOV)
