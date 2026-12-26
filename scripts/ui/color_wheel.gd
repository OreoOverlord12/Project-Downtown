class_name ColorWheel
extends Control
## Pick any color: which one around the wheel, and how strong from the middle outwards. With the
## mouse, or with a controller: A to start, stick or arrows to move, A again when done.

signal changed(color: Color)

const LOOK := "
shader_type canvas_item;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float h = atan(p.y, p.x) / TAU;
	vec3 c = clamp(abs(fract(vec3(h) + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	float edge = fwidth(r);
	COLOR = vec4(mix(vec3(1.0), c, clamp(r / 0.96, 0.0, 1.0)), 1.0 - smoothstep(0.96 - edge, 0.96 + edge, r));
}"

var color := Color.RED
var _picking := false
var _wheel := ColorRect.new()
var _over := Control.new()


static func create(start: Color, side: float) -> ColorWheel:
	var w := ColorWheel.new()
	w.color = start
	w.custom_minimum_size = Vector2(side, side)
	return w


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = ""
	var m := ShaderMaterial.new()
	var s := Shader.new()
	s.code = LOOK
	m.shader = s
	_wheel.material = m
	for c: Control in [_wheel, _over]:
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	_over.draw.connect(_draw_over)
	focus_entered.connect(_over.queue_redraw)
	focus_exited.connect(func() -> void:
		_picking = false
		_over.queue_redraw())


func _draw_over() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	if has_focus() and InputSetup.using_pad:
		_over.draw_arc(c, r + 1.0, 0.0, TAU, 64, Kit.ACCENT if _picking else Color(Kit.TEXT, 0.8), 3.0, true)
	var at := c + Vector2.from_angle(color.h * TAU) * color.s * r * 0.96
	_over.draw_circle(at, 9.0, Color(0, 0, 0, 0.7), true, -1.0, true)
	_over.draw_circle(at, 7.5, Color.WHITE, true, -1.0, true)
	_over.draw_circle(at, 5.5, color, true, -1.0, true)


func _put(h: float, s: float) -> void:
	color = Color.from_hsv(fposmod(h, 1.0), clampf(s, 0.0, 1.0), 1.0)
	_over.queue_redraw()
	changed.emit(color)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_picking = event.pressed
		if _picking:
			_follow((event as InputEventMouseButton).position)
		accept_event()
	elif event is InputEventMouseMotion and _picking and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		_follow((event as InputEventMouseMotion).position)
		accept_event()
	elif event.is_action_pressed("ui_accept"):
		_picking = not _picking
		_over.queue_redraw()
		accept_event()
	elif _picking and event.is_action_pressed("ui_cancel"):
		_picking = false
		_over.queue_redraw()
		accept_event()
	elif _picking and not event is InputEventMouse:
		for way: Array in [["ui_left", -0.02, 0.0], ["ui_right", 0.02, 0.0], ["ui_up", 0.0, 0.06], ["ui_down", 0.0, -0.06]]:
			if event.is_action_pressed(way[0], true):
				_put(color.h + float(way[1]), color.s + float(way[2]))
				accept_event()


func _follow(at: Vector2) -> void:
	var p := (at - size * 0.5) / (minf(size.x, size.y) * 0.5 * 0.96)
	_put(p.angle() / TAU, p.length())
