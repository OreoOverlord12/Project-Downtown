class_name PauseMenu
extends Control
## Esc during a match. The match keeps running.

signal resume
signal change_class
signal leave

var client: GameClient
var _center := CenterContainer.new()
var _info: VBoxContainer
var _in_settings := false
var _in_people := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Kit.theme()
	var shade := ColorRect.new()
	shade.color = Color(Kit.INK, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_center)
	client.host_info_changed.connect(func() -> void:
		if _info != null and is_instance_valid(_info):
			_fill_info())
	_show_main()


func _clear() -> void:
	_info = null
	for c in _center.get_children():
		c.queue_free()
		_center.remove_child(c)


func _show_main() -> void:
	var from := "Settings" if _in_settings else ("Mute players" if _in_people else "")
	_in_settings = false
	_in_people = false
	_clear()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	var left := PanelContainer.new()
	var col := Kit.column(10)
	col.custom_minimum_size.x = 270
	col.add_child(Kit.label("Menu", 30, Kit.TEXT, Kit.bold))
	col.add_child(Kit.note("The match continues." if not client.is_host else ("The match continues. You are the host. If you leave, another player takes over." if client.can_move and client.company() > 0 else "The match continues. You are the host. It ends if you leave."), Kit.DIM, 19))
	col.add_child(Kit.button("Back to the match", func() -> void: resume.emit(), true))
	col.add_child(Kit.button("Change class", func() -> void: change_class.emit()))
	col.add_child(Kit.button("Switch teams", func() -> void:
		client.choose_team(1 - client.my_team())
		resume.emit()))
	col.add_child(Kit.button("Respawn", func() -> void:
		client.ask_respawn()
		resume.emit()))
	if client.is_host:
		col.add_child(Kit.button("Restart the match", func() -> void:
			client.restart_match()
			resume.emit()))
	if not _people().is_empty():
		col.add_child(Kit.button("Mute players", _show_people))
	col.add_child(Kit.button("Settings", _show_settings))
	col.add_child(Kit.button("Leave match", func() -> void: leave.emit()))
	var tally := client.tally
	if tally != null and tally.report == null and not tally.endless:
		col.add_child(Kit.note("Leaving now pays %s. The %s for finishing only come at the end." % [Tokenz.text(MatchPay.work_out(tally.total()).total()), Tokenz.text(Catalog.PAY_FINISHED)], Kit.DIM, 17))
	left.add_child(col)
	row.add_child(left)
	if client.is_host and client.host_code != "":
		var right := PanelContainer.new()
		_info = Kit.column(10)
		_info.custom_minimum_size.x = 440
		right.add_child(_info)
		row.add_child(right)
		_fill_info()
	_center.add_child(row)
	Kit.keep_inside(_center, row)
	Kit.focus_first(col)
	if InputSetup.using_pad: # back to where they came from
		for b: Button in col.find_children("*", "Button", false, false):
			if b.text == from:
				b.grab_focus()


## Everybody else who isn't a bot.
func _people() -> Array[GameClient.Entry]:
	var list: Array[GameClient.Entry] = []
	for e: GameClient.Entry in client.roster.values():
		if not e.is_bot and e.id != client.my_id:
			list.append(e)
	list.sort_custom(func(a: GameClient.Entry, b: GameClient.Entry) -> bool: return a.name.naturalnocasecmp_to(b.name) < 0)
	return list


func _show_people() -> void:
	_clear()
	_in_people = true
	var p := PanelContainer.new()
	var col := Kit.column(10)
	col.custom_minimum_size.x = 520
	var back := Kit.button("Back", _show_main, true)
	col.add_child(Kit.line_of([Kit.label("Mute players", 30, Kit.TEXT, Kit.bold), Kit.spacer(), back]))
	col.add_child(Kit.note("Hides their voice and messages until the game is closed.", Kit.DIM, 19))
	for e in _people():
		var key := VoiceChat.key_of(e)
		var row := Kit.setting_row(e.name, Kit.choice(["On", "Muted"], 1 if VoiceChat.muted.has(key) else 0, func(i: int) -> void:
			if i == 1:
				VoiceChat.muted[key] = true
			else:
				VoiceChat.muted.erase(key)))
		col.add_child(row)
	p.add_child(col)
	_center.add_child(p)
	Kit.keep_inside(_center, p)
	back.grab_focus(not InputSetup.using_pad)


func _fill_info() -> void:
	for c in _info.get_children():
		c.queue_free()
		_info.remove_child(c)
	_info.add_child(Kit.label("Invite a friend", 30, Kit.TEXT, Kit.bold))
	_info.add_child(Kit.note("Game code for \"Join a friend\":"))
	_info.add_child(_copy_row(client.host_code, "Copy code"))
	if client.host_reached > 0:
		_info.add_child(Kit.note("Code active.", Kit.GOOD, 19))
	else:
		_info.add_child(Kit.note("Works only in your home network so far. Connecting...", Kit.ACCENT, 19))
	_info.add_child(Kit.spacer(6))
	_info.add_child(Kit.label("If the code doesn't work", 23, Kit.TEXT, Kit.semi))
	if client.host_address != "":
		_info.add_child(Kit.note("Address to use instead:", Kit.DIM, 19))
		_info.add_child(_copy_row(client.host_address, "Copy address"))
	var home: Array[String] = []
	for ip in IP.get_local_addresses():
		if ip.count(".") == 3 and RouterHelper._is_private(ip) and not ip.begins_with("127.") and not ip.begins_with("169.") and not ip.begins_with("172.17."):
			home.append("%s:%d" % [ip, client.host_port])
	if not home.is_empty():
		_info.add_child(Kit.note("In your home network: %s" % " or ".join(home), Kit.DIM, 19))
	_info.add_child(Kit.note("Number from their screen, if one shows:", Kit.DIM, 19))
	var status := Kit.note("", Kit.GOOD, 19)
	var field := Kit.text_field("", "Like 198.51.100.4:51820", func(_s: String) -> void: pass, 250)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.set_meta("keys", "code")
	field.set_meta("title", "Number from their screen")
	var go := func() -> void:
		var parts := GameClient.split_address(field.text)
		if String(parts[0]).is_valid_ip_address() and int(parts[1]) > 0:
			client.let_in("%s:%d" % parts)
			status.add_theme_color_override("font_color", Kit.GOOD)
			status.text = "Opening the connection. Takes a few seconds."
		else:
			status.add_theme_color_override("font_color", Kit.BAD)
			status.text = "Invalid. Format: 198.51.100.4:51820"
	field.text_submitted.connect(func(_s: String) -> void: go.call())
	var paste := Kit.button("Paste", func() -> void: field.text = DisplayServer.clipboard_get().strip_edges().left(60))
	_info.add_child(Kit.line_of([field, paste, Kit.button("Let them in", go, true)], 8))
	_info.add_child(status)
	if client.host_varies:
		_info.add_child(Kit.note("Your router is strict. If a friend's is strict too, somebody else has to host.", Kit.ACCENT, 19))
	var report: Button
	report = Kit.button("Copy connection report", func() -> void:
		DisplayServer.clipboard_set(NetLog.report())
		report.text = "Copied")
	report.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_info.add_child(report)


func _copy_row(text: String, label: String) -> Control:
	var field := Kit.text_field(text, "", func(_s: String) -> void: pass, 240)
	field.editable = false
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_theme_font_size_override("font_size", 26)
	var b: Button
	b = Kit.button(label, func() -> void:
		DisplayServer.clipboard_set(text)
		b.text = "Copied")
	return Kit.line_of([field, b])


func _show_settings() -> void:
	_clear()
	_in_settings = true
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(760, minf(640.0, size.y - 50.0))
	var page := SettingsPage.new()
	page.in_match = true
	page.finished.connect(_show_main)
	p.add_child(page)
	_center.add_child(p)
	Kit.keep_inside(_center, p)


func _unhandled_input(event: InputEvent) -> void:
	if not _in_settings and (event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		if _in_people:
			_show_main()
		else:
			resume.emit()
