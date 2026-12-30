class_name PaneViews
extends Node3D
## Draws all windows: like new, cracked, or with only a few shards left in the frame. The
## server decides when one breaks.

class View:
	var pane: SimWorld.Pane
	var bars := Vector2i.ZERO ## the first of its bars in the list, and how many
	var color := Color.WHITE
	var damage := 0.0 ## as shown right now, which can be a moment behind
	var broken := false
	var rooms := "" ## what is behind it, see MapLook
	var counted := false ## and whether that knows it's broken
	var waiting: Array[Array] = [] ## changes to show once the match clock gets there

const BROKEN := 255

var _views: Array[View] = []
var _world: SimWorld
var _look: MapLook
var _effects: Effects
var _glass := MultiMesh.new()
var _bars := MultiMesh.new()
var _bar_at: Array[Transform3D] = []


func setup(map: GameMap, world: SimWorld, effects: Effects) -> void:
	_world = world
	_effects = effects
	if world.panes.is_empty():
		return
	for n in map.get_children():
		if n is MapLook:
			_look = n
	var list := map.solids.panes
	var colors := PackedColorArray()
	for i in world.panes.size():
		var v := View.new()
		v.pane = world.panes[i]
		v.rooms = _look.rooms_at(v.pane.pos) if _look != null else ""
		var o := i * MapSolids.PANE
		v.color = Color(list[o + 9], list[o + 10], list[o + 11])
		v.bars.x = _bar_at.size()
		# Thin bars that hold small windows together. They go when the glass goes.
		var p := v.pane
		var across := int(list[o + 6])
		var up := int(list[o + 7])
		var xf := Transform3D(Basis(Vector3.UP, p.yaw), p.pos)
		for k in range(1, across):
			_bar_at.append(xf * Transform3D(Basis.from_scale(Vector3(0.035, p.height - 0.11, 0.04)), Vector3(-p.width * 0.5 + p.width * k / across, 0, 0)))
		for k in range(1, up):
			_bar_at.append(xf * Transform3D(Basis.from_scale(Vector3(p.width - 0.11, 0.035, 0.04)), Vector3(0, -p.height * 0.5 + p.height * k / up, 0)))
		v.bars.y = _bar_at.size() - v.bars.x
		for k in v.bars.y:
			colors.append(v.color)
		_views.append(v)
	var square := QuadMesh.new()
	square.size = Vector2.ONE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/pane.gdshader")
	_add(_glass, square, m, _views.size(), false)
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var wood := ShaderMaterial.new()
	wood.shader = load("res://shaders/bits.gdshader")
	_add(_bars, box, wood, _bar_at.size(), true)
	for i in _views.size():
		var p := _views[i].pane
		_glass.set_instance_transform(i, Transform3D(Basis(Vector3.UP, p.yaw) * Basis.from_scale(Vector3(p.width, p.height, 1.0)), p.pos))
	for i in _bar_at.size():
		_bars.set_instance_color(i, colors[i])
	for v in _views:
		_show(v)


func _add(mm: MultiMesh, mesh: Mesh, mat: Material, count: int, colors: bool) -> void:
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.use_custom_data = not colors
	mm.mesh = mesh
	mm.instance_count = count
	mm.custom_aabb = Effects.EVERYWHERE
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Makes a window look the way it is now.
func _show(v: View) -> void:
	var p := v.pane
	if _look != null and v.counted != v.broken:
		v.counted = v.broken
		_look.window_broke(v.rooms, 1 if v.broken else -1)
	var state := 2.0 if v.broken else v.damage * 0.98
	_glass.set_instance_custom_data(p.id - 1, Color(p.spot.x * 0.5 + 0.5, p.spot.y * 0.5 + 0.5, state, fposmod(p.id * 0.37, 1.0)))
	for k in v.bars.y:
		var i := v.bars.x + k
		_bars.set_instance_transform(i, _bar_at[i] if not v.broken else Transform3D(Basis.from_scale(Vector3.ZERO), p.pos))


func _read(b: StreamPeerBuffer) -> Array:
	return [b.get_u16(), b.get_u8(), Vector2(b.get_8(), b.get_8()) / 127.0]


## Somebody hit a window. What we did ourselves doesn't wait for the match clock.
func on_hit(b: StreamPeerBuffer) -> void:
	var tick := b.get_u32()
	var side := -1.0 if b.get_u8() == 1 else 1.0
	var by := b.get_u8()
	var what := _read(b)
	if what[0] < 1 or what[0] > _views.size():
		return
	var v := _views[what[0] - 1]
	v.waiting.append([0 if by == 1 else tick, what[1], what[2], side])
	if what[1] == BROKEN:
		# People can go through right away, even if the pieces are still to fly.
		_world.set_pane(v.pane, true)


## The state of all windows at once.
func on_all(b: StreamPeerBuffer) -> void:
	for v in _views:
		v.waiting.clear()
		if v.pane.damage > 0.0 or v.damage > 0.0:
			_world.set_pane(v.pane, false)
			_effects.clear_marks(v.pane.id)
			v.damage = 0.0
			v.broken = false
			_show(v)
	for i in b.get_u16():
		var what := _read(b)
		if what[0] >= 1 and what[0] <= _views.size():
			var v := _views[what[0] - 1]
			v.pane.spot = what[2]
			v.broken = what[1] == BROKEN
			v.damage = 1.0 if v.broken else what[1] / 254.0
			_world.set_pane(v.pane, v.broken)
			v.pane.damage = v.damage
			_show(v)


func update(view_tick: float) -> void:
	for v in _views:
		while not v.waiting.is_empty() and view_tick >= int(v.waiting[0][0]):
			var change: Array = v.waiting.pop_front()
			v.pane.spot = change[2]
			if v.broken:
				continue
			v.broken = change[1] == BROKEN
			v.damage = 1.0 if v.broken else change[1] / 254.0
			if v.broken:
				_smash(v, change[3])
			_show(v)


func _smash(v: View, side: float) -> void:
	var p := v.pane
	_effects.clear_marks(p.id)
	_effects.glass_burst(p.pos, p.yaw, p.width, p.height, p.to_local.basis.inverse() * Vector3(0, 0, -side), v.color if v.bars.y > 0 else Color.TRANSPARENT)
	var small := p.width * p.height < 0.9
	Sfx.play_at("glass_break%d" % randi_range(1, 2), p.pos, 0.0 if small else 3.0, 1.15 if small else 1.0, 0.07)
