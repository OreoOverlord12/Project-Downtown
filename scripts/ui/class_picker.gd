class_name ClassPicker
extends Control
## The "choose your class" screen. Works with the mouse, the number keys, or a controller.
## Picking a class only selects it; the Deploy button puts you in the match.
##
## Before the first finished match there's only Jim. The others are there to look at, see Progress.

signal deployed(index: int)
signal cancelled
signal look_changed ## or the guns, or what is on them

var _defs: Array[ClassDef]
var _team := 0
var _current := 0
var _look := 0 ## the player's own look, the same one the others see
var _first := false ## not in the match yet
var _deploy: Button
var _hint: Label
var _how := ""
var _for_pad := false ## whether that is about a controller
var _seconds := -1 ## until we could be back, while dead
var _number_field: LineEdit
var _models: Array[CharacterModel] = []
var _cards: Array[Button] = []
var _swatches: Array[Button] = []
var _gun_names: Array[Label] = []
var _gun_types: Array[Label] = []
var _views: Array[SubViewport] = []
var _pose := CharacterModel.Pose.new()
var _center := CenterContainer.new()
var _on_top: Control ## the weapons page or a class's numbers
var _locks: Dictionary[int, Control] = {} ## what covers the classes that aren't unlocked yet
var _locked_note: Control
var _double := -1 ## the card that is being double-clicked
var _pressed := -1 ## the card the controller pressed last, and when
var _pressed_at := 0


static func create(defs: Array[ClassDef], team: int, current: int, look: int, first := false) -> ClassPicker:
	var c := ClassPicker.new()
	c._first = first
	c._defs = defs
	c._team = team
	c._current = current
	c._look = look
	return c


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Kit.theme()
	var shade := ColorRect.new()
	shade.color = Color(Kit.INK, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := _center
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := Kit.column(14)
	center.add_child(col)
	var title := Kit.label("Choose your class", 38, Kit.TEXT, Kit.bold)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	for i in _defs.size():
		row.add_child(_card(i))
	if not _locks.is_empty():
		title.text = "Your first match"
		_locked_note = Kit.line_of([Kit.lock(22, Kit.ACCENT), Kit.label("Complete your first match to unlock all characters.", 23, Kit.ACCENT, Kit.semi)], 10)
		(_locked_note as HBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_child(_locked_note)
		col.move_child(_locked_note, 1)
		Progress.characters_unlocked.connect(_unlock_all.bind(title))
	col.add_child(_look_row())
	_deploy = Kit.button("Deploy", _go, true)
	_deploy.custom_minimum_size = Vector2(320, 62)
	_deploy.add_theme_font_size_override("font_size", 32)
	var weapons := Kit.button("Weapons", _open_weapons)
	weapons.custom_minimum_size = Vector2(150, 62)
	weapons.add_theme_font_size_override("font_size", 26)
	var balance := Kit.spacer(62) # keeps Deploy in the middle
	balance.size_flags_horizontal = Control.SIZE_FILL
	balance.custom_minimum_size.x = 150
	var line := Kit.line_of([balance, _deploy, weapons], 14)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(line)
	_hint = Kit.label("", 20, Kit.DIM)
	_explain()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_hint)
	Kit.keep_inside(center, col)
	_current = Progress.class_or_first(_defs, clampi(_current, 0, _cards.size() - 1))
	_select(_current)
	_cards[_current].grab_focus.call_deferred(not InputSetup.using_pad)


## The match that unlocks them can end while this is open.
func _unlock_all(title: Label) -> void:
	title.text = "Choose your class"
	_locked_note.visible = false
	for i in _locks:
		_locks[i].queue_free()
		_cards[i].get_child(0).modulate = Color.WHITE
	_locks.clear()


## Marks a class as the chosen one. Nothing happens in the match yet.
func _select(i: int) -> void:
	if _locks.has(i):
		Sfx.play("denied", -10.0)
		var blink := _locked_note.create_tween()
		blink.tween_property(_locked_note, "modulate", Color(1.6, 1.6, 1.6), 0.08)
		blink.tween_property(_locked_note, "modulate", Color.WHITE, 0.35)
		return
	_current = i
	for k in _cards.size():
		var here := k == i
		var normal := Kit.box(Kit.FIELD_HOVER if here else Kit.PANEL, 10, 0, 0, Kit.ACCENT if here else Color(Kit.LINE, 0.8))
		normal.set_border_width_all(3 if here else 1)
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = Kit.FIELD_HOVER
		hover.border_color = Kit.ACCENT if here else Color(Kit.TEXT, 0.6)
		_cards[k].add_theme_stylebox_override("normal", normal)
		for state: String in ["hover", "pressed"]:
			_cards[k].add_theme_stylebox_override(state, hover)
	_name_button()


func _name_button() -> void:
	_deploy.text = "Deploy as %s" % _defs[_current].display_name + ("  (%d)" % _seconds if _seconds > 0 else "")


## What the buttons do. Changes with what the player is using.
func _explain() -> void:
	_for_pad = InputSetup.using_pad
	_how = "Click: pick. Double-click or Enter: deploy." if not _for_pad else "A: pick, twice to deploy. X: deploy. Y: info."
	_how += " %s: switch class later." % InputSetup.hint("pick_class") if _first else " Changes at once in your base, otherwise on respawn."
	if _seconds < 0:
		_hint.text = _how


## While you're dead: counts down, but you only go back in when you press Deploy.
func show_waiting(dead: bool, seconds: float) -> void:
	var left := ceili(seconds) if dead else -1
	if left == _seconds:
		return
	_seconds = left
	_hint.text = "You respawn when you press Deploy." if dead else _how
	_name_button()


## Double-click a character, or press A on it twice, and you're in with it. It goes when the button
## comes up again, so the click doesn't turn into a shot.
func _quick_deploy(i: int) -> void:
	var now := Time.get_ticks_msec()
	var twice := _double == i
	if InputSetup.using_pad:
		twice = _pressed == i and now - _pressed_at < 500
		_pressed = i
		_pressed_at = now
	_double = -1
	if twice and not _locks.has(i):
		_pressed = -1
		_go()


func _go() -> void:
	deployed.emit(_current)


func _card(i: int) -> Control:
	var d := _defs[i]
	var b := Button.new()
	b.custom_minimum_size = Vector2(234, 420)
	b.pressed.connect(func() -> void:
		if not _locks.has(i):
			Sfx.play("ui_click")
		_select(i)
		_quick_deploy(i))
	b.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
			_double = i if click.double_click else -1)
	b.mouse_entered.connect(func() -> void: Sfx.play("ui_hover"))
	_cards.append(b)

	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 14)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(m)
	var v := Kit.column(5)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)

	var head := Kit.line_of([Kit.label(d.display_name, 32, Kit.TEXT, Kit.bold), Kit.spacer(), Kit.label(str(i + 1), 24, Kit.DIM, Kit.semi)])
	v.add_child(head)
	v.add_child(_portrait(i, d))
	v.add_child(_meter("Health", d.health / 220.0, str(d.health)))
	v.add_child(_meter("Speed", (d.sprint_speed - 4.4) / 5.1, "%.1f" % d.sprint_speed))
	v.add_child(Kit.spacer(2))
	var gun := Kit.label("", 20, Color(Kit.TEXT, 0.85), Kit.semi)
	_gun_names.append(gun)
	var kind := Kit.label("", 17, Kit.DIM)
	_gun_types.append(kind)
	v.add_child(Kit.line_of([gun, kind], 8))
	_name_gun(i)
	var info := Kit.button("Info", func() -> void: _open_info(i))
	info.custom_minimum_size = Vector2(62, 28)
	info.add_theme_font_size_override("font_size", 18)
	for state: String in ["normal", "hover", "pressed"]:
		info.add_theme_stylebox_override(state, Kit.box(Kit.FIELD_HOVER if state == "normal" else Kit.LINE, 14, 12, 1, Color(Kit.DIM, 0.6)))
	v.add_child(Kit.line_of([Kit.label(d.ability_name, 20, Kit.TEXT, Kit.semi), Kit.spacer(), info]))
	var n := Kit.note(d.ability_text, Kit.DIM, 18)
	n.size_flags_vertical = Control.SIZE_EXPAND_FILL
	n.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	v.add_child(n)
	for c in v.find_children("*", "Control", true, false):
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.mouse_filter = Control.MOUSE_FILTER_STOP
	if not Progress.has_character(d):
		m.modulate = Color(0.62, 0.66, 0.74, 0.42)
		info.modulate.a = 2.0 # still there to be read
		_locks[i] = _cover()
		b.add_child(_locks[i])
	return b


func _name_gun(i: int) -> void:
	var g := MyGear.outfit(_defs, i).primary
	_gun_names[i].text = g.display_name
	_gun_types[i].text = g.type_name


## Lies over a class that isn't unlocked yet.
func _cover() -> Control:
	var sign := Kit.column(4)
	sign.alignment = BoxContainer.ALIGNMENT_CENTER
	var lock := Kit.lock(58, Kit.TEXT)
	lock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sign.add_child(lock)
	var word := Kit.label("Locked", 22, Kit.TEXT, Kit.semi)
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign.add_child(word)
	sign.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sign.offset_top = 58
	sign.offset_bottom = -190
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return sign


# --- Pages on top of this one ------------------------------------------------------------------

func _open_info(i: int) -> void:
	if _on_top != null:
		return
	var page := ClassInfo.create(_defs[i])
	page.closed.connect(_close_top)
	_put_on_top(page)


func _open_weapons() -> void:
	if _on_top != null:
		return
	var back := ColorRect.new()
	back.color = Kit.INK
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var room := MarginContainer.new()
	room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		room.add_theme_constant_override("margin_" + side, 28)
	back.add_child(room)
	var page := WeaponsPage.create(_defs, _team, _current)
	page.saved.connect(func() -> void:
		for i in _defs.size():
			_name_gun(i)
		_set_look(_look))
	page.finished.connect(_close_top)
	room.add_child(page)
	_put_on_top(back)


## Nothing behind it can get the focus while it's open.
func _put_on_top(page: Control) -> void:
	_on_top = page
	add_child(page)
	_center.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED


func _close_top() -> void:
	if _on_top != null:
		_center.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
		var back: Control = _cards[_current] if _on_top is ClassInfo else _deploy
		_on_top.queue_free()
		_on_top = null
		back.grab_focus(not InputSetup.using_pad)


## Younger or older, the skin color and the number on the shirt. The same for every class.
func _look_row() -> Control:
	var six := CharacterModel.SKINS.size()
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 10)
	line.add_child(Kit.choice(["Younger", "Older"], 1 if CharacterModel.is_older(_look) else 0, func(i: int) -> void: _set_look(_look % six + i * six)))
	line.add_child(Kit.spacer(6))
	for i in six:
		var b := Button.new()
		b.custom_minimum_size = Vector2(40, 40)
		b.tooltip_text = "Skin color %d" % (i + 1)
		b.pressed.connect(func() -> void:
			Sfx.play("ui_click")
			_set_look(i + (six if CharacterModel.is_older(_look) else 0)))
		_swatches.append(b)
		line.add_child(b)
	_paint_swatches()
	line.add_child(Kit.spacer(6))
	_number_field = Kit.text_field(str(int(Settings.num("number"))), "0-99", _typed_number, 62)
	_number_field.max_length = 2
	_number_field.set_meta("keys", "digits")
	_number_field.set_meta("title", "Shirt number")
	_number_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_number_field.text_submitted.connect(func(_t: String) -> void: _number_field.release_focus())
	# Left empty? Then it stays the number you had.
	_number_field.focus_exited.connect(func() -> void:
		if _number_field.text == "":
			_number_field.text = str(GameClient.wanted_number()))
	line.add_child(Kit.label("Shirt number", 19, Kit.TEXT))
	line.add_child(_number_field)
	return line


func _typed_number(text: String) -> void:
	var digits := ""
	for c in text:
		if c >= "0" and c <= "9":
			digits += c
	if digits != text:
		var at := _number_field.caret_column
		_number_field.text = digits
		_number_field.caret_column = maxi(at - 1, 0)
	if digits != "":
		Settings.put("number", int(digits))
		_set_look(_look)


func _paint_swatches() -> void:
	for i in _swatches.size():
		var here := i == _look % _swatches.size()
		for state: String in ["normal", "hover", "pressed"]:
			var box := Kit.box(CharacterModel.SKINS[i], 20, 0, 0, Kit.ACCENT if here else (Kit.TEXT if state == "hover" else Color(Kit.LINE, 0.8)))
			box.set_border_width_all(4 if here else 2)
			_swatches[i].add_theme_stylebox_override(state, box)


func _set_look(look: int) -> void:
	_look = look
	Settings.put("look", look)
	_paint_swatches()
	for i in _models.size():
		var old := _models[i]
		var m := CharacterModel.create(i, MyGear.outfit(_defs, i), _team, _look, GameClient.wanted_number(), MySights.all(), MyCosmetics.all())
		old.get_parent().add_child(m)
		m.rotation = old.rotation
		old.queue_free()
		_models[i] = m
	look_changed.emit()


func _meter(title: String, amount: float, value: String) -> Control:
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.value = clampf(amount, 0.04, 1.0)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 8)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", Kit.box(Color(0.20, 0.24, 0.30), 4, 0, 0))
	bar.add_theme_stylebox_override("fill", Kit.box(Kit.TEXT, 4, 0, 0))
	var a := Kit.label(title, 18, Kit.DIM)
	a.custom_minimum_size.x = 52
	var c := Kit.label(value, 18, Kit.TEXT, Kit.semi)
	c.custom_minimum_size.x = 30
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return Kit.line_of([a, bar, c], 8)


func _portrait(i: int, d: ClassDef) -> Control:
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.custom_minimum_size = Vector2(0, 172)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	holder.add_child(vp)
	var world := Node3D.new()
	vp.add_child(world)
	var cam := Camera3D.new()
	cam.fov = 26.0
	world.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 1.35, -4.1), Vector3(0.0, 0.93, 0.0))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 150, 0)
	sun.light_energy = 1.3
	world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, -120, 0)
	fill.light_energy = 0.35
	world.add_child(fill)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.80, 0.90)
	env.environment.ambient_light_energy = 0.55
	world.add_child(env)
	var model := CharacterModel.create(i, MyGear.outfit(_defs, i), _team, _look, GameClient.wanted_number(), MySights.all(), MyCosmetics.all())
	_pose.flags = Protocol.F_ALIVE | Protocol.F_GROUND
	world.add_child(model)
	model.rotation.y = 0.5
	_models.append(model)
	_views.append(vp)
	return holder


func _process(dt: float) -> void:
	if _for_pad != InputSetup.using_pad:
		_explain()
	for i in _models.size():
		var busy := i == _current or _cards[i].is_hovered()
		_pose.vel = Vector3(0, 0, -_defs[i].walk_speed) if busy else Vector3.ZERO
		_models[i].animate(dt, _pose, 0.0)
		_models[i].rotation.y = lerp_angle(_models[i].rotation.y, 0.95 if busy else 0.5, 1.0 - exp(-6.0 * dt))


## Enter always deploys, even while a class or another button is highlighted. Only the number
## box keeps it for itself.
func _input(event: InputEvent) -> void:
	if _on_top != null:
		return
	var go := false
	if event is InputEventKey and event.pressed and not event.echo:
		go = (event as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER] and not _number_field.has_focus()
	elif event is InputEventJoypadButton and event.pressed:
		go = (event as InputEventJoypadButton).button_index == JOY_BUTTON_X
		if (event as InputEventJoypadButton).button_index == JOY_BUTTON_Y:
			get_viewport().set_input_as_handled()
			_open_info(_current)
			return
	if go:
		get_viewport().set_input_as_handled()
		Sfx.play("ui_click")
		_go()


func _unhandled_input(event: InputEvent) -> void:
	if _on_top != null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var n: int = (event as InputEventKey).physical_keycode - KEY_1
		if n >= 0 and n < _defs.size():
			get_viewport().set_input_as_handled()
			if not _locks.has(n):
				Sfx.play("ui_click")
			_select(n)
			return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pick_class") or event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		cancelled.emit()
	elif event is InputEventMouseButton and event.pressed and _number_field.has_focus():
		_number_field.release_focus()
