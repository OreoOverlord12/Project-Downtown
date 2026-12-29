class_name Dialog
extends Control
## A small window on top of a page: a question, or something to read. Nothing behind it reacts while it's
## open. Esc, or B on a controller, closes it.

signal closed

const GUARD := 350 ## milliseconds in which its buttons don't react yet, so a double click can't answer the question

var box := Kit.column(12)
var beside: Control ## opens to the right of this, instead of in the middle of the screen

var _page: Control
var _page_was := Control.FOCUS_BEHAVIOR_INHERITED
var _panel := PanelContainer.new()
var _focus: Control ## what had the focus before
var _ready_at := 0


## "page" is what it covers. It can sit in a container, that doesn't matter.
static func open(page: Control, title: String, width := 420.0, next_to: Control = null) -> Dialog:
	var d := Dialog.new()
	d.beside = next_to
	d._page = page
	d.box.custom_minimum_size.x = width
	if title != "":
		d.box.add_child(Kit.label(title, 30, Kit.TEXT, Kit.bold))
	page.add_child(d)
	return d


func _ready() -> void:
	top_level = true
	z_index = 20
	theme = Kit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED # the page behind it is off, but not this
	_focus = get_viewport().gui_get_focus_owner()
	_page_was = _page.focus_behavior_recursive # the page can be another window
	_page.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var shade := ColorRect.new()
	shade.color = Color(Kit.INK, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	if beside != null: # more like a menu: a click next to it closes it
		shade.color.a = 0.35
		shade.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed:
				close())
	_panel.add_theme_stylebox_override("panel", Kit.box(Color(Kit.PANEL, 1.0), 10, 26, 22, Color(Kit.ACCENT, 0.55)))
	_panel.add_child(box)
	if beside != null:
		add_child(_panel)
		_panel.resized.connect(_stand_beside)
		get_viewport().size_changed.connect(_stand_beside)
		_stand_beside.call_deferred()
	else:
		var center := CenterContainer.new()
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(center)
		center.add_child(_panel)
		Kit.keep_inside(center, _panel)
	guard()


## As high up as the button that opened it, as far as there's room.
func _stand_beside() -> void:
	if not is_instance_valid(beside) or not beside.is_inside_tree() or _panel.get_parent() != self:
		return
	var whole := get_viewport_rect().size
	var from := beside.get_global_rect()
	_panel.pivot_offset = Vector2.ZERO
	_panel.reset_size() # it only grows by itself
	_panel.scale = Vector2.ONE * minf(1.0, minf((whole.y - 16.0) / maxf(_panel.size.y, 1.0), (whole.x - 16.0) / maxf(_panel.size.x, 1.0)))
	var room := (whole - _panel.size * _panel.scale - Vector2(8, 8)).max(Vector2(8, 8))
	_panel.position = Vector2(clampf(from.end.x + 12.0, 8.0, room.x), clampf(from.position.y - 20.0, 8.0, room.y))


## From now on for a moment nothing in here can be pressed.
func guard() -> void:
	_ready_at = Time.get_ticks_msec() + GUARD


## A line with something on the left and a value on the right.
func fact(title: String, value: Control) -> void:
	box.add_child(Kit.line_of([Kit.label(title, 21, Kit.DIM), Kit.spacer(), value], 16))


## The buttons at the bottom, as [text, what it does, is it the main one]. The first one gets the focus.
func answers(list: Array) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	line.alignment = BoxContainer.ALIGNMENT_END
	for one: Array in list:
		var b := Kit.button(one[0], func() -> void:
			if Time.get_ticks_msec() >= _ready_at:
				(one[1] as Callable).call(), one[2])
		b.custom_minimum_size.x = 120
		line.add_child(b)
	box.add_child(Kit.spacer(4))
	box.add_child(line)
	(line.get_child(0) as Button).grab_focus.call_deferred(not InputSetup.using_pad)


## For Esc, or B on a controller, on a page with a Save button: nobody loses what they changed by accident.
static func ask_to_save(page: Control, save: Callable, leave: Callable) -> void:
	var d := Dialog.open(page, "Save the changes?", 420)
	d.answers([["Save", func() -> void:
		d.close()
		save.call(), true], ["Don't save", func() -> void:
		d.close()
		leave.call(), false]])


## Takes everything out, to show the next thing in the same window.
func clear(title: String) -> void:
	Kit.empty(box)
	box.add_child(Kit.label(title, 30, Kit.TEXT, Kit.bold))
	guard()


func close() -> void:
	if is_queued_for_deletion():
		return
	_page.focus_behavior_recursive = _page_was
	if is_instance_valid(_focus) and _focus.is_inside_tree():
		_focus.grab_focus(not InputSetup.using_pad)
	else:
		get_viewport().gui_release_focus() # whoever opened it may have a better idea
	queue_free()
	closed.emit()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		if Time.get_ticks_msec() >= _ready_at:
			close()
