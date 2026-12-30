class_name MapCard
extends Button
## A map to click on: its picture, its name, and a line below. For picking maps and for the vote after a match.

var map: MapList.Entry

var _picture := TextureRect.new()
var _tick: Control
var _name: Label
var _note: Label
var _mark: Label
var _on := false


## "ticks": it can be switched on and off, and shows a small tick for that.
static func create(p_map: MapList.Entry, width: float, ticks: bool, small := false) -> MapCard:
	var c := MapCard.new()
	c.map = p_map
	var high := roundf(width * 9.0 / 16.0)
	var pad := 6.0
	c.custom_minimum_size = Vector2(width + pad * 2.0, high + pad * 2.0 + (44.0 if small else 52.0))
	c._picture.texture = p_map.picture()
	c._picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	c._picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	c._picture.position = Vector2(pad, pad)
	c._picture.size = Vector2(width, high)
	c.add_child(c._picture)
	c._name = Kit.label(p_map.title, 21 if small else 23, Kit.TEXT, Kit.semi)
	c._name.position = Vector2(pad + 4, high + pad + 2)
	c.add_child(c._name)
	c._note = Kit.label("", 17, Kit.DIM)
	c._note.position = Vector2(pad + 4, high + pad + (24 if small else 28))
	c.add_child(c._note)
	c._mark = Kit.label("", 22, Kit.ACCENT, Kit.bold)
	c._mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	c._mark.position = Vector2(pad, high + pad + 2)
	c._mark.size.x = width - 4
	c.add_child(c._mark)
	if ticks:
		c._tick = Control.new()
		c._tick.custom_minimum_size = Vector2(28, 28)
		c._tick.size = Vector2(28, 28)
		c._tick.position = Vector2(pad + width - 34, pad + 6)
		c._tick.draw.connect(c._draw_tick)
		c.add_child(c._tick)
	for n in c.get_children():
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.tooltip_text = p_map.about
	c.set_on(false)
	return c


func set_on(on: bool) -> void:
	_on = on
	var normal := Kit.box(Kit.FIELD_HOVER if on else Kit.FIELD, 8, 0, 0, Kit.ACCENT if on else Color(Kit.LINE, 0.9))
	normal.set_border_width_all(3 if on else 1)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Kit.LINE
	if not on:
		hover.border_color = Color(Kit.TEXT, 0.6)
	add_theme_stylebox_override("normal", normal)
	add_theme_stylebox_override("disabled", normal)
	for state: String in ["hover", "pressed", "hover_pressed"]:
		add_theme_stylebox_override(state, hover)
	_paint()
	if _tick != null:
		_tick.queue_redraw()


func is_on() -> bool:
	return _on


func set_note(text: String) -> void:
	_note.text = text


## Something short at the right of the name, like a number of votes.
func set_mark(text: String) -> void:
	_mark.text = text


## It can't be picked right now, and the line below says why.
func shut(why: String) -> void:
	disabled = why != ""
	if why != "":
		_note.text = why
	_paint()


func _paint() -> void:
	_picture.modulate = Color(0.30, 0.32, 0.36) if disabled else (Color.WHITE if _on or _tick == null else Color(0.42, 0.44, 0.48))
	_name.modulate.a = 0.5 if disabled else 1.0


func _draw_tick() -> void:
	var r := Rect2(Vector2(2, 2), Vector2(24, 24))
	_tick.draw_style_box(Kit.box(Kit.ACCENT if _on else Color(Kit.INK, 0.72), 6, 0, 0, Kit.INK if _on else Color(Kit.TEXT, 0.75)), r)
	if _on:
		_tick.draw_polyline(PackedVector2Array([Vector2(8, 14.5), Vector2(12.2, 18.6), Vector2(20.2, 9.6)]), Kit.INK, 3.2, true)
