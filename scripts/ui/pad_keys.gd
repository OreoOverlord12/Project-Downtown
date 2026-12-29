class_name PadKeys
extends Node
## A keyboard on the screen, for typing with a controller. Opens when A is pressed on a text field, see
## PadNav. X deletes, Y is the space bar, LB changes between small and big letters, Start is "Done" and B
## leaves everything as it was. A real keyboard, or the one Steam brings, types in it too.

const LETTERS: Array[String] = ["1234567890", "QWERTYUIOP", "ASDFGHJKL-", "ZXCVBNM._'"]
const CODE: Array[String] = ["1234567890", "QWERTYUIOP", "ASDFGHJKL-", "ZXCVBNM.:["] ## for game codes and addresses
const DIGITS: Array[String] = ["1234567890"]

var _field: LineEdit
var _window: Dialog
var _kind := "name"
var _text := ""
var _most := 0
var _big := true
var _shown: Label
var _keys: Array[Button] = []
var _deleting := 0.0
var _time := 0.0


static func open(page: Control, field: LineEdit) -> void:
	var k := PadKeys.new()
	k._field = field
	k._kind = str(field.get_meta("keys", "name"))
	k._text = field.text
	k._most = field.max_length if field.max_length > 0 else 60
	k._big = k._kind != "name" or field.text == ""
	k._window = Dialog.open(page, "", 640)
	k._window.box.add_child(k)
	k._build(PadNav._title_of(field) if not field.has_meta("title") else str(field.get_meta("title")))


func _build(title: String) -> void:
	var box := _window.box
	if title != "":
		box.add_child(Kit.label(title, 26, Kit.TEXT, Kit.bold))
	var room := PanelContainer.new()
	room.add_theme_stylebox_override("panel", Kit.box(Kit.INK, 6, 16, 8, Kit.LINE))
	_shown = Kit.label("", 30, Kit.TEXT, Kit.semi)
	_shown.clip_text = true
	_shown.custom_minimum_size.y = 40
	room.add_child(_shown)
	box.add_child(room)
	box.add_child(Kit.spacer(2))
	var grid := GridContainer.new()
	grid.columns = 10
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for row in {"digits": DIGITS, "code": CODE}.get(_kind, LETTERS) as Array[String]:
		for c in row:
			var b := Kit.button(c, func() -> void: pass)
			b.pressed.connect(func() -> void: _type(b.text))
			b.custom_minimum_size = Vector2(56, 46)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size", 25)
			grid.add_child(b)
			_keys.append(b)
	box.add_child(grid)
	var line: Array = []
	if _kind == "name":
		line.append(Kit.button("LB  Shift", _shift))
		line.append(Kit.button("Y  Space", _type.bind(" ")))
	line.append(Kit.button("X  Delete", _delete))
	var done := Kit.button("Start  Done", _done, true)
	line.append(done)
	for b: Button in line:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(Kit.line_of(line, 6))
	_paint()
	_keys[mini(24, _keys.size() - 1) if _kind != "digits" else 0].grab_focus.call_deferred(not InputSetup.using_pad)


func _paint() -> void:
	if _kind == "name":
		for b in _keys:
			b.text = b.text.to_upper() if _big else b.text.to_lower()
	_shown.text = _text + ("|" if fmod(_time, 1.0) < 0.55 else " ")


func _type(what: String) -> void:
	if _text.length() + what.length() > _most:
		Sfx.play("denied", -10.0)
		return
	_text += what
	_time = 0.0
	if _big and _kind == "name" and what != " ": # like on a phone: only the first letter is a big one
		_big = false
	_paint()


func _shift() -> void:
	_big = not _big
	_paint()


func _delete() -> void:
	_text = _text.left(-1)
	_time = 0.0
	if _text == "" and _kind == "name":
		_big = true
	_paint()


func _done() -> void:
	_window.close()
	if is_instance_valid(_field) and _field.is_inside_tree():
		_field.text = _text
		_field.text_changed.emit(_text)


func _process(dt: float) -> void:
	_time += dt
	_paint()
	if _deleting > 0.0:
		if not Input.is_joy_button_pressed(PadNav.live._pad if PadNav.live != null else 0, JOY_BUTTON_X):
			_deleting = 0.0
			return
		_deleting -= dt
		if _deleting <= 0.0:
			_delete()
			_deleting = 0.07


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_X:
				_delete()
				_deleting = 0.42
			JOY_BUTTON_Y:
				if _kind == "name":
					_type(" ")
			JOY_BUTTON_LEFT_SHOULDER:
				if _kind == "name":
					_shift()
			JOY_BUTTON_START:
				Sfx.play("ui_click")
				_done()
			_:
				return
		InputSetup.notice_device(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed:
		var key := event as InputEventKey
		match key.keycode:
			KEY_BACKSPACE:
				_delete()
			KEY_ENTER, KEY_KP_ENTER:
				_done()
			_:
				if key.unicode < 32 or key.ctrl_pressed or key.alt_pressed:
					return
				_type(String.chr(key.unicode))
		get_viewport().set_input_as_handled()
