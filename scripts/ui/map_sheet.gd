class_name MapSheet
extends MapView
## The whole map, north up. On the spawn screen it also has the own team's spawns, to be clicked.

signal spawn_clicked(which: int)
signal spot_clicked(at: Vector3)

const SPAWN_SIZE := 19.0

var with_spawns := false
var picked := 0 ## the spawn that is lit up: 0 is none, the game picks
var _over := 0 ## the one below the mouse
var _box := Rect2() ## where the picture is in here


func _ready() -> void:
	super()
	_big = 1.35
	clip_contents = true
	mouse_exited.connect(func() -> void: _over = 0)


func _process(_dt: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _fit() -> void:
	var a := _plan.area.size
	var k := minf(size.x / a.x, size.y / a.y)
	_box = Rect2((size - a * k) * 0.5, a * k)


func _to_view(at: Vector3) -> Vector2:
	return _box.position + (Vector2(at.x, at.z) - _plan.area.position) / _plan.area.size * _box.size


func _to_map(p: Vector2) -> Vector3:
	var at := _plan.area.position + (p - _box.position) / _box.size * _plan.area.size
	return Vector3(at.x, 0.0, at.y)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.055, 0.075, 0.96))
	if client == null or _pictures.is_empty():
		return
	_fit()
	draw_texture_rect(_pictures[0] if with_spawns else _floor_picture(), _box, false, Color(BRIGHT, BRIGHT, BRIGHT))
	if with_spawns:
		_draw_sides()
	_draw_people()
	if client.alive:
		_arrow(_to_view(client.state.pos), -client.yaw, 9.5, Color.WHITE)
	if with_spawns:
		_draw_spawns()


## Red where the enemies start, blue where we do.
func _draw_sides() -> void:
	var ours := _side_of(client.my_team())
	for red in 2:
		var left := (ours < _plan.area.get_center().x) != (red == 1)
		var color := Color(0.85, 0.2, 0.18) if red == 1 else Color(0.2, 0.5, 0.95)
		var wide := _box.size.x * 0.15
		var x0 := _box.position.x if left else _box.end.x
		var x1 := x0 + (wide if left else -wide)
		draw_polygon([Vector2(x0, _box.position.y), Vector2(x1, _box.position.y), Vector2(x1, _box.end.y), Vector2(x0, _box.end.y)], [Color(color, 0.32), Color(color, 0.0), Color(color, 0.0), Color(color, 0.32)])
		if red == 1:
			draw_string_outline(Kit.semi, Vector2(_box.position.x + 10.0 if left else _box.end.x - 130.0, _box.position.y + 24.0), "Enemy side", HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT, 120, 19, 5, Color(0, 0, 0, 0.8))
			draw_string(Kit.semi, Vector2(_box.position.x + 10.0 if left else _box.end.x - 130.0, _box.position.y + 24.0), "Enemy side", HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT, 120, 19, Color(1.0, 0.62, 0.57))


func _side_of(team: int) -> float:
	var x := 0.0
	var homes := client.spawns_of(team)
	for h in homes:
		x += h.at.x / homes.size()
	return x


func _draw_spawns() -> void:
	for h in client.spawns_of(client.my_team()):
		var p := _to_view(h.at)
		var on := h.which == picked
		var r := SPAWN_SIZE * (1.25 if on else (1.12 if h.which == _over else 1.0))
		if on:
			draw_circle(p, r + 7.0, Color(Kit.ACCENT, 0.35), true, -1.0, true)
		draw_circle(p, r + 2.0, Color.WHITE if on or h.which == _over else Color(0.81, 0.89, 1.0), true, -1.0, true)
		draw_circle(p, r, Kit.ACCENT if on else Color(0.12, 0.43, 0.81), true, -1.0, true)
		var tall := 28 if on else 23
		draw_string(Kit.bold, p + Vector2(-20, tall * 0.35), h.letter, HORIZONTAL_ALIGNMENT_CENTER, 40, tall, Kit.INK if on else Color.WHITE)


func _spawn_at(p: Vector2) -> int:
	if with_spawns and client != null and not _pictures.is_empty():
		for h in client.spawns_of(client.my_team()):
			if _to_view(h.at).distance_to(p) < SPAWN_SIZE + 9.0:
				return h.which
	return 0


func _gui_input(event: InputEvent) -> void:
	if client == null or _pictures.is_empty():
		return
	if event is InputEventMouseMotion:
		_over = _spawn_at((event as InputEventMouseMotion).position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _over > 0 else Control.CURSOR_ARROW
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE]:
		return
	accept_event()
	var which := _spawn_at(click.position)
	if which > 0:
		spawn_clicked.emit(which)
	elif _box.has_point(click.position):
		spot_clicked.emit(_to_map(click.position))
