class_name Kit
extends RefCounted
## The look of all menus, and small builders so every page is put together the same way.

const INK := Color(0.055, 0.070, 0.092)
const PANEL := Color(0.075, 0.093, 0.120, 0.95)
const LINE := Color(0.20, 0.24, 0.30)
const FIELD := Color(0.115, 0.140, 0.178)
const FIELD_HOVER := Color(0.155, 0.188, 0.235)
const TEXT := Color(0.92, 0.94, 0.96)
const DIM := Color(0.62, 0.68, 0.75)
const ACCENT := Color(0.96, 0.69, 0.25)
const GOOD := Color(0.42, 0.86, 0.52)
const BAD := Color(0.97, 0.42, 0.34)

static var _theme: Theme
static var medium: Font
static var semi: Font
static var bold: Font


static func theme() -> Theme:
	if _theme != null:
		return _theme
	medium = load("res://fonts/BarlowCondensed-Medium.ttf")
	semi = load("res://fonts/BarlowCondensed-SemiBold.ttf")
	bold = load("res://fonts/BarlowCondensed-Bold.ttf")
	var t := Theme.new()
	t.default_font = medium
	t.default_font_size = 21
	t.set_color("font_color", "Label", TEXT)

	for kind: String in ["Button", "OptionButton"]:
		t.set_stylebox("normal", kind, box(FIELD, 6, 14, 8))
		t.set_stylebox("hover", kind, box(FIELD_HOVER, 6, 14, 8))
		t.set_stylebox("pressed", kind, box(FIELD_HOVER.lightened(0.08), 6, 14, 8))
		t.set_stylebox("disabled", kind, box(Color(FIELD, 0.45), 6, 14, 8))
		t.set_stylebox("focus", kind, StyleBoxEmpty.new()) # PadNav draws the frame around what is selected
		t.set_color("font_color", kind, TEXT)
		t.set_color("font_hover_color", kind, Color.WHITE)
		t.set_color("font_focus_color", kind, Color.WHITE)
		t.set_color("font_pressed_color", kind, Color.WHITE)
		t.set_color("font_disabled_color", kind, Color(DIM, 0.55))
		t.set_font("font", kind, semi)
		t.set_font_size("font_size", kind, 22)

	t.set_stylebox("normal", "LineEdit", box(FIELD, 6, 12, 8))
	t.set_stylebox("focus", "LineEdit", outline(ACCENT, 6))
	t.set_stylebox("read_only", "LineEdit", box(Color(FIELD, 0.6), 6, 12, 8))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_uneditable_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(DIM, 0.65))
	t.set_color("caret_color", "LineEdit", ACCENT)
	t.set_color("selection_color", "LineEdit", Color(ACCENT, 0.35))
	t.set_font_size("font_size", "LineEdit", 22)

	t.set_stylebox("panel", "PopupMenu", box(Color(FIELD, 1.0), 6, 8, 8, LINE))
	t.set_stylebox("hover", "PopupMenu", box(Color(0.90, 0.93, 0.96), 4, 6, 4))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", INK)
	t.set_font_size("font_size", "PopupMenu", 21)
	t.set_constant("v_separation", "PopupMenu", 8)

	t.set_stylebox("panel", "TooltipPanel", box(Color(FIELD, 1.0), 5, 10, 6, LINE))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", 19)

	var groove := box(Color(0.20, 0.24, 0.30), 4, 0, 4)
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", box(Color(ACCENT, 0.85), 4, 0, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(ACCENT, 4, 0, 4))
	t.set_icon("grabber", "HSlider", _knob(Color(0.93, 0.95, 0.97)))
	t.set_icon("grabber_highlight", "HSlider", _knob(Color.WHITE))
	t.set_stylebox("focus", "HSlider", StyleBoxEmpty.new())

	t.set_stylebox("panel", "PanelContainer", box(PANEL, 10, 22, 20, Color(LINE, 0.7)))
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 12)
	var bar := box(Color(0, 0, 0, 0), 4, 3, 3)
	t.set_stylebox("scroll", "VScrollBar", bar)
	t.set_stylebox("grabber", "VScrollBar", box(Color(0.30, 0.35, 0.42), 4, 4, 4))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(Color(0.42, 0.48, 0.56), 4, 4, 4))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(ACCENT, 4, 4, 4))
	_theme = t
	return t


static func box(color: Color, radius := 6, pad_x := 12, pad_y := 8, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(1)
	return s


static func outline(color: Color, radius := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = color
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.set_expand_margin_all(2)
	return s


static func _knob(color: Color) -> Texture2D:
	var img := Image.create(22, 22, false, Image.FORMAT_RGBA8)
	for y in 22:
		for x in 22:
			var d := Vector2(x - 10.5, y - 10.5).length()
			img.set_pixel(x, y, Color(color, clampf(9.5 - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


static func label(text: String, size := 21, color := TEXT, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font != null:
		l.add_theme_font_override("font", font)
	return l


## A paragraph that wraps inside its container.
static func note(text: String, color := DIM, size := 20) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 120
	return l


## Puts something on the clipboard, and says so.
static func copy_button(title: String, what: Callable, strong := false) -> Button:
	var b := button(title, func() -> void: DisplayServer.clipboard_set(what.call()), strong)
	b.pressed.connect(func() -> void: b.text = "Copied")
	return b


static func button(text: String, action: Callable, main := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 44
	if main:
		b.add_theme_stylebox_override("normal", box(ACCENT, 6, 18, 8))
		b.add_theme_stylebox_override("hover", box(ACCENT.lightened(0.18), 6, 18, 8))
		b.add_theme_stylebox_override("pressed", box(ACCENT.darkened(0.1), 6, 18, 8))
		for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(c, INK)
		b.add_theme_font_override("font", bold)
	b.pressed.connect(func() -> void:
		Sfx.play("ui_click")
		action.call())
	return b


## A small padlock, for things that aren't unlocked yet.
static func lock(size: float, color := DIM) -> Control:
	return _sign(size, func(c: Control) -> void:
		var k := size / 20.0
		c.draw_arc(Vector2(10.0, 8.2) * k, 4.3 * k, PI, TAU, 16, color, 2.3 * k, true)
		for x: float in [5.7, 14.3]:
			c.draw_line(Vector2(x, 8.0) * k, Vector2(x, 10.5) * k, color, 2.3 * k, true)
		var body := StyleBoxFlat.new()
		body.bg_color = color
		body.set_corner_radius_all(roundi(2.0 * k))
		c.draw_style_box(body, Rect2(Vector2(3.4, 9.4) * k, Vector2(13.2, 9.2) * k)))


## A tick, for what somebody has on.
static func tick(size: float, color := INK) -> Control:
	return _sign(size, func(c: Control) -> void:
		var k := size / 20.0
		c.draw_polyline(PackedVector2Array([Vector2(3.6, 10.8) * k, Vector2(8.2, 15.2) * k, Vector2(16.6, 5.2) * k]), color, 2.9 * k, true))


static func _sign(size: float, paint: Callable) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(size, size)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(paint.bind(c))
	return c


static func spacer(height := 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = height
	if height == 0.0:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Selects it at the end of this frame, unless the page is gone again by then.
static func focus_soon(c: Control, unmarked := false) -> void:
	_focus_now.call_deferred(c.get_instance_id(), unmarked)


static func _focus_now(id: int, unmarked: bool) -> void:
	var c := instance_from_id(id) as Control
	if c != null and c.is_inside_tree():
		c.grab_focus(unmarked)


## For lists that get built again when something in them is pressed: which button in there has the
## focus, and giving it to the same one in the new list. Without this a controller gets lost.
static func focus_place(c: Control) -> int:
	var who := c.get_viewport().gui_get_focus_owner() if c.is_inside_tree() else null
	return c.find_children("*", "Button", true, false).find(who) if who != null else -1


## If there are fewer buttons than before, the last one gets it.
static func focus_again(c: Control, place: int) -> void:
	var all := c.find_children("*", "Button", true, false)
	if place >= 0 and not all.is_empty():
		(all[mini(place, all.size() - 1)] as Button).grab_focus(not InputSetup.using_pad)


## Takes everything out of a container.
static func empty(c: Node) -> void:
	for n in c.get_children():
		c.remove_child(n)
		n.queue_free()


static func column(gap := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	return v


static func line_of(items: Array, gap := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	for i: Control in items:
		h.add_child(i)
	return h


## A page that scrolls. The wheel always scrolls the page, whatever is under the mouse.
static func scroller(content: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Room for the bar even when there is none: in a tiny window the text would keep jumping between two widths.
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.follow_focus = true
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_right", 16)
	m.add_theme_constant_override("margin_left", 4)
	m.add_theme_constant_override("margin_top", 4)
	m.add_theme_constant_override("margin_bottom", 8)
	m.add_child(content)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(m)
	return s


## For something that covers the whole screen: if large menu text makes "content" bigger than the
## window, everything in it shrinks until it fits.
static func keep_inside(whole: Control, content: Control) -> void:
	var fit := func() -> void:
		if not is_instance_valid(content) or not content.is_inside_tree():
			return
		var room := whole.get_viewport_rect().size
		var need := content.get_combined_minimum_size() + Vector2(16, 10)
		var k := minf(1.0, minf(room.x / need.x, room.y / need.y))
		whole.set_anchors_preset(Control.PRESET_TOP_LEFT)
		whole.position = Vector2.ZERO
		whole.scale = Vector2(k, k)
		whole.size = room / k
	var window := whole.get_viewport()
	window.size_changed.connect(fit)
	whole.tree_exiting.connect(func() -> void: window.size_changed.disconnect(fit), CONNECT_ONE_SHOT)
	content.minimum_size_changed.connect(fit)
	fit.call_deferred()


# --- Settings controls. None of them react to the mouse wheel. ------------------------------------

static func setting_row(title: String, control: Control, hint := "") -> Control:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 46
	var left := column(0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_child(label(title, 21))
	if hint != "":
		left.add_child(note(hint, DIM, 17))
	row.add_child(left)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)
	return row


static func slider(value: float, low: float, high: float, step: float, shown: Callable, changed: Callable) -> Control:
	var h := HBoxContainer.new()
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.value = value
	s.scrollable = false
	s.custom_minimum_size = Vector2(230, 30)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := label(shown.call(value), 21, TEXT, semi)
	l.custom_minimum_size.x = 74
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(v: float) -> void:
		l.text = shown.call(v)
		changed.call(v))
	h.add_child(s)
	h.add_child(l)
	return h


static func toggle(value: bool, changed: Callable) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.button_pressed = value
	b.custom_minimum_size = Vector2(86, 40)
	var paint := func(on: bool) -> void:
		b.text = "On" if on else "Off"
		var c := Color(ACCENT, 0.9) if on else FIELD
		for state: String in ["normal", "pressed", "hover", "hover_pressed"]:
			b.add_theme_stylebox_override(state, box(c.lightened(0.1) if state.begins_with("hover") else c, 6, 12, 6))
		for state: String in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(state, INK if on else TEXT)
	paint.call(value)
	b.toggled.connect(func(on: bool) -> void:
		paint.call(on)
		Sfx.play("ui_click")
		changed.call(on))
	return b


## A small square to tick.
static func check(text: String, value: bool, changed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_pressed = value
	b.custom_minimum_size.y = 40
	b.add_theme_constant_override("h_separation", 9)
	for state: String in ["normal", "pressed", "hover", "hover_pressed"]:
		b.add_theme_stylebox_override(state, box(Color(1, 1, 1, 0.06) if state.begins_with("hover") else Color.TRANSPARENT, 6, 8, 6))
	b.icon = _tick_box(value)
	b.toggled.connect(func(on: bool) -> void:
		b.icon = _tick_box(on)
		Sfx.play("ui_click")
		changed.call(on))
	return b


static func _tick_box(on: bool) -> Texture2D:
	var size := 24
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var p := Vector2(x + 0.5, y + 0.5)
			# A rounded square: filled when ticked, an outline when not.
			var q := (p - Vector2(12, 12)).abs() - Vector2(6.5, 6.5)
			var edge := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - 3.5
			var inside := clampf(0.5 - edge, 0.0, 1.0)
			var c := Color(DIM, inside * clampf(edge + 2.5, 0.0, 1.0))
			if on:
				c = Color(ACCENT, inside)
				var mark := minf(_to_line(p, Vector2(7.0, 12.5), Vector2(10.6, 16.0)), _to_line(p, Vector2(10.6, 16.0), Vector2(17.2, 8.4)))
				c = c.lerp(Color(INK, 1.0), clampf(2.1 - mark, 0.0, 1.0) * inside)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func _to_line(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


## Pick one of a few options with the buttons side by side.
static func choice(options: Array, current: int, changed: Callable) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var buttons: Array[Button] = []
	var paint := func(chosen: int) -> void:
		for i in buttons.size():
			var on := i == chosen
			var c := Color(ACCENT, 0.9) if on else FIELD
			for state: String in ["normal", "pressed", "hover"]:
				buttons[i].add_theme_stylebox_override(state, box(c.lightened(0.1) if state == "hover" else c, 6, 13, 6))
			for state: String in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color"]:
				buttons[i].add_theme_color_override(state, INK if on else TEXT)
	for i in options.size():
		var b := Button.new()
		b.text = str(options[i])
		b.custom_minimum_size = Vector2(44, 40)
		b.pressed.connect(func() -> void:
			paint.call(i)
			Sfx.play("ui_click")
			changed.call(i))
		buttons.append(b)
		h.add_child(b)
	paint.call(current)
	return h


static func text_field(value: String, hint: String, changed: Callable, width := 260.0) -> LineEdit:
	var e := LineEdit.new()
	e.text = value
	e.placeholder_text = hint
	e.custom_minimum_size = Vector2(width, 44)
	e.select_all_on_focus = true
	e.text_changed.connect(func(s: String) -> void: changed.call(s))
	return e


## Gives the controller or keyboard something to start from.
static func focus_first(root: Node) -> void:
	if root is Button and (root as Button).is_visible_in_tree() and not (root as Button).disabled:
		(root as Button).grab_focus(true)
		return
	for n in root.find_children("*", "Button", true, false):
		var b := n as Button
		if b.is_visible_in_tree() and not b.disabled and b.focus_mode != Control.FOCUS_NONE:
			b.grab_focus(true)
			return
