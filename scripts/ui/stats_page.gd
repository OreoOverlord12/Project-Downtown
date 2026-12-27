class_name StatsPage
extends VBoxContainer
## The logbook: how the average player does with each class, who beats whom, and where on the map
## it all happens. Players only show up as codes, never as names.

signal finished

enum Step { READING, ADDING, READY }

const TABS: Array[String] = ["Classes", "Kills", "Weapons", "Heat map", "Players", "Tokenz"]
const HEAT := 3 ## the heat map among them
const MONEY := 5 ## this one isn't about the logbook, but about what this player has earned: see Progress
const SPANS := [["All time", 0], ["Today", 1], ["Last 7 days", 7], ["Last 30 days", 30]]
const WHAT: Array[String] = ["Gun", "Headshot", "Second weapon", "Melee", "Special", "Grenade", "Other"]
const WHAT_COLORS: Array[Color] = [Color("338ced"), Color("e76624"), Color("00a888"), Color("b4457a"), Color("d28e05"), Color("8f78f2"), Color("6b7580")]
const WIN := Color("338ced")
const LOSE := Color("dc4a4b")
const BUSY := 10 ## milliseconds of work per frame, so that the page never freezes

# Where you left it last time
static var _tab := 0
static var _who := LogStats.Who.PEOPLE
static var _against := LogStats.Against.EVERYONE
static var _span := 0
static var _version := ""
static var _code := ""
static var _map := ""
static var _show := HeatMap.Show.TIME
static var _class := -1
static var _floor := 0

var _step := Step.READING
var _files := PackedStringArray()
var _pages: Array[LogPage] = []
var _chosen: Array[LogPage] = [] ## the ones that fit the choices at the top
var _at := 0
var _stats: LogStats
var _heat: HeatMap
var _heat_at := 0
var _heat_grid := PackedFloat32Array()
var _specials := {} ## class name -> what its special is called
var _defs := ClassDef.load_all()

var _summary: Label
var _notice: Label
var _show_file: Button
var _saved_to := ""
var _tab_row := HBoxContainer.new()
var _filters := HFlowContainer.new()
var _holder := MarginContainer.new()
var _scroll: ScrollContainer
var _drawn := -1 ## the tab that shows right now
var _view: HeatView
var _here: Label
var _upstairs: Label


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_summary = Kit.label("", 20, Kit.DIM)
	_summary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var save := Kit.button("Save logbook to a file", _on_save, true)
	var back := Kit.button("Back", func() -> void: finished.emit())
	back.custom_minimum_size.x = 90
	add_child(Kit.line_of([Kit.label("Stats", 34, Kit.TEXT, Kit.bold), _summary, Kit.spacer(), back, save]))
	_notice = Kit.note("", Kit.ACCENT, 19)
	_show_file = Kit.button("Show it", func() -> void: OS.shell_show_in_file_manager(_saved_to))
	var told := Kit.line_of([_notice, _show_file])
	told.visible = false
	add_child(told)
	_tab_row.add_theme_constant_override("separation", 6)
	add_child(_tab_row)
	_filters.add_theme_constant_override("h_separation", 18)
	_filters.add_theme_constant_override("v_separation", 8)
	add_child(_filters)
	_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_holder)
	for d in _defs:
		_specials[d.display_name] = d.ability_name
	_draw_tabs()
	_files = LogBook.files()
	_say_busy()
	back.grab_focus.call_deferred(not InputSetup.using_pad)


func _process(dt: float) -> void:
	_scroll_with_stick(dt)
	var until := Time.get_ticks_msec() + BUSY
	while _step != Step.READY and Time.get_ticks_msec() < until:
		if _step == Step.READING:
			if _at >= _files.size():
				_drop_doubles()
				_draw_filters()
				_choose()
				break
			var page := LogBook.read(_files[_at])
			if page != null:
				_pages.append(page)
		elif _at >= _chosen.size():
			_step = Step.READY
			_draw()
			break
		else:
			_stats.add(_chosen[_at])
		_at += 1
	if _step != Step.READY:
		_say_busy()
	elif _heat != null and _heat_at < _chosen.size():
		while _heat_at < _chosen.size() and Time.get_ticks_msec() < until:
			if _chosen[_heat_at].map_path == _map:
				_heat.add(_chosen[_heat_at], _stats, _who, _code, _against)
			_heat_at += 1
		if _heat_at >= _chosen.size():
			_draw_heat()


## Two copies of the game on one PC can both write down the same match. The longer one counts.
func _drop_doubles() -> void:
	var best: Dictionary[String, LogPage] = {}
	for i in _pages.size():
		var p := _pages[i]
		var key := p.key if p.key != "" else str(i)
		if not best.has(key) or p.seconds > best[key].seconds:
			best[key] = p
	_pages.assign(best.values())


func _say_busy() -> void:
	if _step == Step.READING and _files.size() > 40:
		_summary.text = "Reading the logbook, %d of %d matches" % [_at, _files.size()]


# --- What to look at --------------------------------------------------------------------------


func _draw_tabs() -> void:
	for c in _tab_row.get_children():
		c.queue_free()
	for k in TABS.size():
		var b := Kit.button(TABS[k], func() -> void:
			_tab = k
			_draw_tabs()
			if _step == Step.READY:
				_draw())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if k == _tab:
			for state: String in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(state, Kit.box(Kit.FIELD_HOVER, 6, 10, 8, Kit.ACCENT))
			if InputSetup.using_pad:
				b.grab_focus.call_deferred()
		_tab_row.add_child(b)
	_filters.visible = _tab != MONEY


## One row of choices for everything below it.
func _draw_filters() -> void:
	for c in _filters.get_children():
		c.queue_free()
		_filters.remove_child(c)
	if _pages.is_empty():
		return
	_filter("Whose", Kit.choice(["Real players", "Bots"], _who, func(i: int) -> void:
		_who = i as LogStats.Who
		_draw_filters()
		if InputSetup.using_pad: # that button is a new one now
			(_filters.find_children("*", "Button", true, false)[i] as Button).grab_focus()
		_redraw()))
	_filter("Against", Kit.choice(["Everyone", "Real players", "Bots"], _against, func(i: int) -> void:
		_against = i as LogStats.Against
		_redraw()))
	_filter("When", _list(SPANS.map(func(s: Array) -> String: return s[0]), _span, func(i: int) -> void:
		_span = i
		_choose()))
	var versions: Array = []
	for p in _pages:
		if p.version not in versions:
			versions.push_front(p.version)
	if _version not in versions:
		_version = ""
	if versions.size() > 1:
		_filter("Version", _list(["All"] + versions, versions.find(_version) + 1, func(i: int) -> void:
			_version = versions[i - 1] if i > 0 else ""
			_choose()))
	var maps: Array = []
	for p in _pages:
		if p.map_path not in maps:
			maps.push_front(p.map_path)
	if _map not in maps:
		_map = maps[0]
	if maps.size() > 1:
		_filter("Map", _list(maps.map(_map_title), maps.find(_map), func(i: int) -> void:
			_map = maps[i]
			_choose()))
	if _who == LogStats.Who.PEOPLE:
		var codes: Array = []
		for p in _pages:
			for c in p.codes:
				if c != "" and c not in codes:
					codes.append(c)
		codes.sort()
		if _code not in codes:
			_code = ""
		_filter("Player", _list(["Everyone"] + codes.map(PlayerCode.pretty), codes.find(_code) + 1, func(i: int) -> void:
			_code = codes[i - 1] if i > 0 else ""
			_redraw()))


func _filter(title: String, control: Control) -> void:
	var l := Kit.label(title, 18, Kit.DIM)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_filters.add_child(Kit.line_of([l, control], 8))


static func _list(items: Array, current: int, changed: Callable) -> OptionButton:
	var o := OptionButton.new()
	for i: String in items:
		o.add_item(i)
	o.selected = clampi(current, 0, items.size() - 1)
	o.custom_minimum_size.y = 40
	o.get_popup().max_size.y = 420
	o.item_selected.connect(func(i: int) -> void:
		Sfx.play("ui_click")
		changed.call(i))
	return o


static func _map_title(path: String) -> String:
	var plan := MapPlan.of(path)
	return plan.title if plan != null else path.get_file().trim_suffix(".tscn").capitalize()


## Picks the matches that fit and starts adding them up.
func _choose() -> void:
	var since := 0
	var days := int(SPANS[_span][1])
	if days > 0:
		var now := int(Time.get_unix_time_from_system()) + LogBook.time_zone()
		since = now - now % 86400 - (days - 1) * 86400 - LogBook.time_zone()
	_chosen.clear()
	var names := PackedStringArray()
	for d in _defs:
		names.append(d.display_name)
	for p in _pages:
		if p.when >= since and (_version == "" or p.version == _version) and p.map_path == _map:
			_chosen.append(p)
			for c in p.classes:
				if c not in names:
					names.append(c)
	if _class >= names.size():
		_class = -1
	_stats = LogStats.new(names)
	_heat = null
	_at = 0
	_step = Step.ADDING


func _redraw() -> void:
	_heat = null
	if _step == Step.READY:
		_draw()


# --- The pages --------------------------------------------------------------------------------


func _draw() -> void:
	var place := _scroll.scroll_vertical if _scroll != null and is_instance_valid(_scroll) and _drawn == _tab else 0
	_drawn = _tab
	for c in _holder.get_children():
		c.queue_free()
		_holder.remove_child(c)
	_scroll = null
	_view = null
	_summary.text = ""
	if _tab == MONEY:
		var money := Kit.column(8)
		_tokenz_tab(money)
		_scroll = Kit.scroller(money)
		_scroll.follow_focus = false
		_holder.add_child(_scroll)
		return
	if _pages.is_empty():
		_holder.add_child(_empty("No matches yet.\nEvery match is added when it ends."))
		return
	var n := _stats.people.size()
	_summary.text = "%d %s  ·  %s  ·  %d real %s" % [_stats.matches, "match" if _stats.matches == 1 else "matches", _long_time(_stats.seconds), n, "player" if n == 1 else "players"]
	if _chosen.is_empty():
		_holder.add_child(_empty("No matches in that time."))
		return
	var page := Kit.column(6)
	match _tab:
		0: _classes_tab(page)
		1: _kills_tab(page)
		2: _weapons_tab(page)
		HEAT: _heat_tab(page)
		4: _players_tab(page)
	if _tab == HEAT:
		page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll = Kit.scroller(page)
	_scroll.follow_focus = false
	(_scroll.get_child(0) as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	_holder.add_child(_scroll)
	_scroll.set_deferred("scroll_vertical", place)


func _empty(text: String) -> Control:
	var l := Kit.note(text, Kit.DIM, 24)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return l


func _players() -> Array[LogStats.Player]:
	return _stats.chosen(_who, _code)


func _whose() -> String:
	if _who == LogStats.Who.BOTS:
		return "All bots together."
	if _code != "":
		return "Only player %s." % PlayerCode.pretty(_code)
	return "Average per player."


func _classes_tab(page: Control) -> void:
	page.add_child(_title("The average player" if _who == LogStats.Who.PEOPLE and _code == "" else ("Bots" if _who == LogStats.Who.BOTS else "Player %s" % PlayerCode.pretty(_code)), _whose()))
	var rows: Array[Array] = []
	var players := _players()
	for c in range(-1, _stats.classes.size()):
		var r := _stats.row(players, _against, c)
		rows.append(["All classes" if c < 0 else _stats.classes[c], _two(r.kd_people), _two(r.kd_bots), _two(r.per_minute), _clock(r.life),
			str(r.spawns), _percent(r.picked) if c >= 0 else "", _percent(r.heads), _percent(r.wins)])
	page.add_child(_table([["", ""],
		["K/D, players", "Kills per death against real players"],
		["K/D, bots", "Kills per death against bots"],
		["Kills/min", "While alive"],
		["Time alive", "Average time from spawn to death"],
		["Spawns", "All players together"],
		["Picked", "Share of all spawns"],
		["Headshots", "Share of gun kills"],
		["Wins", "Finished matches with this as the most played class"]], rows, 0))
	page.add_child(Kit.spacer(6))
	page.add_child(_title("Specials", "Use and kills per use."))
	rows = []
	for c in _stats.classes.size():
		var r := _stats.row(players, _against, c)
		rows.append([_stats.classes[c], _left(String(_specials.get(_stats.classes[c], ""))), "every %s" % _clock(r.use_every) if not is_nan(r.use_every) else "-", _two(r.per_use)])
	page.add_child(_table([["", ""], ["", ""], ["Used", "Only time alive"], ["Kills per use", ""]], rows, -1, [1.0, 1.0, 1.0, 1.0], true))


func _kills_tab(page: Control) -> void:
	var players := _players()
	var both := HFlowContainer.new()
	both.add_theme_constant_override("h_separation", 34)
	both.add_theme_constant_override("v_separation", 14)
	# Who beats whom
	var left := Kit.column(6)
	left.custom_minimum_size.x = 500
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(_title("Who beats who", "Win rate of the class on the left."))
	var grid := GridContainer.new()
	grid.columns = _stats.classes.size() + 1
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	grid.add_child(Kit.label(""))
	for c in _stats.classes:
		var l := Kit.label("against " + c, 18, Kit.DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(l)
	for a in _stats.classes.size():
		var l := Kit.label(_stats.classes[a], 21, Kit.TEXT, Kit.semi)
		l.custom_minimum_size.x = 76
		grid.add_child(l)
		for b in _stats.classes.size():
			grid.add_child(_duel(_stats.duel(players, _against, a, b), a == b and _who == LogStats.Who.PEOPLE and _against == LogStats.Against.PEOPLE and _code == "" \
				or a == b and _who == LogStats.Who.BOTS and _against == LogStats.Against.BOTS))
	left.add_child(grid)
	both.add_child(left)
	# How far away
	var right := Kit.column(6)
	right.custom_minimum_size.x = 440
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(_title("Kill distance", "Guns only. Close is under %d meters, far is over %d." % [int(LogStats.CLOSE), int(LogStats.FAR)]))
	var rows: Array[Array] = []
	for c in _stats.classes.size():
		var r := _stats.row(players, _against, c)
		rows.append([_stats.classes[c], "%.0f m" % r.distance if not is_nan(r.distance) else "-", _percent(r.reach[0]), _percent(r.reach[1]), _percent(r.reach[2])])
	right.add_child(_table([["", ""], ["Average", ""], ["Close", ""], ["Medium", ""], ["Far", ""]], rows))
	both.add_child(right)
	page.add_child(both)
	page.add_child(Kit.spacer(4))
	page.add_child(_title("What got the kill", "The special is the RC car, Dash, a decoy, Hellfire or fire. " + _whose()))
	rows = []
	for c in _stats.classes.size():
		var r := _stats.row(players, _against, c)
		var line: Array = [_stats.classes[c]]
		for k in WHAT.size():
			line.append(_percent(r.what[k]))
		line.append(SplitBar.new(r.what, WHAT_COLORS))
		rows.append(line)
	var heads := [["", ""]]
	for k in WHAT.size():
		heads.append([WHAT[k], "", WHAT_COLORS[k]])
	heads.append(["", ""])
	page.add_child(_table(heads, rows, -1, [0.9, 1.0, 1.0, 1.25, 1.0, 1.0, 1.0, 1.0, 3.0]))


## One field of "who beats who": blue when they win more, red when they lose more, gray when even.
func _duel(f: Vector2i, mirror: bool) -> Control:
	var n := f.x + f.y
	var share := float(f.x) / maxi(n, 1)
	var c := Kit.FIELD
	if n > 0 and not mirror:
		var lean := clampf((share - 0.5) * 2.6, -1.0, 1.0) * clampf(n / 8.0, 0.35, 1.0)
		c = Kit.FIELD.lerp(WIN if lean > 0.0 else LOSE, absf(lean) * 0.72)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(c, 5, 6, 3))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(88, 46)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	var col := Kit.column(-4)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	var big := Kit.label("-" if n == 0 else ("even" if mirror else "%d%%" % roundi(share * 100.0)), 22, Kit.TEXT if n > 0 and not mirror else Kit.DIM, Kit.semi)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(big)
	if n > 0 and not mirror:
		var small := Kit.label("%d of %d" % [f.x, n], 15, Color(Kit.TEXT, 0.78))
		small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(small)
	p.add_child(col)
	return p


## Every gun on its own. Here all players are added up, because many of them never pick some guns.
func _weapons_tab(page: Control) -> void:
	var players := _players()
	var heads := [["", ""], ["", ""], ["Picked", "Share of the spawns of the class"], ["Kills/min", "Kills with this gun, per minute alive with it"], ["Headshots", "Share of its kills"], ["Distance", "Average"], ["Kills", ""]]
	var shares: Array[float] = [0.8, 1.6, 1.0, 1.0, 1.0, 1.0, 1.0]
	page.add_child(_title("Main weapons", "All players together. Up to version 0.6.1, every class had only its first gun."))
	var rows: Array[Array] = []
	var others: Array[Dictionary] = [{}, {}, {}] ## for the second and the melee slot: weapon -> tally
	var spawns := {} ## weapon -> spawns of everybody who could pick it
	for c in _defs.size():
		var d := _defs[c]
		var all := 0
		for p in players:
			all += p.by_class[c].spawns
		for k in d.primaries.size():
			rows.append([d.display_name if k == 0 else "", _gun_name(d.primaries[k])] + _gun_cells(_stats.gun(players, c, k), all))
		for slot: int in [1, 2]:
			var list := d.secondaries if slot == 1 else d.melees
			for k in list.size():
				if not others[slot].has(list[k]):
					others[slot][list[k]] = LogStats.Gun.new()
				(others[slot][list[k]] as LogStats.Gun).add(_stats.gun(players, c, LogStats.GUNS * slot + k))
				spawns[list[k]] = int(spawns.get(list[k], 0)) + all
	page.add_child(_table(heads, rows, -1, shares))
	for slot: int in [1, 2]:
		page.add_child(Kit.spacer(6))
		page.add_child(_title("Second weapons", "The same for every class. Only Carl can take the %s." % _only_carls()) if slot == 1 else _title("Melee weapons", "The same for every class. Up to version 0.8.0 there was only the bat, as a second weapon."))
		rows = []
		for g: WeaponDef in others[slot]:
			rows.append(["", _gun_name(g)] + _gun_cells(others[slot][g], spawns[g]))
		page.add_child(_table(heads, rows, -1, shares))


## "Oozi", and smaller next to it what that is.
func _gun_name(g: WeaponDef) -> Control:
	var line := Kit.line_of([Kit.label(g.display_name, 21, Kit.TEXT, Kit.semi), Kit.label(g.type_name if g.type_name != "Melee weapon" else "", 17, Kit.DIM)], 8)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return line


## The second weapon that nobody else has.
func _only_carls() -> String:
	for g in _defs[-1].secondaries:
		if g not in _defs[0].secondaries:
			return g.display_name
	return ""


func _gun_cells(g: LogStats.Gun, all: int) -> Array:
	var kills := LogStats._sum(g.kills, _against)
	var minutes := g.ticks * GameConst.DT / 60.0
	return [_percent(float(g.spawns) / all if all > 0 else NAN), _two(kills / minutes if minutes > 0.05 else NAN), _percent(float(LogStats._sum(g.heads, _against)) / kills if kills > 0 else NAN),
		"%.0f m" % (LogStats._sum_f(g.meters, _against) / kills) if kills > 0 else "-", str(kills)]


# --- The heat map -------------------------------------------------------------------------------


func _heat_tab(page: Control) -> void:
	var plan := MapPlan.of(_map)
	if plan == null:
		page.add_child(_empty("No picture of this map."))
		return
	_floor = clampi(_floor, 0, plan.floor_names.size() - 1)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 22)
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := Kit.column(8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 2.3
	left.add_child(Kit.choice(Array(plan.floor_names), _floor, func(i: int) -> void:
		_floor = i
		_draw_heat()))
	_view = HeatView.new()
	_view.custom_minimum_size = Vector2(420, 300)
	_view.pointed.connect(_point_at)
	left.add_child(_view)
	_here = Kit.label("", 19, Kit.DIM)
	left.add_child(_here)
	line.add_child(left)
	var right := Kit.column(8)
	right.custom_minimum_size.x = 250
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(Kit.label("Show", 18, Kit.DIM))
	right.add_child(_buttons(["Time spent", "Paths they take", "Kills made", "Deaths"], _show, func(i: int) -> void:
		_show = i as HeatMap.Show
		_draw_heat()))
	right.add_child(Kit.label("Class", 18, Kit.DIM))
	right.add_child(_buttons(["All classes"] + Array(_stats.classes), _class + 1, func(i: int) -> void:
		_class = i - 1
		_draw_heat()))
	right.add_child(_legend())
	_upstairs = Kit.note("", Kit.TEXT, 19)
	right.add_child(_upstairs)
	line.add_child(right)
	page.add_child(line)
	if _heat == null:
		_heat = HeatMap.new(plan, _stats.classes.size())
		_heat_at = 0
	_draw_heat()


## Buttons under each other, or two in a row, with the chosen one lit up.
func _buttons(names: Array, current: int, changed: Callable) -> Control:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	var all: Array[Button] = []
	var light := func(on: int) -> void:
		for i in all.size():
			var c := Color(Kit.ACCENT, 0.9) if i == on else Kit.FIELD
			for state: String in ["normal", "pressed", "hover"]:
				all[i].add_theme_stylebox_override(state, Kit.box(c.lightened(0.1) if state == "hover" else c, 6, 10, 6))
			for state: String in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color"]:
				all[i].add_theme_color_override(state, Kit.INK if i == on else Kit.TEXT)
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.custom_minimum_size = Vector2(122, 40)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			light.call(i)
			Sfx.play("ui_click")
			changed.call(i))
		all.append(b)
		g.add_child(b)
	light.call(current)
	return g


func _legend() -> Control:
	var bar := TextureRect.new()
	var img := Image.create(64, 1, false, Image.FORMAT_R8)
	for x in 64:
		img.set_pixel(x, 0, Color(x / 63.0, 0, 0))
	bar.texture = ImageTexture.create_from_image(img)
	bar.material = HeatView.paint()
	bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bar.stretch_mode = TextureRect.STRETCH_SCALE
	bar.custom_minimum_size = Vector2(80, 10)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return Kit.line_of([Kit.label("Less", 18, Kit.DIM), bar, Kit.label("More", 18, Kit.DIM)], 8)


func _draw_heat() -> void:
	if _view == null or _heat == null:
		return
	var plan := _heat.plan
	_view.show_floor(load(plan.picture_paths[_floor]) as Texture2D if _floor < plan.picture_paths.size() else null, plan.area)
	if _heat_at < _chosen.size():
		_view.show_heat(null)
		_here.text = "Adding up %d matches..." % _chosen.size()
		_upstairs.text = ""
		return
	_heat_grid = _heat.grid(_show, _class, _floor)
	_view.show_heat(_heat.image(_heat_grid, 0.55 if _show <= HeatMap.Show.PATHS else 0.9))
	_point_at(Vector2.INF)
	_upstairs.text = ""
	if plan.floor_names.size() > 1:
		var lines: Array[String] = ["%s, part of the time:" % plan.floor_names[1]]
		for c in _stats.classes.size():
			var here := _heat.sum(HeatMap.Show.TIME, c, 1)
			var all := here
			for f in plan.floor_names.size():
				if f != 1:
					all += _heat.sum(HeatMap.Show.TIME, c, f)
			lines.append("%s  %s" % [_stats.classes[c], _percent(here / all) if all > 0.0 else "-"])
		_upstairs.text = lines[0] + "\n" + "     ".join(lines.slice(1))


## The line under the map: what happened where the mouse is.
func _point_at(spot: Vector2) -> void:
	if _here == null or _heat == null or _heat_at < _chosen.size():
		return
	var all := 0.0
	for f in _heat.floors():
		all += _heat.sum(_show, _class, f)
	if all <= 0.0:
		_here.text = "Nothing to show for this choice."
		return
	if spot == Vector2.INF:
		_here.text = ["Point at a spot: share of time spent there.", "Point at a spot: times walked through.",
			"Position of the shooter. Guns only. Point at a spot to count.", "Position of the victim. Point at a spot to count."][_show]
		return
	var n := _heat.around(_heat_grid, spot.x, spot.y, HeatView.REACH)
	match _show:
		HeatMap.Show.TIME: _here.text = "%.1f%% of the time within %d m." % [100.0 * n / all, int(HeatView.REACH)]
		HeatMap.Show.PATHS: _here.text = "Walked through about %d times." % roundi(_heat.around(_heat_grid, spot.x, spot.y, 0.9) / 3.2)
		HeatMap.Show.KILLS: _here.text = "%d of %d kills within %d m." % [roundi(n), roundi(all), int(HeatView.REACH)]
		HeatMap.Show.DEATHS: _here.text = "%d of %d deaths within %d m." % [roundi(n), roundi(all), int(HeatView.REACH)]


# --- Players ----------------------------------------------------------------------------------------


func _players_tab(page: Control) -> void:
	page.add_child(_title("Players", "Every player has a random code that doesn't depend on the name. Click a code to filter."))
	var list := _stats.people.values()
	list.sort_custom(func(a: LogStats.Player, b: LogStats.Player) -> bool: return a.matches > b.matches)
	var rows: Array[Array] = []
	for p: LogStats.Player in list:
		var r := _stats.row([p], LogStats.Against.EVERYONE, -1)
		var f := _stats.favorite(p)
		var pick := Kit.button(PlayerCode.pretty(p.code), func() -> void:
			_who = LogStats.Who.PEOPLE
			_code = p.code
			_tab = 0
			_draw_tabs()
			_draw_filters()
			_redraw())
		pick.custom_minimum_size.y = 34
		pick.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		rows.append([pick, str(p.matches), _long_time(_stats.total(p).ticks * GameConst.DT), _stats.classes[f] if f >= 0 else "-", _two(r.kd_people), _two(r.kd_bots), _two(r.per_minute), _percent(r.wins)])
	if rows.is_empty():
		page.add_child(Kit.note("No real players."))
		return
	page.add_child(_table([["Code", ""], ["Matches", ""], ["Time played", "Time alive"], ["Plays most", ""], ["K/D, players", ""], ["K/D, bots", ""], ["Kills/min", "While alive"], ["Wins", ""]], rows))


# --- Tokenz -----------------------------------------------------------------------------------------


## Only about this player on this PC, so the choices at the top don't matter here.
func _tokenz_tab(page: Control) -> void:
	var d := Progress.data
	var both := HFlowContainer.new()
	both.add_theme_constant_override("h_separation", 40)
	both.add_theme_constant_override("v_separation", 14)
	var left := Kit.column(2)
	left.custom_minimum_size.x = 380
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(Kit.line_of([Tokenz.icon(48), Kit.label(Tokenz.text(Progress.balance()), 36, Kit.TEXT, Kit.bold)], 12))
	left.add_child(Kit.spacer(4))
	for fact: Array in [
			["Earned so far", Tokenz.text(d.earned)],
			["Spent", Tokenz.text(d.spent)],
			["Finished matches", Tokenz.number(d.matches)],
			["Average for a finished match", Tokenz.text(roundi(float(d.matches_paid) / d.matches)) if d.matches > 0 else "-"],
			["Best match", Tokenz.text(d.best) if d.best > 0 else "-"],
			["Time played in matches", _long_time(d.seconds)],
			["Weapons bought", str(Progress.count_bought(Catalog.Kind.WEAPON))],
			["Grenades bought", str(Progress.count_bought(Catalog.Kind.GRENADE))],
			["Sights bought", str(Progress.count_bought(Catalog.Kind.SIGHT))],
			["Camos bought", str(Progress.count_bought(Catalog.Kind.CAMO))],
			["Weapon skins bought", str(Progress.count_bought(Catalog.Kind.SKIN))]]:
		left.add_child(Kit.line_of([Kit.label(fact[0], 21, Kit.DIM), Kit.spacer(), Kit.label(fact[1], 21, Kit.TEXT, Kit.semi)], 10))
	both.add_child(left)
	var right := Kit.column(5)
	right.custom_minimum_size.x = 520
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.5
	right.add_child(Kit.line_of([Kit.label("Unlocked", 25, Kit.ACCENT, Kit.bold), Kit.spacer(), Kit.label("%d of %d  ·  %s" % [Progress.count_owned(), Catalog.all().size(), _percent(Progress.completion())], 21, Kit.TEXT, Kit.semi)]))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.001
	bar.value = Progress.completion()
	bar.custom_minimum_size.y = 10
	bar.add_theme_stylebox_override("background", Kit.box(Color(0.20, 0.24, 0.30), 5, 0, 0))
	bar.add_theme_stylebox_override("fill", Kit.box(Tokenz.GOLD, 5, 0, 0))
	right.add_child(bar)
	for kind: Catalog.Kind in [Catalog.Kind.WEAPON, Catalog.Kind.GRENADE, Catalog.Kind.SIGHT]:
		right.add_child(Kit.label({Catalog.Kind.WEAPON: "Weapons", Catalog.Kind.GRENADE: "Grenades", Catalog.Kind.SIGHT: "Sights"}[kind], 19, Kit.DIM))
		var all := HFlowContainer.new()
		all.add_theme_constant_override("h_separation", 6)
		all.add_theme_constant_override("v_separation", 6)
		for i in Catalog.all():
			if i.kind == kind:
				all.add_child(_unlock_tag(i))
		right.add_child(all)
	# There are too many camos and skins to list every one, so only the ones they have show.
	for kind: Catalog.Kind in [Catalog.Kind.CAMO, Catalog.Kind.SKIN]:
		var mine := Catalog.all().filter(func(i: Catalog.Item) -> bool: return i.kind == kind and Progress.owns(i.id))
		right.add_child(Kit.label("%s  ·  %d of %d" % ["Camos" if kind == Catalog.Kind.CAMO else "Weapon skins", mine.size(), Catalog.count(kind)], 19, Kit.DIM))
		if mine.is_empty():
			right.add_child(Kit.note("None yet. They're on the Weapons page.", Kit.DIM, 17))
			continue
		var all := HFlowContainer.new()
		all.add_theme_constant_override("h_separation", 6)
		all.add_theme_constant_override("v_separation", 6)
		for i: Catalog.Item in mine:
			all.add_child(_unlock_tag(i, "%s: %s" % [_made_for(i), i.title]))
		right.add_child(all)
	both.add_child(right)
	page.add_child(both)
	page.add_child(Kit.spacer(4))
	page.add_child(_title("By character", "Kills, assists and damage count for the character that made them, the rest by time."))
	var rows: Array[Array] = []
	for c in _defs:
		var one: Dictionary = d.by_class.get(c.body, {"earned": 0, "seconds": 0})
		rows.append([c.display_name, Tokenz.text(one.earned), _long_time(one.seconds), Tokenz.text(roundi(one.earned * 60.0 / one.seconds)) if one.seconds >= 60 else "-"])
	page.add_child(_table([["", ""], ["Earned", ""], ["Time played", ""], ["Per minute", ""]], rows, -1, [1.0, 1.0, 1.0, 1.0], true))


## The character a camo is for, or the gun a skin is for.
func _made_for(i: Catalog.Item) -> String:
	for d in _defs:
		if i.kind == Catalog.Kind.CAMO and d.body == i.guns[0]:
			return d.display_name
		for g: WeaponDef in d.primaries + d.secondaries + d.melees:
			if i.kind == Catalog.Kind.SKIN and g.model == i.guns[0]:
				return g.display_name
	return i.guns[0]


func _unlock_tag(i: Catalog.Item, title := "") -> Control:
	var has := Progress.owns(i.id)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(Color(Kit.FIELD_HOVER, 0.9) if has else Color(Kit.FIELD, 0.35), 5, 10, 4, Color(Tokenz.GOLD, 0.5) if has else Color(Kit.LINE, 0.8)))
	p.tooltip_text = i.text if i.what == "" else "%s. %s" % [i.what, i.text]
	var line: Array = [Kit.tick(15, Tokenz.GOLD) if has else Kit.lock(15, Color(Kit.DIM, 0.8)), Kit.label(title if title != "" else i.title, 19, Kit.TEXT if has else Kit.DIM, Kit.semi)]
	if not has:
		line.append(Kit.label(Tokenz.number(i.price), 18, Color(Kit.DIM, 0.85)))
	p.add_child(Kit.line_of(line, 7))
	return p


# --- Building blocks ---------------------------------------------------------------------------------


func _title(text: String, hint: String) -> Control:
	var h := Kit.label(text, 25, Kit.ACCENT, Kit.bold)
	if hint == "":
		return h
	var n := Kit.note(hint, Kit.DIM, 18)
	n.size_flags_vertical = Control.SIZE_SHRINK_END
	return Kit.line_of([h, n], 14)


## Heads are [text, explanation, color of the dot in front]. Cells are text or controls. "strong"
## is a row to set apart. All columns line up because every row shares its width the same way.
func _table(heads: Array, rows: Array[Array], strong := -1, shares: Array[float] = [], narrow := false) -> Control:
	var col := Kit.column(0)
	if narrow:
		col.custom_minimum_size.x = 420
	var add_row := func(cells: Array, head: bool, lit: bool) -> void:
		var p := PanelContainer.new()
		var box := Kit.box(Color(1, 1, 1, 0.055) if lit else Color.TRANSPARENT, 0, 8, 3 if head else 5)
		if not lit and not head:
			box.border_color = Color(Kit.LINE, 0.55)
			box.border_width_top = 1
		p.add_theme_stylebox_override("panel", box)
		p.mouse_filter = Control.MOUSE_FILTER_PASS
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.custom_minimum_size.y = 26
		for i in cells.size():
			var text: Variant = cells[i][0] if head else cells[i]
			var c: Control
			if text is Control:
				c = text
			else:
				var l := Kit.label(String(text), 18 if head else 21, Kit.DIM if head else Kit.TEXT, Kit.medium if head else Kit.semi)
				l.clip_text = true
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
				c = l
				if head and String(cells[i][1]) != "":
					l.tooltip_text = cells[i][1]
					l.mouse_filter = Control.MOUSE_FILTER_PASS
				if head and cells[i].size() > 2:
					# The dot is what connects this column with the bar.
					l.size_flags_horizontal = Control.SIZE_SHRINK_END
					l.clip_text = false
					var dot := Panel.new()
					dot.add_theme_stylebox_override("panel", Kit.box(cells[i][2], 5, 0, 0))
					dot.custom_minimum_size = Vector2(10, 10)
					dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
					var pair := Kit.line_of([Kit.spacer(), dot, l], 6)
					c = pair
			var cell := MarginContainer.new()
			cell.custom_minimum_size.x = 40
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.size_flags_stretch_ratio = shares[i] if i < shares.size() else 1.0
			cell.mouse_filter = Control.MOUSE_FILTER_PASS
			cell.clip_contents = false
			cell.add_child(c)
			h.add_child(cell)
		p.add_child(h)
		col.add_child(p)
	add_row.call(heads, true, false)
	for i in rows.size():
		add_row.call(rows[i], false, i == strong)
	if narrow:
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_stretch_ratio = 2.0
		var rest := Control.new()
		rest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return Kit.line_of([col, rest], 0)
	return col


static func _left(text: String) -> Label:
	var l := Kit.label(text, 21, Kit.TEXT, Kit.semi)
	l.clip_text = true
	return l


static func _two(v: float) -> String:
	return "-" if is_nan(v) else "%.2f" % v


static func _percent(v: float) -> String:
	return "-" if is_nan(v) else "%d%%" % roundi(v * 100.0)


static func _clock(seconds: float) -> String:
	if is_nan(seconds):
		return "-"
	return "%d s" % roundi(seconds) if seconds < 99.5 else "%d:%02d" % [roundi(seconds) / 60, roundi(seconds) % 60]


static func _long_time(seconds: float) -> String:
	var minutes := roundi(seconds / 60.0)
	return "%d min" % minutes if minutes < 60 else "%d h %02d min" % [minutes / 60, minutes % 60]


func _on_save() -> void:
	_saved_to = LogBook.export()
	_notice.text = "Saved as %s in this folder: %s" % [_saved_to.get_file(), _saved_to.get_base_dir()] if _saved_to != "" else "Saving failed. Check the disk space."
	_show_file.visible = _saved_to != ""
	(_notice.get_parent() as Control).visible = true


## On a controller the right stick scrolls, like the mouse wheel.
func _scroll_with_stick(dt: float) -> void:
	if _scroll == null or not is_instance_valid(_scroll) or not InputMap.has_action("look_up"):
		return
	var push := Input.get_action_strength("look_down") - Input.get_action_strength("look_up")
	if absf(push) > 0.2:
		_scroll.scroll_vertical += roundi(push * 900.0 * dt)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		finished.emit()
