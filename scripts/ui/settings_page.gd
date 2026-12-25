class_name SettingsPage
extends VBoxContainer
## All preferences, with Save at the top. Picture changes show right away; Cancel puts
## everything back.

signal finished

var in_match := false

const TABS: Array[String] = ["Picture", "Mouse and keys", "Controller", "Sound and more"]

static var _tab := 0 ## opens where you left it

var _before := {}
var _before_binds := {}
var _save: Button
var _tab_row := HBoxContainer.new()
var _holder := MarginContainer.new()
var _drawn: Label ## "drawn at 2560 x 1440"
var _notice: Label
var _graphics := Graphics.mode
var _waiting: Button ## the control that is waiting for a new key
var _wait_action := ""
var _wait_device := 0
var _wait_slot := 0
var _wait_until := 0
var _done := false


func _ready() -> void:
	_before = Settings.values.duplicate()
	_before_binds = Settings.binds.duplicate(true)
	add_theme_constant_override("separation", 12)
	_save = Kit.button("Save", _on_save, true)
	_save.custom_minimum_size.x = 120
	var back := Kit.button("Cancel", _on_cancel)
	back.custom_minimum_size.x = 100
	add_child(Kit.line_of([Kit.label("Settings", 34, Kit.TEXT, Kit.bold), Kit.spacer(), back, _save]))
	_tab_row.add_theme_constant_override("separation", 6)
	add_child(_tab_row)
	_notice = Kit.note("", Kit.ACCENT, 19)
	_notice.visible = false
	add_child(_notice)
	_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_holder)
	_show_tab(_tab)
	_save.grab_focus.call_deferred(not InputSetup.using_pad)


func _show_tab(i: int) -> void:
	_tab = i
	_stop_waiting()
	_say("")
	for c in _tab_row.get_children():
		c.queue_free()
	for k in TABS.size():
		var b := Kit.button(TABS[k], _show_tab.bind(k))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if k == i:
			for state: String in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(state, Kit.box(Kit.FIELD_HOVER, 6, 10, 8, Kit.ACCENT))
		_tab_row.add_child(b)
	_fill()


func _fill() -> void:
	_drawn = null
	for c in _holder.get_children():
		c.queue_free()
		_holder.remove_child(c)
	var page := Kit.column(4)
	match _tab:
		0: _picture(page)
		1: _keyboard(page)
		2: _controller(page)
		3: _sound(page)
	_holder.add_child(Kit.scroller(page))


func _say(text: String) -> void:
	_notice.text = text
	_notice.visible = text != ""


# --- Pages -----------------------------------------------------------------------------------

func _picture(page: Control) -> void:
	page.add_child(Kit.setting_row("Quick choice", Kit.choice(["Fastest", "Balanced", "Best"], _preset(), func(i: int) -> void:
		Settings.put("quality", i)
		Settings.put("shadows", i)
		Settings.put("antialiasing", i)
		Settings.put("resolution", 0)
		_live()
		_fill()), "Fastest is for older PCs. You can still change everything below."))
	page.add_child(Kit.setting_row("Window", Kit.choice(["Full screen", "In a window"], 0 if Settings.num("window_mode") > 0.0 else 1, func(i: int) -> void:
		Settings.put("window_mode", 1 - i)
		_live())))
	page.add_child(Kit.setting_row("Resolution", _resolution_list(), ""))
	_drawn = Kit.note("", Kit.DIM, 17)
	page.add_child(_drawn)
	_choice(page, "Details", ["Low", "Medium", "High"], "quality", "Small things inside buildings, smoke and debris.")
	_choice(page, "Shadows", ["Off", "Low", "High"], "shadows")
	_choice(page, "Smooth edges", ["Off", "2x", "4x", "8x"], "antialiasing")
	_section(page, "View")
	_slider(page, "Field of view", "fov", 75.0, 120.0, 1.0, func(v: float) -> String: return "%d°" % int(v), "How much you see to the sides.")
	_slider(page, "Brightness", "brightness", 0.7, 1.4, 0.05, _percent)
	_toggle(page, "Camera shake", "camera_shake")
	_section(page, "Name tags")
	_toggle(page, "Show names above players", "tags", "Turns off your teammates' names, and an enemy's name when you aim at them.")
	_slider(page, "Name size", "name_size", 0.5, 2.5, 0.1, _percent)
	_section(page, "Speed")
	var limits := [60, 120, 144, 165, 240, 0]
	page.add_child(Kit.setting_row("Frame rate limit", Kit.choice(["60", "120", "144", "165", "240", "None"], maxi(0, limits.find(int(Settings.num("fps_limit")))), func(i: int) -> void:
		Settings.put("fps_limit", limits[i])
		_live())))
	_choice(page, "Picture splits when you turn", ["Allow", "Stop it", "V-Sync"], "sync", _sync_hint())
	_toggle(page, "Show frame rate and ping", "show_net", "F3 shows more detail during a match.")
	if Graphics.can_choose():
		page.add_child(Kit.setting_row("Graphics mode", Kit.choice(["Automatic", "Vulkan", "OpenGL"], _graphics, _pick_graphics), "Automatic suits almost everybody. " + Graphics.explain()))
	_section(page, "Menus")
	_slider(page, "Text and menu size", "ui_scale", 0.8, 1.4, 0.05, _percent)


func _sync_hint() -> String:
	if Settings.no_tearing_works:
		return "\"Stop it\" doesn't limit your frame rate. V-Sync does: it waits for the monitor."
	return "Your graphics driver can't do \"Stop it\", so that does nothing here. V-Sync does work, but limits the frame rate to your monitor's."


## Which quick choice matches the current settings, or none.
func _preset() -> int:
	var q := int(Settings.num("quality"))
	if int(Settings.num("shadows")) == q and int(Settings.num("antialiasing")) == q and Settings.num("resolution") <= 0.0:
		return q
	return -1


func _microphone_list(test: MicTest) -> OptionButton:
	var list := OptionButton.new()
	list.custom_minimum_size = Vector2(330, 42)
	list.clip_text = true
	list.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	list.get_popup().max_size.y = 420
	list.add_item("The one your PC uses")
	var names := VoiceMic.names()
	for i in names.size():
		if names[i] != "Default":
			list.add_item(names[i])
			if names[i] == Settings.text("microphone"):
				list.selected = list.item_count - 1
	list.item_selected.connect(func(i: int) -> void:
		Sfx.play("ui_click")
		Settings.put("microphone", "" if i == 0 else list.get_item_text(i))
		test.again())
	return list


func _resolution_list() -> OptionButton:
	var list := OptionButton.new()
	list.custom_minimum_size = Vector2(290, 42)
	var window := Settings.window_size()
	list.add_item("%d × %d (your screen)" % [window.x, window.y])
	list.set_item_metadata(0, 0)
	for lines: int in [2160, 1800, 1440, 1200, 1080, 900, 720, 600, 540]:
		if lines < window.y:
			list.add_item("%d × %d" % [roundi(float(window.x) * lines / window.y), lines])
			list.set_item_metadata(list.item_count - 1, lines)
	var now := int(Settings.num("resolution"))
	list.selected = 0
	for i in list.item_count:
		if now > 0 and int(list.get_item_metadata(i)) == now:
			list.selected = i
	list.item_selected.connect(func(i: int) -> void:
		Sfx.play("ui_click")
		Settings.put("resolution", int(list.get_item_metadata(i)))
		_live())
	return list


func _keyboard(page: Control) -> void:
	_slider(page, "Mouse sensitivity", "mouse_sensitivity", 0.2, 10.0, 0.1, func(v: float) -> String: return "%.1f" % v, "Same scale as Counter-Strike and Team Fortress 2.")
	_slider(page, "Sensitivity while aiming", "aim_sensitivity", 0.2, 2.0, 0.05, _percent)
	_toggle(page, "Invert up and down", "invert_y")
	_hold_or_press(page, "")
	_section(page, "Keys")
	_controls(page, InputSetup.KEYS)


func _controller(page: Control) -> void:
	_slider(page, "Turn speed, sideways", "stick_sensitivity_x", 1.0, 10.0, 0.1, func(v: float) -> String: return "%.1f" % v)
	_slider(page, "Turn speed, up and down", "stick_sensitivity_y", 1.0, 10.0, 0.1, func(v: float) -> String: return "%.1f" % v)
	_slider(page, "Stick dead zone", "stick_deadzone", 0.02, 0.4, 0.01, _percent, "Raise this if the view drifts by itself.")
	_toggle(page, "Invert up and down", "stick_invert_y")
	_toggle(page, "Aim help", "aim_assist", "Slows your aim slightly when an enemy is under the crosshair. Controller only.")
	_toggle(page, "Vibration", "vibration", "When you get hit.")
	_hold_or_press(page, "pad_")
	_section(page, "Buttons")
	_controls(page, InputSetup.PAD)


func _hold_or_press(page: Control, device: String) -> void:
	for q: Array in [["Sprint", device + "sprint_toggle"], ["Crouch", device + "crouch_toggle"], ["Aim", device + "aim_toggle"]]:
		page.add_child(Kit.setting_row(q[0], Kit.choice(["Hold", "Press once"], 1 if Settings.flag(q[1]) else 0, func(i: int) -> void: Settings.put(q[1], i == 1))))


func _sound(page: Control) -> void:
	_slider(page, "Volume", "volume", 0.0, 1.0, 0.05, _percent)
	_slider(page, "Music", "music", 0.0, 1.0, 0.05, _percent, "Quieter during matches than in the menus.")
	_slider(page, "Street sounds", "ambience", 0.0, 1.0, 0.05, _percent, "Traffic and birds in the background.")
	_toggle(page, "Hit sound", "hit_sound", "A click when your bullet lands.")
	_toggle(page, "Text chat", "chat", "Press %s in a match to write. Switched off, you don't see what others write." % InputSetup.describe(InputSetup.binds("chat", InputSetup.KEYS)[0]) if not InputSetup.binds("chat", InputSetup.KEYS).is_empty() else "")
	_section(page, "Voice chat")
	_choice(page, "Talking to people nearby", ["Off", "Hold a key", "Always on"], "voice", "Everybody within 30 meters hears you, friend or enemy. The key is %s. Off also means you hear nobody." % InputSetup.hint("talk"))
	_slider(page, "How loud others are", "voice_volume", 0.0, 2.0, 0.1, _percent)
	var test := MicTest.new()
	page.add_child(Kit.setting_row("Microphone", _microphone_list(test)))
	page.add_child(test)


# --- Changing keys and buttons ------------------------------------------------------------------

func _controls(page: Control, device: int) -> void:
	page.add_child(Kit.note("Click a button, then press the new one. Esc cancels, Delete leaves it empty. %s always opens the menu." % ("Esc" if device == InputSetup.KEYS else "Start"), Kit.DIM, 18))
	for row in InputSetup.ACTIONS:
		if row[0] == "menu":
			continue
		var line := HBoxContainer.new()
		line.custom_minimum_size.y = 46
		line.add_theme_constant_override("separation", 8)
		var name_label := Kit.label(row[1], 21)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		var codes := InputSetup.binds(row[0], device)
		for slot in 2:
			var b := Button.new()
			b.custom_minimum_size = Vector2(158, 40)
			b.clip_text = true
			b.text = InputSetup.describe(codes[slot]) if slot < codes.size() else "-"
			if slot >= codes.size():
				b.add_theme_color_override("font_color", Color(Kit.DIM, 0.6))
			b.pressed.connect(_wait_for.bind(b, row[0], device, slot))
			line.add_child(b)
		page.add_child(line)
	page.add_child(Kit.spacer(8))
	var reset := Kit.button("Put these back to how they came", func() -> void:
		for row in InputSetup.ACTIONS:
			Settings.binds.erase("%s/%d" % [row[0], device])
		_say("Back to the standard controls. Press Save to keep it.")
		_fill())
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	page.add_child(reset)


func _wait_for(b: Button, action: String, device: int, slot: int) -> void:
	_stop_waiting()
	Sfx.play("ui_click")
	_waiting = b
	_wait_action = action
	_wait_device = device
	_wait_slot = slot
	_wait_until = Time.get_ticks_msec() + 8000
	b.text = "Press a key..." if device == InputSetup.KEYS else "Press a button..."
	b.add_theme_color_override("font_color", Kit.ACCENT)
	b.add_theme_color_override("font_hover_color", Kit.ACCENT)
	b.add_theme_color_override("font_focus_color", Kit.ACCENT)
	_say("")


func _stop_waiting() -> void:
	if _waiting != null:
		_waiting = null
		if _holder.get_child_count() > 0:
			_refill_keeping_place()


## Rebuilds the list without jumping back to the top.
func _refill_keeping_place() -> void:
	var place := 0
	var old := _holder.get_child(0) as ScrollContainer
	if old != null:
		place = old.scroll_vertical
	_fill()
	var fresh := _holder.get_child(0) as ScrollContainer
	await get_tree().process_frame
	if is_instance_valid(fresh):
		fresh.scroll_vertical = place


func _input(event: InputEvent) -> void:
	if _waiting == null:
		return
	if event is InputEventMouseMotion:
		return
	if event is InputEventKey and event.is_pressed():
		var key := (event as InputEventKey).physical_keycode
		if key == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_stop_waiting()
			return
		if key == KEY_DELETE:
			get_viewport().set_input_as_handled()
			_set_bind("")
			return
	var code := InputSetup.code_for(event, _wait_device)
	if code != "":
		get_viewport().set_input_as_handled()
		_set_bind(code)
	elif event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()


func _set_bind(code: String) -> void:
	if code == "k:Escape" or code == "b:6":
		_say("That one always opens the menu. Pick another.")
		_stop_waiting()
		return
	var key := "%s/%d" % [_wait_action, _wait_device]
	var mine := InputSetup.binds(_wait_action, _wait_device).duplicate()
	mine.erase(code)
	if code == "":
		if _wait_slot < mine.size():
			mine.remove_at(_wait_slot)
	elif _wait_slot < mine.size():
		mine[_wait_slot] = code
	else:
		mine.append(code)
	Settings.binds[key] = mine
	var notice := ""
	if code != "":
		# One button never does two things.
		for row in InputSetup.ACTIONS:
			if row[0] == _wait_action:
				continue
			var theirs := InputSetup.binds(row[0], _wait_device)
			if code in theirs:
				theirs = theirs.duplicate()
				theirs.erase(code)
				Settings.binds["%s/%d" % [row[0], _wait_device]] = theirs
				notice = "%s was \"%s\" before. " % [InputSetup.describe(code), row[1]]
				if theirs.is_empty():
					notice += "\"%s\" has no button now." % row[1]
	_waiting = null
	_say(notice)
	_refill_keeping_place()


func _process(_dt: float) -> void:
	if _waiting != null and Time.get_ticks_msec() > _wait_until:
		_stop_waiting()
	if _drawn != null:
		var size_now := Settings.picture_size()
		var screen := Settings.window_size()
		_drawn.text = "The game is drawn at %d × %d right now%s." % [size_now.x, size_now.y, "" if size_now == screen else ", then stretched to %d × %d" % [screen.x, screen.y]]


# --- Rows ----------------------------------------------------------------------------------------

static func _percent(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


## Shows a picture setting right away.
func _live() -> void:
	Settings.apply()


func _section(page: Control, title: String) -> void:
	page.add_child(Kit.spacer(12))
	page.add_child(Kit.label(title, 25, Kit.ACCENT, Kit.bold))


func _slider(page: Control, title: String, key: String, low: float, high: float, step: float, shown: Callable, hint := "") -> void:
	page.add_child(Kit.setting_row(title, Kit.slider(Settings.num(key), low, high, step, shown, func(v: float) -> void:
		Settings.put(key, v)
		if key in ["volume", "brightness", "music", "ambience"]:
			_live()), hint))


func _toggle(page: Control, title: String, key: String, hint := "") -> void:
	page.add_child(Kit.setting_row(title, Kit.toggle(Settings.flag(key), func(on: bool) -> void:
		Settings.put(key, on)), hint))


func _choice(page: Control, title: String, options: Array, key: String, hint := "") -> void:
	page.add_child(Kit.setting_row(title, Kit.choice(options, int(Settings.num(key)), func(i: int) -> void:
		Settings.put(key, i)
		_live()), hint))


## This one can only change while the game starts.
func _pick_graphics(i: int) -> void:
	_graphics = i as Graphics.Mode
	if Graphics.should_be_opengl(_graphics) == Graphics.in_opengl():
		_say("")
		return
	var text := "Press Save, and it changes the next time you start the game." if in_match else "Press Save, and the game starts again with it."
	if _graphics == Graphics.Mode.VULKAN:
		text += " If Vulkan doesn't work on this PC, the game goes back to OpenGL by itself."
	_say(text)


func _on_save() -> void:
	_done = true
	Settings.save_file()
	InputSetup.apply()
	if _graphics != Graphics.mode and Graphics.choose(_graphics) and not in_match:
		Graphics.start_again()
		return
	Settings.apply()
	finished.emit()


## The page closes by itself when the match moves to another host. Then keep what was changed.
func _exit_tree() -> void:
	if not _done:
		_done = true
		Settings.save_file()
		InputSetup.apply()
		if _graphics != Graphics.mode:
			Graphics.choose(_graphics) # from the next start on
		Settings.apply()


func _on_cancel() -> void:
	_done = true
	for key: String in _before:
		Settings.values[key] = _before[key]
	Settings.binds = _before_binds
	Settings.apply()
	finished.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_cancel()
