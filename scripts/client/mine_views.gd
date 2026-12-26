class_name MineViews
extends Node3D
## Draws every claymore that stands somewhere, with its laser and its beeps, and the outline of the
## one in our hands at the place where it would go.

class View:
	var id := 0
	var since := 0 ## server tick
	var ends := 0
	var team := 0
	var mine := false ## we just put it down, and the server hasn't said anything about it yet
	var waited := 0.0
	var node: Node3D
	var light: MeshInstance3D
	var next_beep := 0.0
	var blink := 0.0

const BEEP := 66.0 ## ticks between two beeps...
const HURRY := 16.0 ## ...and during the last three seconds
const LAST := 180
const GIVE_UP := 1.0 ## seconds until one that the server doesn't know disappears

var _views: Array[View] = []
var _world: SimWorld
var _ghost: MeshInstance3D
var _good: StandardMaterial3D
var _bad: StandardMaterial3D


func setup(world: SimWorld) -> void:
	_world = world
	_good = _see_through(Color(0.55, 0.85, 1.0, 0.45))
	_bad = _see_through(Color(1.0, 0.32, 0.25, 0.40))


static func _see_through(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	return m


## The outline of the one we're holding, or nothing.
func show_ghost(on: bool, at := Transform3D.IDENTITY, good := false) -> void:
	if not on:
		if _ghost != null:
			_ghost.visible = false
		return
	if _ghost == null:
		_ghost = Things.add(self, "claymore", _good)
		_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.visible = true
	_ghost.material_override = _good if good else _bad
	_ghost.global_transform = at


## Ours shows the moment we click.
func place_mine(at: Transform3D, team: int, tick: int, ticks: int, reach: float) -> void:
	_add(0, at, team, tick, ticks, reach).mine = true


func on_placed(id: int, at: Transform3D, team: int, since: int, ticks: int, reach: float, ours: bool) -> void:
	if ours:
		for i in _views.size():
			if _views[i].mine:
				_drop(i)
				break
	_add(id, at, team, since, ticks, reach)


func gone(id: int) -> void:
	for i in _views.size():
		if _views[i].id == id:
			_drop(i)
			return


## Somebody walked in front of it.
func click(id: int) -> void:
	for v in _views:
		if v.id == id:
			Sfx.play_at("mine_click", v.node.global_position, 1.0, 1.0, 0.02)


func forget() -> void:
	while not _views.is_empty():
		_drop(0)


func _drop(i: int) -> void:
	_views[i].node.queue_free()
	_views.remove_at(i)


func _add(id: int, at: Transform3D, team: int, since: int, ticks: int, reach: float) -> View:
	var v := View.new()
	v.id = id
	v.team = team
	v.since = since
	v.ends = since + ticks
	v.next_beep = since + 20.0
	v.node = Node3D.new()
	add_child(v.node)
	v.node.global_transform = at
	Things.add(v.node, "claymore", Things.material(GameConst.cloth_color(team)))
	var color := GameConst.team_color(team)
	v.light = Things.add(v.node, "claymore_light", _glowing(color.lightened(0.25)))
	v.light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The laser: as far as it would notice somebody, or up to the next wall.
	var from := at * Claymore.EYE
	var ahead := -at.basis.z
	var length := reach
	if _world.ray(from, from + ahead * reach, since):
		length = from.distance_to(_world.ray_pos)
	var beam := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.007, 0.007, length)
	beam.mesh = box
	beam.material_override = _glowing(Color(color.lightened(0.1), 0.85))
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = Claymore.EYE - Vector3(0.0, 0.0, length * 0.5)
	v.node.add_child(beam)
	if length < reach - 0.01:
		var dot := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.018
		ball.height = 0.036
		ball.radial_segments = 8
		ball.rings = 4
		dot.mesh = ball
		dot.material_override = _glowing(color.lightened(0.4))
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dot.position = Claymore.EYE - Vector3(0.0, 0.0, length)
		v.node.add_child(dot)
	_views.append(v)
	return v


static func _glowing(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## "view" is the moment of the match that is on screen, "now" the one our own things are at.
func update(dt: float, view: float, now: float) -> void:
	for i in range(_views.size() - 1, -1, -1):
		var v := _views[i]
		var t := now if v.mine else view
		v.node.visible = t >= v.since
		if v.mine:
			v.waited += dt
		if (v.mine and v.waited > GIVE_UP) or t > v.ends + 120:
			_drop(i)
			continue
		if not v.node.visible:
			continue
		v.blink -= dt
		if t >= v.next_beep:
			v.next_beep = maxf(v.next_beep, t - 5.0) + (BEEP if v.ends - t > LAST else HURRY)
			v.blink = 0.10
			Sfx.play_at("mine_beep", v.node.global_position, -15.0, 1.0, 0.0)
		v.light.visible = v.blink > 0.0
