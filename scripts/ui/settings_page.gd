class_name SettingsPage
extends VBoxContainer
## All preferences, with Save at the top. Picture changes show right away; Cancel puts
## everything back.

signal finished

var in_match := false

const TABS: Array[String] = ["Picture", "Mouse and keys", "Controller", "Sound and more", "Progress", "Updates"]

static var _tab := 0 ## opens where you left it

var _before := {}
var _before_binds := {}
var _save: Button
var _tab_row := HBoxContainer.new()
var _holder := MarginContainer.new()
var _drawn: Label ## "drawn at 2560 x 1440"
var _pad: Label ## what the game sees of the controller, so a problem with it can be told apart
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
	_save.set_meta("start", true)
	var back := Kit.button("Cancel", _on_cancel)
	back.custom_minimum_size.x = 100
	add_child(Kit.line_of([Kit.label("Settings", 34, Kit.TEXT, Kit.bold), Kit.spacer(), back, _save]))
	_tab_row.add_theme_constant_override("separation", 5)
	add_child(_tab_row)
	_notice = Kit.note("", Kit.ACCENT, 19)
	_notice.visible = false
	add_child(_notice)
	_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_holder)
	_show_tab(_tab)
	if InputSetup.using_pad:
		(_tab_row.get_child(_tab) as Button).grab_focus.call_deferred()
	else:
		_save.grab_focus.call_deferred(true)


func _show_tab(i: int) -> void:
	_tab = i
	_stop_waiting()
	_say("")
	var on := Kit.focus_place(_tab_row)
	Kit.empty(_tab_row)
	_tab_row.set_meta("tabs", i)
	for k in TABS.size():
		var b := Kit.button(TABS[k], _show_tab.bind(k))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 19) # six of them have to fit next to each other
		for state: String in ["normal", "hover", "pressed"]:
			if k == i:
				b.add_theme_stylebox_override(state, Kit.box(Kit.FIELD_HOVER, 6, 6, 8, Kit.ACCENT))
			else:
				b.add_theme_stylebox_override(state, Kit.box(Kit.FIELD if state == "normal" else Kit.FIELD_HOVER, 6, 6, 8))
		_tab_row.add_child(b)
	if on >= 0:
		Kit.focus_again(_tab_row, i)
	_fill()


func _fill() -> void:
	var focus := Kit.focus_place(_holder)
	_drawn = null
	_pad = null
	for c in _holder.get_children():
		c.queue_free()
		_holder.remove_child(c)
	var page := Kit.column(4)
	match _tab:
		0: _picture(page)
		1: _keyboard(page)
		2: _controller(page)
		3: _sound(page)
		4: _progress(page)
		5: _updates(page)
	_holder.add_child(Kit.scroller(page))
	Kit.focus_again(_holder, focus)


func _say(text: String) -> void:
	_notice.text = text
	_notice.visible = text != ""


# --- Pages -----------------------------------------------------------------------------------

func _picture(page: Control) -> void:
	page.add_child(Kit.setting_row("Preset", Kit.choice(["Fastest", "Balanced", "Best"], _preset(), func(i: int) -> void:
		Settings.put("quality", i)
		Settings.put("shadows", i)
		Settings.put("antialiasing", i)
		Settings.put("resolution", 0)
		_live()
		_fill()), ""))
	page.add_child(Kit.setting_row("Window", Kit.choice(["Full screen", "Window"], 0 if Settings.num("window_mode") > 0.0 else 1, func(i: int) -> void:
		Settings.put("window_mode", 1 - i)
		_live())))
	page.add_child(Kit.setting_row("Resolution", _resolution_list(), ""))
	_drawn = Kit.note("", Kit.DIM, 17)
	page.add_child(_drawn)
	_choice(page, "Details", ["Low", "Medium", "High"], "quality", "Smoke, debris and small objects.")
	_choice(page, "Shadows", ["Off", "Low", "High"], "shadows")
	_choice(page, "Smooth edges", ["Off", "2x", "4x", "8x"], "antialiasing")
	_section(page, "View")
	_slider(page, "Field of view", "fov", 75.0, 120.0, 1.0, func(v: float) -> String: return "%d°" % int(v), "")
	_slider(page, "Brightness", "brightness", 0.7, 1.4, 0.05, _percent)
	_toggle(page, "Camera shake", "camera_shake")
	_section(page, "Name tags")
	_toggle(page, "Show name tags", "tags", "")
	_slider(page, "Name size", "name_size", 0.5, 2.5, 0.1, _percent)
	_section(page, "Minimap")
	_toggle(page, "Show minimap", "minimap", "")
	_choice(page, "Shape", ["Circle", "Square"], "minimap_shape")
	page.add_child(Kit.setting_row("Direction", Kit.choice(["North up", "Turns with you"], int(Settings.flag("minimap_turns")), func(i: int) -> void: Settings.put("minimap_turns", i == 1))))
	_slider(page, "Size", "minimap_size", 120.0, 400.0, 10.0, func(v: float) -> String: return "%d%%" % roundi(v / 2.0), "Shows the same part of the map at any size.")
	_section(page, "Speed")
	var limits := [60, 120, 144, 165, 240, 0]
	page.add_child(Kit.setting_row("Frame rate limit", Kit.choice(["60", "120", "144", "165", "240", "None"], maxi(0, limits.find(int(Settings.num("fps_limit")))), func(i: int) -> void:
		Settings.put("fps_limit", limits[i])
		_live())))
	_choice(page, "Screen tearing", ["Allow", "Off", "V-Sync"], "sync", _sync_hint())
	_toggle(page, "Show FPS and ping", "show_net", "F3 in a match: more details.")
	if Graphics.can_choose():
		page.add_child(Kit.setting_row("Graphics mode", Kit.choice(["Automatic", "Vulkan", "OpenGL"], _graphics, _pick_graphics), Graphics.explain()))
	_section(page, "Menus")
	_slider(page, "Text and menu size", "ui_scale", 0.8, 1.4, 0.05, _percent)


func _sync_hint() -> String:
	if Settings.no_tearing_works:
		return "Off: no frame rate limit. V-Sync: limited to the monitor."
	return "Off isn't supported by this graphics driver. V-Sync: limited to the monitor."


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
	list.add_item("PC default")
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
	list.add_item("%d × %d (native)" % [window.x, window.y])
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
	_slider(page, "Mouse sensitivity", "mouse_sensitivity", 0.2, 10.0, 0.1, func(v: float) -> String: return "%.1f" % v, "Same scale as CS and TF2.")
	_slider(page, "Sensitivity while aiming", "aim_sensitivity", 0.2, 2.0, 0.05, _percent)
	_toggle(page, "Invert up and down", "invert_y")
	_hold_or_press(page, "")
	_section(page, "Keys")
	_controls(page, InputSetup.KEYS)


func _controller(page: Control) -> void:
	_slider(page, "Turn speed, left and right", "stick_sensitivity_x", 1.0, 10.0, 0.1, func(v: float) -> String: return "%.1f" % v)
	_slider(page, "Turn speed, up and down", "stick_sensitivity_y", 1.0, 10.0, 0.1, func(v: float) -> String: return "%.1f" % v)
	_slider(page, "Stick dead zone", "stick_deadzone", 0.02, 0.4, 0.01, _percent, "Higher: stops stick drift.")
	_toggle(page, "Invert up and down", "stick_invert_y")
	_toggle(page, "Aim assist", "aim_assist", "On enemies: slows the stick and follows a little. Never with a mouse.")
	_pad = Kit.note("", Kit.DIM, 17)
	page.add_child(_pad)
	_toggle(page, "Vibration", "vibration", "On damage.")
	_hold_or_press(page, "pad_")
	_section(page, "Buttons")
	_controls(page, InputSetup.PAD)


func _hold_or_press(page: Control, device: String) -> void:
	for q: Array in [["Sprint", device + "sprint_toggle"], ["Crouch", device + "crouch_toggle"], ["Aim", device + "aim_toggle"]]:
		page.add_child(Kit.setting_row(q[0], Kit.choice(["Hold", "Toggle"], 1 if Settings.flag(q[1]) else 0, func(i: int) -> void: Settings.put(q[1], i == 1))))


func _sound(page: Control) -> void:
	_slider(page, "Volume", "volume", 0.0, 1.0, 0.05, _percent)
	_slider(page, "Music", "music", 0.0, 1.0, 0.05, _percent, "")
	_slider(page, "Street sounds", "ambience", 0.0, 1.0, 0.05, _percent, "")
	_toggle(page, "Hit sound", "hit_sound", "")
	_toggle(page, "Text chat", "chat", "Key: %s. Off hides all messages." % InputSetup.describe(InputSetup.binds("chat", InputSetup.KEYS)[0]) if not InputSetup.binds("chat", InputSetup.KEYS).is_empty() else "Off hides all messages.")
	_section(page, "Proximity chat")
	_choice(page, "Mode", ["Off", "Push to talk", "Always on"], "voice", "Range: %d m, both teams. Key: %s." % [int(GameConst.VOICE_REACH), InputSetup.hint("talk")])
	_toggle(page, "Noise filter", "noise_filter", "Removes fans, hum and most typing.")
	_slider(page, "Volume of others", "voice_volume", 0.0, 2.0, 0.1, _percent)
	var test := MicTest.new()
	page.add_child(Kit.setting_row("Microphone", _microphone_list(test)))
	page.add_child(test)


# --- Progress ----------------------------------------------------------------------------------------


## What these buttons do happens right away. Save and Cancel at the top have nothing to do with it.
func _progress(page: Control) -> void:
	page.add_child(Kit.setting_row("Your progress", Kit.label(Progress.describe(Progress.data), 21, Kit.TEXT, Kit.semi)))
	if in_match:
		page.add_child(Kit.note("Backups and resets are only possible from the start page.", Kit.DIM, 19))
		return
	_section(page, "Backup")
	page.add_child(Kit.setting_row("Save progress to a file", Kit.button("Save to file", _save_progress), "Everything unlocked and earned."))
	page.add_child(Kit.setting_row("Load progress from a file", Kit.button("Load file", _pick_progress_file), "Replaces the progress on this PC."))
	# The reset was meant for 0.8.0 only and stayed in 0.8.1 for testing. See READ ME FIRST.txt before taking it out.
	_section(page, "Start over")
	page.add_child(Kit.setting_row("Reset progress", Kit.button("Reset progress", _ask_to_reset), "Only Jim, the usual weapons and 0 %s. Stats and settings stay." % Tokenz.SHORT))
	if Progress.can_undo_reset():
		var before := Progress.before_reset()
		page.add_child(Kit.setting_row("Undo reset", Kit.button("Undo reset", _ask_to_undo), "Brings back: %s." % Progress.describe(before) if not before.is_empty() else ""))


func _save_progress() -> void:
	var path := LogBook.handy_folder().path_join(Progress.copy_name())
	_say("Saved as %s in this folder: %s" % [path.get_file(), path.get_base_dir()] if Progress.save_copy(path) else "Saving failed. Check the free disk space.")


## With a controller: the files that "Save to file" has made. The usual window for files needs a mouse.
func _pick_progress_file() -> void:
	if not InputSetup.using_pad:
		_browse()
		return
	var d := Dialog.open(self, "Load progress", 560)
	var found := LogBook.handy_folder()
	var files := Array(DirAccess.get_files_at(found)).filter(func(f: String) -> bool: return f.ends_with(".json") and "progress" in f.to_lower())
	files.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(found.path_join(a)) > FileAccess.get_modified_time(found.path_join(b)))
	if files.is_empty():
		d.box.add_child(Kit.note("No saved progress in this folder: %s" % found, Kit.TEXT, 21))
	var col := Kit.column(6)
	for f: String in files.slice(0, 12):
		var b := Kit.button(f.get_basename(), func() -> void:
			d.close()
			_ask_to_load(found.path_join(f)))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(b)
	if not files.is_empty():
		var room := Kit.scroller(col)
		room.custom_minimum_size.y = minf(mini(files.size(), 12) * 50.0 + 12.0, 330.0)
		d.box.add_child(room)
	d.answers([["Cancel", d.close, files.is_empty()], ["Other folder", func() -> void:
		d.close()
		_browse(), false]])
	if not files.is_empty():
		(col.get_child(0) as Button).grab_focus.call_deferred()


func _browse() -> void:
	var pick := FileDialog.new()
	pick.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	pick.access = FileDialog.ACCESS_FILESYSTEM
	pick.use_native_dialog = true
	pick.title = "Load progress"
	pick.filters = PackedStringArray(["*.json ; Progress"])
	pick.current_dir = LogBook.handy_folder()
	add_child(pick)
	pick.file_selected.connect(func(path: String) -> void:
		pick.queue_free()
		_ask_to_load(path))
	pick.canceled.connect(pick.queue_free)
	pick.popup_centered_ratio(0.7)


func _ask_to_load(path: String) -> void:
	var there := ProgressFile.read_copy(path)
	if there.is_empty():
		_say("That file has no progress in it.")
		return
	_ask("Load this progress?", "%s.\nIt replaces what is on this PC: %s." % [Progress.describe(there), Progress.describe(Progress.data)], "Load", func() -> void:
		var good := Progress.restore_copy(path)
		_fill()
		_say("Progress loaded." if good else "Loading failed. Nothing was changed."))


func _ask_to_reset() -> void:
	_ask("Reset progress?", "You start over with Jim, the usual weapons and 0 %s.\n\"Undo reset\" brings back what you have now: %s." % [Tokenz.SHORT, Progress.describe(Progress.data)], "Reset", func() -> void:
		var good := Progress.reset()
		_fill()
		_say("Progress reset." if good else "The reset failed. Nothing was changed."))


func _ask_to_undo() -> void:
	_ask("Undo the reset?", "Brings back: %s.\nWhat you have now goes away: %s." % [Progress.describe(Progress.before_reset()), Progress.describe(Progress.data)], "Undo reset", func() -> void:
		var good := Progress.undo_reset()
		_fill()
		_say("Your progress is back." if good else "That failed. Nothing was changed."))


## The careful answer has the focus.
func _ask(title: String, text: String, answer: String, action: Callable) -> void:
	var d := Dialog.open(self, title, 520)
	d.box.add_child(Kit.note(text, Kit.TEXT, 21))
	d.answers([["Cancel", d.close, false], [answer, func() -> void:
		d.close()
		action.call(), true]])


# --- Updates and betas --------------------------------------------------------------------------------


## Like on the page before, these buttons do it right away.
func _updates(page: Control) -> void:
	page.add_child(Kit.setting_row("Installed version", Kit.label(About.version() + (" (beta)" if About.is_beta() else ""), 21, Kit.TEXT, Kit.semi), "Normal versions install by themselves."))
	_section(page, "Beta")
	if in_match:
		page.add_child(Kit.note("Betas are only available from the start page.", Kit.DIM, 19))
		return
	var u := Updater.live
	if u == null:
		page.add_child(Kit.note("Only in finished copies of the game.", Kit.DIM, 19))
		return
	if not u.beta_checked.is_connected(_on_beta_checked):
		u.beta_checked.connect(_on_beta_checked)
		u.check(true)
	page.add_child(Kit.note("Unfinished versions for testing. Beta players only meet other beta players online.", Kit.DIM, 19))
	match u.beta_state:
		Updater.BetaState.THERE:
			page.add_child(Kit.setting_row("Beta %s" % u.beta.version, Kit.button("Download beta", _ask_for_beta, true), "%d MB." % (u.beta.size / 1000000)))
		Updater.BetaState.NONE:
			page.add_child(Kit.setting_row("Newest beta", Kit.label("Installed" if About.is_beta() else "None right now", 21, Kit.DIM)))
		Updater.BetaState.NO_ANSWER:
			page.add_child(Kit.setting_row("Couldn't check for a beta", Kit.button("Try again", _look_for_beta)))
		_:
			page.add_child(Kit.setting_row("Newest beta", Kit.label("Checking...", 21, Kit.DIM)))
	if About.is_beta() and u.latest != null:
		page.add_child(Kit.setting_row("Normal version %s" % u.latest.version, Kit.button("Back to normal version", _ask_to_go_back), "Tokenz, unlocks, settings and stats stay."))
	if BetaBackup.is_there():
		var there := BetaBackup.progress()
		page.add_child(Kit.setting_row("Backup from before the beta", Kit.button("Restore backup", _ask_to_restore_backup), "%s%s" % [Progress._date(BetaBackup.when()), ": %s." % Progress.describe(there) if not there.is_empty() else "."]))


func _look_for_beta() -> void:
	Updater.live.check(true)
	_fill()


func _on_beta_checked() -> void:
	if _tab == TABS.find("Updates"):
		_fill()


func _ask_for_beta() -> void:
	var u := Updater.live
	if u.beta == null:
		return
	_ask("Download beta %s?" % u.beta.version, "A beta is unfinished: things can be broken or missing.%s\nThe game restarts. You can go back to the normal version here." % ("" if About.is_beta() else "\nTokenz, unlocks, settings and stats get a backup first."), "Download", func() -> void:
		u.wanted.emit(Updater.Get.BETA))


func _ask_to_go_back() -> void:
	var u := Updater.live
	_ask("Back to version %s?" % u.latest.version, "The game downloads the normal version and restarts.\nTokenz, unlocks, settings and stats stay.", "Go back", func() -> void:
		u.wanted.emit(Updater.Get.NORMAL))


func _ask_to_restore_backup() -> void:
	var there := BetaBackup.progress()
	_ask("Restore the backup?", "Progress and settings go back to %s.%s\nThe stats keep every match." % [Progress._date(BetaBackup.when()), "\nBrings back: %s.\nWhat you have now goes away: %s." % [Progress.describe(there), Progress.describe(Progress.data)] if not there.is_empty() else ""], "Restore", func() -> void:
		var good := BetaBackup.restore()
		# Cancel must not bring back the settings from a moment ago.
		_before = Settings.values.duplicate()
		_before_binds = Settings.binds.duplicate(true)
		_fill()
		_say("Backup restored." if good else "Restoring failed."))


# --- Changing keys and buttons ------------------------------------------------------------------

func _controls(page: Control, device: int) -> void:
	var what := "key" if device == InputSetup.KEYS else "button"
	page.add_child(Kit.note("Click a slot, then press the new %s. Esc: cancel. Delete: clear." % what if not InputSetup.using_pad else "A on a slot, then press the new %s. %s: cancel. X on a slot: clear." % [what, "B" if device == InputSetup.KEYS else "Start"], Kit.DIM, 18))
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
			b.set_meta("slot", [row[0], device, slot])
			line.add_child(b)
		page.add_child(line)
	page.add_child(Kit.spacer(8))
	var reset := Kit.button("Reset to default", func() -> void:
		for row in InputSetup.ACTIONS:
			Settings.binds.erase("%s/%d" % [row[0], device])
		_say("Reset. Press Save to keep it.")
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
	var press := event as InputEventJoypadButton
	if _waiting == null:
		var on := get_viewport().gui_get_focus_owner() if press != null and press.pressed and press.button_index == JOY_BUTTON_X else null
		if on != null and on.has_meta("slot") and is_ancestor_of(on):
			get_viewport().set_input_as_handled()
			Sfx.play("ui_click")
			_waiting = on as Button
			_wait_action = on.get_meta("slot")[0]
			_wait_device = on.get_meta("slot")[1]
			_wait_slot = on.get_meta("slot")[2]
			_set_bind("")
		return
	if event is InputEventMouseMotion:
		return
	if _wait_device == InputSetup.KEYS and press != null and press.pressed and press.button_index in [JOY_BUTTON_B, JOY_BUTTON_START]:
		get_viewport().set_input_as_handled()
		_stop_waiting()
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
		if PadNav.live != null: # the stick may still be on its way back
			PadNav.live.wait_for_stick()
	elif event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()


func _set_bind(code: String) -> void:
	if code == "k:Escape" or code == "b:6":
		_say("%s is reserved for the menu." % ("Esc" if code == "k:Escape" else "Start"))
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
	var before := {} ## what the others had until now: InputSetup.binds() already leaves out what is mine
	for row in InputSetup.ACTIONS:
		before[row[0]] = InputSetup.binds(row[0], _wait_device).duplicate()
	Settings.binds[key] = mine
	var notice := ""
	if code != "":
		# One button never does two things.
		for row in InputSetup.ACTIONS:
			if row[0] == _wait_action:
				continue
			var theirs: Array = before[row[0]]
			if code in theirs:
				theirs.erase(code)
				Settings.binds["%s/%d" % [row[0], _wait_device]] = theirs
				notice = "%s was \"%s\". " % [InputSetup.describe(code), row[1]]
				if theirs.is_empty():
					notice += "\"%s\" is unassigned now." % row[1]
	_waiting = null
	_say(notice)
	_refill_keeping_place()


func _process(_dt: float) -> void:
	if _waiting != null and Time.get_ticks_msec() > _wait_until:
		_stop_waiting()
	if _pad != null:
		var pads := Input.get_connected_joypads()
		if pads.is_empty():
			_pad.text = "No controller found."
		else:
			var moving := GameClient._pad_stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y) >= GameClient.PAD_MEANT
			_pad.text = "Controller: %s. Right stick: %s." % [Input.get_joy_name(pads[0]), "seen" if moving else "move it to test"]
	if _drawn != null:
		var size_now := Settings.picture_size()
		var screen := Settings.window_size()
		_drawn.text = "Rendered at %d × %d%s." % [size_now.x, size_now.y, "" if size_now == screen else ", shown at %d × %d" % [screen.x, screen.y]]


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
	var text := "Applies at the next start of the game." if in_match else "Save restarts the game."
	if _graphics == Graphics.Mode.VULKAN:
		text += " If Vulkan fails, OpenGL is used."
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
		if Settings.values == _before and Settings.binds == _before_binds and _graphics == Graphics.mode:
			_on_cancel()
		else:
			Dialog.ask_to_save(self, _on_save, _on_cancel)
