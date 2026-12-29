class_name MainMenu
extends CanvasLayer
## Title screen, hosting, joining, and the "connecting" page.

signal quick
signal practice
signal host(server_only: bool)
signal join(address: String)
signal cancel_connecting
signal quit
signal start_update(what: Updater.Get)
signal stop_update
signal look_again ## for a new version
signal home_shown
signal join_squad ## the match that the leader is in

const WIDTH := 560.0

var squad: Squad
var broker := "" ## for tests
static var _hosts := false ## which side of the Custom Match page was open last
var _browser: MatchBrowser
var _friends: PanelContainer ## who is in the squad, at the top right of the start page
var _squad_button: Button
var _root := Control.new()
var _holder := MarginContainer.new()
var _page := ""
var _backing := ColorRect.new()
var _connect_text: Label
var _connect_help: VBoxContainer
var _lan: PacketPeerUDP
var _lan_games := {}
var _lan_list: VBoxContainer
var _lan_timer := 0.0
var _join_field: LineEdit
var _goals: Dictionary[String, HBoxContainer] = {} ## map -> kills to win, on the page for hosting
var _sizes: VBoxContainer ## the same for everything that every map has of its own
var _playing: Label ## the maps for Quick Match, beside its button
var new_version := "" ## set when there is one
var new_beta := "" ## a newer one than this beta
var _getting := Updater.Get.UPDATE
var _no_answer := false ## couldn't find out if there is one
var _no_answer_row: Control
var _no_answer_gaps: Array[Control] = [] ## make room for that line
var _lights: ChristmasLights
var _news := 0 ## which version's page is open
var _news_from := -1 ## the first one they hadn't seen, when it opened by itself
var _update_text: Label
var _update_bar: ProgressBar
var _update_buttons: HBoxContainer


func _ready() -> void:
	layer = 10
	_root.theme = Kit.theme()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var fade := TextureRect.new()
	var g := GradientTexture2D.new()
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 0.85])
	grad.colors = PackedColorArray([Color(Kit.INK, 0.94), Color(Kit.INK, 0.72), Color(Kit.INK, 0.0)])
	g.gradient = grad
	fade.texture = g
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(fade)
	# Pages full of controls get a solid backing; the title page shows the characters.
	_backing.color = Color(Kit.INK, 0.93)
	_backing.anchor_bottom = 1.0
	_backing.offset_right = WIDTH + 144
	_backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_backing)
	if ChristmasLights.in_season():
		_lights = ChristmasLights.new()
		_root.add_child(_lights) # behind the texts and buttons
	_holder.anchor_bottom = 1.0
	_holder.offset_right = WIDTH + 96
	for side: String in ["left", "top", "bottom"]:
		_holder.add_theme_constant_override("margin_" + side, 48)
	_holder.add_theme_constant_override("margin_right", 0)
	_root.add_child(_holder)
	if squad != null:
		squad.changed.connect(_show_friends)
	show_home()


func _clear(page: String) -> void:
	_page = page
	_show_friends()
	_widen(false)
	_backing.visible = page != "home"
	_stop_lan()
	if _browser != null:
		_browser.queue_free()
		_browser = null
	_connect_text = null
	_connect_help = null
	_lan_list = null
	_join_field = null
	for c in _holder.get_children():
		c.queue_free()
		_holder.remove_child(c)
	for c in _root.get_children():
		if c is Dialog: # it was about the page that's gone now
			(c as Dialog).close()


func _header(title: String, action: Button = null) -> Control:
	var back := Kit.button("Back", show_home)
	back.custom_minimum_size.x = 90
	var items: Array = [Kit.label(title, 38, Kit.TEXT, Kit.bold), Kit.spacer(), back]
	if action != null:
		items.append(action)
	return Kit.line_of(items)


func _name_row() -> Control:
	return Kit.setting_row("Your name", Kit.text_field(Settings.text("player_name"), "Player", func(s: String) -> void: Settings.put("player_name", s), 250))


# --- Pages ----------------------------------------------------------------------------------------

func show_home(message := "") -> void:
	var from := _page
	_clear("home")
	# With large menu text there's less room, so everything moves closer together.
	var room := get_viewport().get_visible_rect().size.y - (110.0 if message != "" else 0.0) - (70.0 if not Progress.notices.is_empty() else 0.0) \
			- (66.0 if new_version != "" or new_beta != "" else 0.0)
	var tight := clampf((room - 545.0) / 270.0, 0.0, 1.0)
	var col := Kit.column(roundi(lerpf(3, 12, tight)))
	for side: String in ["top", "bottom"]:
		_holder.add_theme_constant_override("margin_" + side, roundi(lerpf(10, 48, tight)))
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(Kit.label(About.title(), roundi(lerpf(40, 68, tight)), Kit.TEXT, Kit.bold))
	var news := Kit.button("What's new", func() -> void: show_news())
	news.custom_minimum_size.y = 32
	news.add_theme_font_size_override("font_size", 19)
	var line: Array = [Kit.label("Working title  ·  test build %s" % About.version(), 21, Kit.DIM), news, Tokenz.chip()]
	if About.is_beta():
		line = [_beta_sign(), Kit.label(About.version(), 21, Kit.TEXT, Kit.semi), news, Tokenz.chip()]
	col.add_child(Kit.line_of(line, 14))
	var last := Progress.last
	if last != null and not last.shown and last.fresh > 0:
		last.shown = true
		col.add_child(Kit.label("%s for the last match%s." % [Tokenz.gain(last.fresh), "" if last.facts.finished or last.facts.cut_off or last.facts.endless else ". Finishing it pays %d more" % Catalog.PAY_FINISHED], 20, Tokenz.GOLD, Kit.semi))
		Sfx.play("tokens_in", -8.0)
	if not Progress.notices.is_empty():
		col.add_child(_notice(Progress.notices))
	if message != "":
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", Kit.box(Color(Kit.BAD, 0.16), 8, 16, 10, Color(Kit.BAD, 0.7)))
		box.add_child(Kit.note(message, Kit.TEXT, 21))
		col.add_child(box)
	if new_version != "":
		var get_it := Kit.button("Update to version %s" % new_version, func() -> void: start_update.emit(Updater.Get.UPDATE))
		get_it.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		col.add_child(get_it)
	elif new_beta != "":
		var get_beta := Kit.button("Download beta %s" % new_beta, func() -> void: start_update.emit(Updater.Get.BETA))
		get_beta.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		col.add_child(get_beta)
	var retry := Kit.button("Try again", func() -> void: look_again.emit())
	retry.custom_minimum_size.y = 32
	retry.add_theme_font_size_override("font_size", 19)
	_no_answer_row = Kit.line_of([Kit.label("Couldn't check for a new version.", 19, Kit.DIM), retry], 14)
	col.add_child(_no_answer_row)
	_no_answer_gaps = [Kit.spacer(lerpf(1, 14, tight)), Kit.spacer(lerpf(1, 8, tight))]
	col.add_child(_no_answer_gaps[0])
	var buttons := Kit.column(roundi(lerpf(3, 8, tight)))
	buttons.custom_minimum_size.x = 340
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var list := [
		["Quick Match", func() -> void: quick.emit(), true],
		["Squad", func() -> void: open_squad(), false],
		["Custom Match", func() -> void: show_custom(), false],
		["Weapons", show_weapons, false],
		["Stats", show_stats, false],
		["Settings", show_settings, false],
		["Quit", func() -> void: quit.emit(), false],
	]
	var rows: Array[Button] = []
	for item: Array in list:
		var b := Kit.button(item[0], item[1], item[2])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = lerpf(31, 46, tight)
		b.add_theme_font_size_override("font_size", roundi(lerpf(21, 26, tight)))
		b.custom_minimum_size.x = 340
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		rows.append(b)
		if item[0] == "Squad":
			_squad_button = b
		buttons.add_child(b if rows.size() > 1 else _split(b, lerpf(31, 46, tight)))
	col.add_child(buttons)
	col.add_child(_no_answer_gaps[1])
	var name_row := _name_row()
	name_row.custom_minimum_size.x = 340
	name_row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(name_row)
	_holder.add_child(col)
	for b in rows:
		for state: String in ["normal", "hover", "pressed"]:
			var box := b.get_theme_stylebox(state).duplicate() as StyleBoxFlat
			box.content_margin_top = lerpf(2, 8, tight)
			box.content_margin_bottom = box.content_margin_top
			b.add_theme_stylebox_override(state, box)
	_show_friends()
	show_no_answer(_no_answer)
	Kit.focus_first(rows[0])
	if InputSetup.using_pad: # back to where they came from
		if from == "news":
			news.grab_focus()
		for b in rows:
			if b.text == {"host": "Custom Match", "join": "Custom Match", "weapons": "Weapons", "stats": "Stats", "settings": "Settings"}.get(from, ""):
				b.grab_focus()
	home_shown.emit()


## The Squad window, beside its button.
func open_squad() -> void:
	if squad == null or _page != "home":
		return
	var d := Dialog.open(_root, "Squad", 400, _squad_button)
	var p := SquadPanel.create(squad)
	p.join_them.connect(func() -> void:
		d.close()
		join_squad.emit())
	d.box.add_child(p)
	Kit.focus_first(p)


## Quick Match was pressed by somebody who doesn't lead.
func say_who_leads() -> void:
	var l := squad.leader()
	var d := Dialog.open(_root, "%s leads the squad" % (l.name if l != null else "Somebody else"), 440)
	d.box.add_child(Kit.note("Quick Match starts for everybody when the leader presses it.", Kit.TEXT, 21))
	var list: Array = [["OK", d.close, true], ["Leave the squad", func() -> void:
		d.close()
		squad.leave(), false]]
	if squad.match_to_join() != null:
		list.push_front(["Join their match", func() -> void:
			d.close()
			join_squad.emit(), true])
		list[1][2] = false
	d.answers(list)


## At the top right of the start page, as long as there's room for it.
func _show_friends() -> void:
	if _friends != null:
		_friends.queue_free()
		_friends = null
	if _squad_button != null and is_instance_valid(_squad_button) and squad != null:
		_squad_button.text = "Squad" if not squad.active() else "Squad  (%d)" % squad.members().size()
	if squad == null or not squad.active() or _page != "home" or _root.get_viewport_rect().size.x < 1000.0:
		return
	_friends = PanelContainer.new()
	_friends.add_theme_stylebox_override("panel", Kit.box(Color(Kit.INK, 0.82), 10, 18, 14, Color(Kit.LINE, 0.9)))
	var col := Kit.column(8)
	col.custom_minimum_size.x = 250
	col.add_child(Kit.line_of([Kit.label("Squad", 24, Kit.TEXT, Kit.bold), Kit.spacer(), Kit.label(squad.code, 24, Kit.ACCENT, Kit.bold)]))
	col.add_child(SquadPanel.people(squad, 20))
	_friends.add_child(col)
	for c: Control in _friends.find_children("*", "Control", true, false):
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_friends.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_friends)
	_root.move_child(_friends, _holder.get_index()) # windows open on top of it
	_friends.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 0)
	_friends.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_friends.offset_right = -28
	_friends.offset_left = -28
	_friends.offset_top = 40


## The Quick Match button with an arrow at its end, which opens what to play.
func _split(b: Button, high: float) -> Control:
	b.custom_minimum_size.x = 294
	var arrow := Kit.button("", func() -> void: pass, true)
	arrow.custom_minimum_size = Vector2(44, high)
	arrow.tooltip_text = "Game mode and maps"
	arrow.pressed.connect(func() -> void: _open_play(arrow))
	arrow.draw.connect(func() -> void:
		var m := arrow.size * 0.5
		var k := minf(high, 40.0) / 40.0
		arrow.draw_colored_polygon(PackedVector2Array([m + Vector2(-5, -9) * k, m + Vector2(8, 0) * k, m + Vector2(-5, 9) * k]), Kit.INK))
	# They look like one button with a line in it.
	for pair: Array in [[b, true], [arrow, false]]:
		for state: String in ["normal", "hover", "pressed"]:
			var box := (pair[0] as Button).get_theme_stylebox(state).duplicate() as StyleBoxFlat
			box.corner_radius_top_right = 0 if pair[1] else box.corner_radius_top_right
			box.corner_radius_bottom_right = box.corner_radius_top_right
			box.corner_radius_top_left = box.corner_radius_top_left if pair[1] else 0
			box.corner_radius_bottom_left = box.corner_radius_top_left
			(pair[0] as Button).add_theme_stylebox_override(state, box)
	var line := Kit.line_of([b, arrow, _what_to_play()], 2)
	return line


## Beside the button: what is picked, if it isn't everything.
func _what_to_play() -> Control:
	_playing = Kit.label("", 19, Kit.DIM)
	_say_what_to_play()
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 12)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(_playing)
	return m


func _say_what_to_play() -> void:
	if _playing != null and is_instance_valid(_playing):
		var on := Settings.maps_on("quick_off")
		_playing.text = "" if on.size() == MapList.all().size() else ", ".join(on.map(func(m: MapList.Entry) -> String: return m.title))


## The game mode and the maps for Quick Match.
func _open_play(from: Control) -> void:
	var d := Dialog.open(_root, "", 420, from)
	d.box.add_child(Kit.label("Game mode", 21, Kit.DIM, Kit.semi))
	d.box.add_child(Kit.choice(Array(MapList.MODES), 0, func(_i: int) -> void: pass))
	d.box.add_child(Kit.spacer(2))
	d.box.add_child(Kit.label("Maps", 21, Kit.DIM, Kit.semi))
	var picks := MapPicks.create("quick_off")
	picks.changed.connect(_say_what_to_play)
	d.box.add_child(picks)
	d.closed.connect(func() -> void: Settings.save_file())
	Kit.focus_first(picks)


func _beta_sign() -> Control:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Kit.box(Kit.ACCENT, 6, 10, 3))
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(Kit.label("BETA", 19, Kit.INK, Kit.bold))
	return box


## Something about the progress that the player should know, until they press OK.
func _notice(texts: Array[String]) -> Control:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Kit.box(Color(Kit.FIELD, 0.96), 8, 16, 10, Color(Tokenz.GOLD, 0.7)))
	var ok := Kit.button("OK", func() -> void:
		texts.clear()
		show_home())
	ok.custom_minimum_size.x = 64
	ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for state: String in ["normal", "hover", "pressed"]:
		ok.add_theme_stylebox_override(state, Kit.box(Kit.LINE if state == "normal" else Kit.LINE.lightened(0.12), 6, 14, 8))
	box.add_child(Kit.line_of([Kit.note("\n".join(texts), Kit.TEXT, 20), ok], 14))
	return box


# --- What's new ---------------------------------------------------------------------------------

## The start page button. Opens on the newest version.
func show_news() -> void:
	_news_from = -1
	_open_news(News.all().size() - 1)


## After an update: everything they haven't seen, oldest first.
func show_unseen_news() -> void:
	var from := News.first_unseen()
	if from >= 0 and _page == "home":
		_news_from = from
		_open_news(from)


func _open_news(at: int) -> void:
	var list := News.all()
	if at < 0 or at >= list.size():
		return
	_clear("news")
	_news = at
	var col := Kit.column(14)
	var close := Kit.button("X", close_news)
	close.custom_minimum_size.x = 48
	close.tooltip_text = "Close"
	col.add_child(Kit.line_of([Kit.label("What's new", 38, Kit.TEXT, Kit.bold), Kit.spacer(), close]))
	var entry := list[at]
	col.add_child(Kit.line_of([Kit.label(str(entry.version), 27, Kit.ACCENT, Kit.bold), Kit.label(str(entry.title), 27, Kit.TEXT, Kit.semi)], 12))
	var body := Kit.column(12)
	for text: Variant in entry.news:
		var dot := Kit.label("•", 23, Kit.ACCENT, Kit.bold)
		dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		body.add_child(Kit.line_of([dot, Kit.note(str(text), Kit.TEXT, 23)], 12))
	var text := Kit.scroller(body)
	text.set_meta("reading", true)
	col.add_child(text)
	var back := Kit.button("Previous", _turn_page.bind(-1))
	back.disabled = at == 0
	var last := at == list.size() - 1
	var next := Kit.button("Done" if last else "Next", close_news if last else _turn_page.bind(1), last or _news_from >= 0)
	for b: Button in [back, next]:
		b.custom_minimum_size.x = 120
	var where := "%d of %d" % [at + 1, list.size()]
	if _news_from >= 0 and at >= _news_from and list.size() - _news_from > 1:
		where = "New since you last played: %d of %d" % [at - _news_from + 1, list.size() - _news_from]
	var count := Kit.label(where, 19, Kit.DIM)
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(Kit.line_of([back, count, next]))
	_holder.add_child(col)
	Kit.focus_soon(next, not InputSetup.using_pad)


func _turn_page(by: int) -> void:
	_open_news(_news + by)


func close_news() -> void:
	_news_from = -1
	News.mark_seen()
	show_home()


func show_settings() -> void:
	_clear("settings")
	var page := SettingsPage.new()
	page.finished.connect(func() -> void: show_home())
	_holder.add_child(page)


func show_weapons() -> void:
	_clear("weapons")
	_widen(true)
	var page := WeaponsPage.create(ClassDef.load_all(), GameConst.TEAM_BLUE, int(Settings.num("class_index")))
	page.finished.connect(func() -> void: show_home())
	_holder.add_child(page)


## The logbook needs the whole width of the screen.
func show_stats() -> void:
	_clear("stats")
	_widen(true)
	var page := StatsPage.new()
	page.finished.connect(func() -> void: show_home())
	_holder.add_child(page)


func _widen(on: bool) -> void:
	_backing.color.a = 0.975 if on else 0.93
	_backing.anchor_right = 1.0 if on else 0.0
	_backing.offset_right = 0.0 if on else WIDTH + 144
	_holder.anchor_right = 1.0 if on else 0.0
	_holder.offset_right = 0.0 if on else WIDTH + 96
	if _lights != null:
		_lights.set_look(10.0 if on else 17.0, 0.0 if on or _page == "home" else WIDTH + 144)
	for side: String in ["left", "top", "bottom"]:
		_holder.add_theme_constant_override("margin_" + side, 28 if on else 48)
	_holder.add_theme_constant_override("margin_right", 28 if on else 0)


## Joining and hosting are two sides of one page.
func show_custom() -> void:
	if _hosts:
		show_host()
	else:
		show_join()


func _custom_tabs(on: int) -> Control:
	_hosts = on == 1
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.set_meta("tabs", on)
	for i in 2:
		var b := Kit.button(["Join", "Host"][i], [func() -> void: show_join(), show_host][i])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for state: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, Kit.box(Kit.FIELD_HOVER, 6, 6, 8, Kit.ACCENT) if i == on else Kit.box(Kit.FIELD if state == "normal" else Kit.FIELD_HOVER, 6, 6, 8))
		row.add_child(b)
	return row


func show_host() -> void:
	_clear("host")
	var col := Kit.column(12)
	var go := Kit.button("Start", func() -> void:
		Settings.save_file()
		if int(Settings.num("host_who")) == 0:
			practice.emit()
		else:
			host.emit(false), true)
	go.custom_minimum_size.x = 100
	go.set_meta("start", true)
	col.add_child(_header("Custom Match", go))
	col.add_child(_custom_tabs(1))
	var page := Kit.column(6)
	page.add_child(_name_row())
	page.add_child(Kit.spacer(2))
	page.add_child(Kit.label("Maps", 21))
	var picks := MapPicks.create("host_off")
	picks.changed.connect(func() -> void: _draw_sizes())
	page.add_child(picks)
	page.add_child(Kit.setting_row("Who can join", Kit.choice(["Only me", "Friends", "Anyone"], int(Settings.num("host_who")), func(i: int) -> void: Settings.put("host_who", i)), "Only me: also without internet. Friends: with the game code. Anyone: on the list under Join. Players can find out the host's internet address."))
	page.add_child(Kit.setting_row("Bot skill", Kit.choice(["Easy", "Normal", "Hard"], int(Settings.num("host_bot_skill")), func(i: int) -> void: Settings.put("host_bot_skill", i))))
	var times := [5, 10, 15, 30, 0]
	page.add_child(Kit.setting_row("Minutes per match", Kit.choice(["5", "10", "15", "30", "No limit"], maxi(0, times.find(int(Settings.num("host_minutes")))), func(i: int) -> void: Settings.put("host_minutes", times[i]))))
	_sizes = Kit.column(6)
	_draw_sizes()
	page.add_child(_sizes)
	page.add_child(Kit.spacer(4))
	var port := Kit.text_field(str(int(Settings.num("host_port"))), str(GameConst.DEFAULT_PORT), func(s: String) -> void:
		if s.is_valid_int() and int(s) > 1023 and int(s) < 65536:
			Settings.put("host_port", int(s)), 110)
	port.set_meta("keys", "digits")
	page.add_child(Kit.setting_row("Port", port, "Change only if another program uses it."))
	page.add_child(Kit.spacer(10))
	page.add_child(Kit.note("The game code is in the match menu (%s)." % InputSetup.hint("menu")))
	page.add_child(Kit.spacer(10))
	var only := Kit.button("Run as a server only", func() -> void:
		Settings.save_file()
		host.emit(true))
	page.add_child(Kit.setting_row("Server only", only, "Runs a match without playing on this PC."))
	col.add_child(Kit.scroller(page))
	_holder.add_child(col)
	Kit.focus_soon(go, not InputSetup.using_pad)


## Every map that's on has a size of its own.
func _draw_sizes() -> void:
	Kit.empty(_sizes)
	_goals.clear()
	var on := Settings.maps_on("host_off")
	for map in on:
		if on.size() > 1:
			_sizes.add_child(Kit.spacer(4))
			_sizes.add_child(Kit.label(map.title, 23, Kit.ACCENT, Kit.semi))
		_sizes.add_child(Kit.setting_row("Match size", _per_team(map, "host_team_size", 1)))
		_sizes.add_child(Kit.setting_row("Bots fill up to", _per_team(map, "host_bot_fill", 0), "Players replace bots."))
		_goals[map.id] = HBoxContainer.new()
		_draw_goals(map)
		_sizes.add_child(Kit.setting_row("Kills to win", _goals[map.id]))


## How many kills it takes to win.
func _draw_goals(map: MapList.Entry) -> void:
	Kit.empty(_goals[map.id])
	var key := map.setting("host_score")
	var list := [25, 50, 75, 100, 150, 0] if map.big_goal > 100 else [25, 50, 75, 100, 0]
	_goals[map.id].add_child(Kit.choice(list.map(func(n: int) -> String: return str(n) if n > 0 else "No limit"), maxi(0, list.find(int(Settings.num(key)))), func(i: int) -> void: Settings.put(key, list[i])))


## With more people than usual a match takes more kills, unless somebody has picked a number of their own.
func _follow_size(map: MapList.Entry, change: Callable) -> void:
	var biggest := func() -> int: return maxi(int(Settings.num(map.setting("host_team_size"))), int(Settings.num(map.setting("host_bot_fill"))))
	var key := map.setting("host_score")
	var usual := int(Settings.num(key)) == map.goal_for(biggest.call())
	change.call()
	var now := map.goal_for(biggest.call())
	if usual and int(Settings.num(key)) != now and _page == "host":
		Settings.put(key, now)
		_draw_goals(map)


func _per_team(map: MapList.Entry, setting: String, least: int) -> Control:
	var key := map.setting(setting)
	return Kit.slider(mini(int(Settings.num(key)), map.most), least, map.most, 1,
		func(v: float) -> String: return "%d v %d" % [int(v), int(v)] if v > 0.0 else "No bots",
		func(v: float) -> void: _follow_size(map, func() -> void: Settings.put(key, int(v))))


func show_join(message := "") -> void:
	_clear("join")
	var col := Kit.column(12)
	_join_field = Kit.text_field(Settings.text("join_address"), "Game code, like K7PQ4", func(s: String) -> void: Settings.put("join_address", s.strip_edges()), 300)
	_join_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_join_field.set_meta("keys", "code")
	_join_field.set_meta("title", "Game code or address")
	var go := Kit.button("Join", _join_typed, true)
	go.custom_minimum_size.x = 100
	go.set_meta("start", true)
	_join_field.text_submitted.connect(func(_s: String) -> void: _join_typed())
	col.add_child(_header("Custom Match", go))
	col.add_child(_custom_tabs(0))
	if message != "":
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", Kit.box(Color(Kit.BAD, 0.16), 8, 16, 10, Color(Kit.BAD, 0.7)))
		var inside := Kit.column(8)
		inside.add_child(Kit.note(message, Kit.TEXT, 21))
		var report := Kit.copy_button("Copy connection report", NetLog.report)
		report.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		inside.add_child(report)
		box.add_child(inside)
		col.add_child(box)
	var paste := Kit.button("Paste", func() -> void:
		_join_field.text = DisplayServer.clipboard_get().strip_edges().left(80)
		Settings.put("join_address", _join_field.text))
	var page := Kit.column(8)
	page.add_child(Kit.label("A friend's game code or address", 21, Kit.TEXT, Kit.semi))
	page.add_child(Kit.line_of([_join_field, paste]))
	page.add_child(Kit.spacer(6))
	page.add_child(Kit.label("Open matches", 21, Kit.TEXT, Kit.semi))
	_lan_list = Kit.column(6)
	_lan_list.add_child(Kit.note("Looking..."))
	page.add_child(_lan_list)
	page.add_child(Kit.spacer(6))
	page.add_child(_name_row())
	col.add_child(Kit.scroller(page))
	_holder.add_child(col)
	_browser = MatchBrowser.new()
	add_child(_browser)
	_browser.start(broker)
	if InputSetup.using_pad and _join_field.text == "":
		_join_field.grab_focus.call_deferred()
	else:
		Kit.focus_soon(go, not InputSetup.using_pad)
	_start_lan()


func _join_typed() -> void:
	var text := _join_field.text.strip_edges()
	if text == "":
		_join_field.grab_focus()
		return
	Settings.put("join_address", text)
	Settings.save_file()
	join.emit(text)


## For people who haven't picked a name yet.
func ask_name(go: Callable) -> void:
	_clear("name")
	var col := Kit.column(14)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(Kit.label("Pick a name", 38, Kit.TEXT, Kit.bold))
	col.add_child(Kit.note("Shown to all players. Can be changed in the main menu.", Kit.DIM, 21))
	var field := Kit.text_field("", "Your name", func(_s: String) -> void: pass, 340)
	field.max_length = 18
	field.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	field.add_theme_font_size_override("font_size", 28)
	col.add_child(field)
	var done := func() -> void:
		var typed := Wire.clean_name(field.text) if field.text.strip_edges() != "" else ""
		if typed == "":
			field.grab_focus()
			return
		Settings.put("player_name", typed)
		Settings.save_file()
		go.call()
	field.set_meta("title", "Your name")
	field.text_submitted.connect(func(_s: String) -> void: done.call())
	var ok := Kit.button("Continue", done, true)
	ok.custom_minimum_size.x = 150
	ok.set_meta("start", true)
	col.add_child(Kit.line_of([ok, Kit.button("Skip, stay \"Player\"", go)]))
	_holder.add_child(col)
	field.grab_focus.call_deferred()


## Nobody is in the middle of something here.
func is_idle() -> bool:
	return _page in ["home", "update"] or (_page == "news" and _news_from >= 0)


## Could be taken along into a match right now. Nobody loses what they were changing in the settings.
func may_follow() -> bool:
	return _page in ["home", "host", "join", "news", "stats"]


func on_home() -> bool:
	return _page == "home"


func on_update_page() -> bool:
	return _page == "update"


func show_update(version: String, what := Updater.Get.UPDATE) -> void:
	_clear("update")
	_getting = what
	var col := Kit.column(14)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(Kit.label(["New version: %s", "Beta %s", "Normal version %s"][what] % version, 38, Kit.TEXT, Kit.bold))
	col.add_child(Kit.note("The game updates and restarts. Name, settings and stats are kept.", Kit.DIM, 21))
	_update_bar = ProgressBar.new()
	_update_bar.max_value = 1.0
	_update_bar.step = 0.001
	_update_bar.show_percentage = false
	_update_bar.custom_minimum_size = Vector2(0, 14)
	_update_bar.add_theme_stylebox_override("background", Kit.box(Color(Kit.TEXT, 0.14), 6, 0, 0))
	_update_bar.add_theme_stylebox_override("fill", Kit.box(Kit.ACCENT, 6, 0, 0))
	col.add_child(_update_bar)
	_update_text = Kit.note("Starting the download...", Kit.TEXT, 21)
	col.add_child(_update_text)
	var later := Kit.button("Not now" if what == Updater.Get.UPDATE else "Cancel", func() -> void: stop_update.emit())
	_update_buttons = Kit.line_of([later])
	col.add_child(_update_buttons)
	_holder.add_child(col)
	Kit.focus_soon(later, not InputSetup.using_pad)


## Only a small line, because without internet you can still practice.
func show_no_answer(on: bool) -> void:
	_no_answer = on
	if _page != "home" or _no_answer_row == null:
		return
	_no_answer_row.visible = on
	for gap in _no_answer_gaps:
		gap.visible = not on


func update_progress(part: float, text: String) -> void:
	if _page != "update":
		return
	_update_bar.value = part
	_update_text.text = text
	_update_buttons.visible = part < 0.91 # from there on it only takes a few seconds


func update_failed(why: String) -> void:
	_update_text.text = why
	_update_bar.visible = false
	for c in _update_buttons.get_children():
		c.queue_free()
	_update_buttons.visible = true
	var again := Kit.button("Try again", func() -> void: start_update.emit(_getting), true)
	_update_buttons.add_child(again)
	_update_buttons.add_child(Kit.button("Open the download page", func() -> void: OS.shell_open(Updater.PAGE if _getting != Updater.Get.BETA else About.HOME + "/releases")))
	_update_buttons.add_child(Kit.button("Play this version", func() -> void: stop_update.emit()))
	Kit.focus_soon(again, not InputSetup.using_pad)


func show_connecting(text: String) -> void:
	_clear("connecting")
	var col := Kit.column(14)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	_connect_text = Kit.note(text, Kit.TEXT, 30)
	col.add_child(_connect_text)
	_connect_help = Kit.column(12)
	col.add_child(_connect_help)
	var b := Kit.button("Cancel", func() -> void: cancel_connecting.emit())
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.custom_minimum_size.x = 130
	col.add_child(b)
	_holder.add_child(col)
	Kit.focus_soon(b, not InputSetup.using_pad)


func set_connecting_text(text: String) -> void:
	if _connect_text != null:
		_connect_text.text = text


## The direct way in didn't work: show the code that lets the host open the door.
func show_code(code: String, varies: bool) -> void:
	if _connect_help == null:
		return
	for c in _connect_help.get_children():
		c.queue_free()
	set_connecting_text("The host's router is blocking the connection")
	if code == "":
		_connect_help.add_child(Kit.note("Check that the address is right and the match is still running. Retrying..."))
		return
	_connect_help.add_child(Kit.note("Send this number to the host. The host pastes it in the match menu (Esc) under \"If the code doesn't work\". Keep this window open."))
	var field := Kit.text_field(code, "", func(_s: String) -> void: pass, 240)
	field.editable = false
	field.add_theme_font_size_override("font_size", 28)
	_connect_help.add_child(Kit.line_of([field, Kit.copy_button("Copy it", func() -> String: return code, true)]))
	if varies:
		_connect_help.add_child(Kit.note("Your router is strict, so an address rarely works. Use the host's 5-character game code instead.", Kit.ACCENT))


# --- Server only ------------------------------------------------------------------------------------

func show_server(server: GameServer, stop: Callable) -> void:
	_clear("server")
	var col := Kit.column(12)
	var b := Kit.button("Stop server", stop, true)
	col.add_child(Kit.line_of([Kit.label("Server running", 38, Kit.TEXT, Kit.bold), Kit.spacer(), b]))
	var info := Kit.note("", Kit.TEXT, 22)
	col.add_child(info)
	var log_box := Kit.note("", Kit.DIM, 19)
	col.add_child(Kit.spacer(6))
	col.add_child(log_box)
	_holder.add_child(col)
	var lines: Array[String] = []
	server.log_line.connect(func(t: String) -> void:
		lines.append(t)
		if lines.size() > 9:
			lines.pop_front()
		if is_instance_valid(log_box):
			log_box.text = "\n".join(lines))
	var timer := Timer.new()
	timer.wait_time = 0.5
	timer.autostart = true
	col.add_child(timer)
	timer.timeout.connect(func() -> void:
		var people: Array[String] = []
		for p: GameServer.Player in server.players.values():
			if not p.is_bot:
				people.append("%s (%d ms)" % [p.name, p.ping_ms])
		var home: Array[String] = []
		for ip in IP.get_local_addresses():
			if ip.count(".") == 3 and RouterHelper._is_private(ip) and not ip.begins_with("127.") and not ip.begins_with("169."):
				home.append("%s:%d" % [ip, server.opts.port])
		info.text = "Game code:  %s%s\n\nOr by address. At home:  %s\nFrom the internet:  %s\n%s\n\nPlayers: %s" % [
			server.code, "" if server.listing != null and server.listing.reached() > 0 else "  (home network only so far)",
			" or ".join(home) if not home.is_empty() else "localhost",
			server.join_address() if server.join_address() != "" else "(not found)",
			server.router.status_text() if server.router != null else "",
			", ".join(people) if not people.is_empty() else "nobody yet"])
	Kit.focus_soon(b, not InputSetup.using_pad)


# --- Finding games ----------------------------------------------------------------------------

func _start_lan() -> void:
	_lan_games.clear()
	_lan = PacketPeerUDP.new()
	_lan.set_broadcast_enabled(true)
	if _lan.bind(0, "0.0.0.0") != OK:
		_lan = null
	_lan_timer = 0.0


func _stop_lan() -> void:
	if _lan != null:
		_lan.close()
		_lan = null


func _process(dt: float) -> void:
	if _lan == null or _lan_list == null:
		return
	_lan_timer -= dt
	if _lan_timer <= 0.0:
		_lan_timer = 1.5
		var q := "CSHOOT?".to_ascii_buffer()
		var spots := {"255.255.255.255": true, "127.0.0.1": true}
		for ip in IP.get_local_addresses():
			if ip.count(".") == 3 and not ip.begins_with("127."):
				spots[ip.get_slice(".", 0) + "." + ip.get_slice(".", 1) + "." + ip.get_slice(".", 2) + ".255"] = true
		for ip: String in spots:
			_lan.set_dest_address(ip, GameConst.LAN_PORT)
			_lan.put_packet(q)
		var now := Time.get_ticks_msec()
		for key: String in _lan_games.keys():
			if now - int(_lan_games[key].seen) > 5000:
				_lan_games.erase(key)
		_draw_lan()
	while _lan.get_available_packet_count() > 0:
		var parts := _lan.get_packet().get_string_from_utf8().split("\n")
		var ip := _lan.get_packet_ip()
		if parts.size() >= 4 and parts[0] == "CSHOOT!" and ip != "":
			var key := "%s:%s" % [parts[1], parts[2]]
			var is_new := not _lan_games.has(key)
			# The same game may answer on several addresses; prefer a real one.
			if is_new or String(_lan_games[key].ip).begins_with("127."):
				_lan_games[key] = {"ip": ip, "port": int(parts[2]), "name": Wire.clean_name(parts[1]), "people": int(parts[3]), "seen": 0, "seats": int(parts[7]) if parts.size() > 7 else 0, "game": parts[8] if parts.size() > 8 else "",
					"map": MapList.of(parts[11]).title if parts.size() > 11 and MapList.has(parts[11]) else ""}
			_lan_games[key].people = int(parts[3])
			_lan_games[key].seen = Time.get_ticks_msec()
			if is_new:
				_draw_lan()


## Matches at home first, then those from the internet.
func _draw_lan() -> void:
	var rows: Array[Array] = [] # name, map, people, seats, where to
	var home := {}
	for g: Dictionary in _lan_games.values():
		home[g.game] = true
		rows.append(["%s  (home network)" % g.name, g.map, g.people, g.seats, "%s:%d" % [g.ip, g.port]])
	if _browser != null:
		for l in _browser.games():
			if not home.has(l.game):
				rows.append([l.name, MapList.of(l.map).title, l.people, l.seats, l.code])
	var empty := ""
	if rows.is_empty():
		empty = "Looking..." if _browser == null or not _browser.settled() else ("No open matches right now. This list updates by itself." if _browser.reached() else "No connection to the list. A game code may still work.")
	var signature := str(rows) + empty
	if _lan_list.has_meta("shown") and _lan_list.get_meta("shown") == signature:
		return
	_lan_list.set_meta("shown", signature)
	var on := Kit.focus_place(_lan_list)
	Kit.empty(_lan_list)
	if rows.is_empty():
		_lan_list.add_child(Kit.note(empty))
	for r in rows:
		_lan_list.add_child(_match_row(r))
	if on >= 0:
		Kit.focus_again(_lan_list, on)


func _match_row(r: Array) -> Button:
	var full: bool = r[3] > 0 and r[2] >= r[3]
	var b := Kit.button("", func() -> void:
		Settings.save_file()
		join.emit(r[4]))
	b.tooltip_text = "This match is full" if full else "Join %s" % r[0]
	b.disabled = full
	var name := Kit.label(r[0], 21, Kit.DIM if full else Kit.TEXT, Kit.semi)
	name.clip_text = true
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var map := Kit.label(r[1], 20, Kit.DIM)
	map.custom_minimum_size.x = 100
	var people := Kit.label("%d / %d" % [r[2], r[3]] if not full else "Full", 21, Kit.DIM if full else Kit.ACCENT, Kit.semi)
	people.custom_minimum_size.x = 74
	people.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var line := Kit.line_of([name, map, people], 12)
	for c: Control in [line, name, map, people]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 14
	line.offset_right = -14
	return b


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _page in ["host", "join", "name"]:
			get_viewport().set_input_as_handled()
			show_home()
		elif _page == "news":
			get_viewport().set_input_as_handled()
			close_news()
		elif _page == "connecting":
			get_viewport().set_input_as_handled()
			cancel_connecting.emit()
		elif _page == "update" and _update_buttons.visible:
			get_viewport().set_input_as_handled()
			stop_update.emit()


func _exit_tree() -> void:
	_stop_lan()
