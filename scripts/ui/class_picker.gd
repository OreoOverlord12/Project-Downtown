class_name ClassPicker
extends Control
## The screen before every start: the classes at the top, the map with the own spawns below, and what the picked
## class has on the right. Works with the mouse, the number keys, or a controller.
## Picking a class or a spawn only selects it; the Deploy button puts you in the match. Without a spawn picked
## the server takes the safest one.
##
## Before the first finished match there's only Jim. The others are there to look at, see Progress.

signal deployed(index: int)
signal cancelled
signal look_changed ## or the guns, or what is on them

const CARD := Vector2(200, 100)
const SIDE := 398.0 ## how wide the right side is

var client: GameClient ## for the map, before this gets added

var _defs: Array[ClassDef]
var _team := 0
var _current := 0
var _look := 0 ## the player's own look, the same one the others see
var _first := false ## not in the match yet
var _deploy: Button
var _info: Button
var _hint: Label
var _how := ""
var _for_pad := false ## whether that is about a controller
var _seconds := -1 ## until we could be back, while dead
var _map: MapSheet
var _spawns: OptionButton
var _facts: Dictionary[String, Label] = {} ## about the picked class, on the right
var _bars: Dictionary[String, ProgressBar] = {}
var _row: HBoxContainer
var _models: Array[CharacterModel] = []
var _cards: Array[Button] = []
var _gun_names: Array[Label] = []
var _gun_types: Array[Label] = []
var _views: Array[SubViewport] = []
var _pose := CharacterModel.Pose.new()
var _center := Control.new()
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
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_center)
	var room := MarginContainer.new()
	room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		room.add_theme_constant_override("margin_" + side, 22 if side in ["left", "right"] else 16)
	_center.add_child(room)
	var col := Kit.column(12)
	room.add_child(col)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 14)
	_row.set_meta("tabs", _current)
	_row.set_meta("tabs_only", true)
	col.add_child(_row)
	for i in _defs.size():
		_row.add_child(_card(i))
	if not _locks.is_empty():
		_locked_note = Kit.line_of([Kit.lock(22, Kit.ACCENT), Kit.label("Complete your first match to unlock all characters.", 23, Kit.ACCENT, Kit.semi)], 10)
		(_locked_note as HBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_child(_locked_note)
		Progress.characters_unlocked.connect(_unlock_all)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	body.add_child(_map_side())
	body.add_child(_class_side())
	_hint = Kit.label("", 20, Kit.DIM)
	_explain()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_hint)
	Kit.keep_inside(_center, room)
	_current = Progress.class_or_first(_defs, clampi(_current, 0, _cards.size() - 1))
	_select(_current)
	_pick_spawn(client.spawn_pick if client != null else 0)
	if InputSetup.using_pad:
		_cards[_current].grab_focus.call_deferred()
	else:
		_deploy.grab_focus.call_deferred(true)


func _map_side() -> Control:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", Kit.box(Color(0.04, 0.055, 0.075, 0.96), 8, 3, 3, Kit.LINE))
	_map = MapSheet.new()
	_map.client = client
	_map.with_spawns = true
	_map.custom_minimum_size = Vector2(560, 380)
	_map.spawn_clicked.connect(func(which: int) -> void:
		Sfx.play("ui_click")
		_pick_spawn(which))
	frame.add_child(_map)
	return frame


func _class_side() -> Control:
	var side := Kit.column(10)
	side.custom_minimum_size.x = SIDE
	side.size_flags_horizontal = Control.SIZE_FILL
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Kit.box(Color(Kit.PANEL, 0.96), 8, 18, 14, Kit.LINE))
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(panel)
	var facts := Kit.column(5)
	panel.add_child(facts)
	_info = Kit.button("Info", func() -> void: _open_info(_current))
	var weapons := Kit.button("Weapons", _open_weapons)
	_facts.name = Kit.label("", 32, Kit.TEXT, Kit.bold)
	facts.add_child(Kit.line_of([_facts.name, Kit.spacer(), _info, weapons], 8))
	facts.add_child(_meter("Health"))
	facts.add_child(_meter("Speed"))
	facts.add_child(Kit.spacer(2))
	for what: String in ["Primary", "Secondary", "Melee", "Grenade", "Special"]:
		var title := Kit.label(what, 20, Kit.DIM)
		title.custom_minimum_size.x = 88
		_facts[what] = Kit.label("", 21, Kit.TEXT, Kit.semi)
		_facts[what + " type"] = Kit.label("", 19, Kit.DIM)
		facts.add_child(Kit.line_of([title, _facts[what], _facts[what + " type"]], 10))
	_facts.about = Kit.note("", Kit.DIM, 18)
	facts.add_child(_facts.about)
	side.add_child(Kit.label("Spawn", 20, Kit.DIM, Kit.semi))
	_spawns = OptionButton.new()
	_spawns.custom_minimum_size.y = 44
	_spawns.add_item("Auto (safest)", 0)
	if client != null:
		for h in client.spawns_of(_team):
			_spawns.add_item(h.title, h.which)
	_spawns.item_selected.connect(func(i: int) -> void:
		Sfx.play("ui_click")
		_pick_spawn(_spawns.get_item_id(i)))
	side.add_child(_spawns)
	_deploy = Kit.button("Deploy", _go, true)
	_deploy.custom_minimum_size.y = 84
	_deploy.add_theme_font_size_override("font_size", 36)
	side.add_child(_deploy)
	return side


## 0: the server picks. It counts from the next Deploy on, and stays for every life after that.
func _pick_spawn(which: int) -> void:
	_map.picked = which
	_spawns.select(maxi(_spawns.get_item_index(which), 0))


## The match that unlocks them can end while this is open.
func _unlock_all() -> void:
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
	_row.set_meta("tabs", i)
	_show_facts()


func _show_facts() -> void:
	var d := _defs[_current]
	var kit := MyGear.outfit(_defs, _current)
	_facts.name.text = d.display_name
	_bars.Health.value = clampf(d.health / 220.0, 0.04, 1.0)
	_facts.Health.text = str(d.health)
	_bars.Speed.value = clampf((d.sprint_speed - 4.4) / 5.1, 0.04, 1.0)
	_facts.Speed.text = "%.1f" % d.sprint_speed
	for pair: Array in [["Primary", kit.primary], ["Secondary", kit.secondary], ["Melee", kit.melee]]:
		var g := pair[1] as WeaponDef
		_facts[pair[0]].text = g.display_name if g != null else "-"
		_facts[pair[0] + " type"].text = g.type_name if g != null and pair[0] != "Melee" else ""
	_facts.Grenade.text = kit.grenade.display_name if kit.grenade != null else "-"
	_facts.Special.text = d.ability_name
	_facts.about.text = d.ability_text


func _name_button() -> void:
	_deploy.text = "Deploy" + ("  (%d)" % _seconds if _seconds > 0 else "")


## What the buttons do. Changes with what the player is using.
func _explain() -> void:
	_for_pad = InputSetup.using_pad
	_how = "1-5: class. Click a spawn or pick it from the list. Enter: deploy." if not _for_pad else "LB/RB: class. X: deploy. Y: weapons. Spawn: in the list."
	_how += " %s opens this again." % InputSetup.hint("pick_class") if _first else " Changes at once in your base, otherwise on respawn."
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
	if client != null:
		client.spawn_pick = _map.picked
	deployed.emit(_current)


func _card(i: int) -> Control:
	var d := _defs[i]
	var b := Button.new()
	b.custom_minimum_size = CARD
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_contents = true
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

	var m := HBoxContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
	m.offset_right = -9
	m.add_theme_constant_override("separation", 6)
	b.add_child(m)
	m.add_child(_portrait(i))
	var v := Kit.column(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_child(v)
	v.add_child(Kit.line_of([Kit.label(d.display_name, 26, Kit.TEXT, Kit.bold), Kit.spacer(), Kit.label(str(i + 1), 21, Kit.DIM, Kit.semi)]))
	var gun := Kit.label("", 18, Color(Kit.TEXT, 0.9), Kit.semi)
	_gun_names.append(gun)
	var kind := Kit.label("", 16, Kit.DIM)
	kind.clip_text = true
	kind.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	kind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gun_types.append(kind)
	v.add_child(Kit.line_of([gun, kind], 6))
	_name_gun(i)
	var bar := _bar()
	bar.value = clampf(d.health / 220.0, 0.04, 1.0)
	v.add_child(Kit.line_of([Kit.label("HP", 17, Kit.DIM), bar, Kit.label(str(d.health), 17, Kit.TEXT, Kit.semi)], 8))
	for c in b.find_children("*", "Control", true, false):
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not Progress.has_character(d):
		m.modulate = Color(0.62, 0.66, 0.74, 0.42)
		_locks[i] = _cover()
		b.add_child(_locks[i])
	return b


func _name_gun(i: int) -> void:
	var g := MyGear.outfit(_defs, i).primary
	_gun_names[i].text = g.display_name
	_gun_types[i].text = g.type_name.replace("Grenade launcher", "Launcher")


## Lies over a class that isn't unlocked yet.
func _cover() -> Control:
	var sign := Kit.lock(44, Kit.TEXT)
	sign.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 24)
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
		_show_facts()
		_new_look())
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
		var back := _info if _on_top is ClassInfo else _deploy
		_on_top.queue_free()
		_on_top = null
		back.grab_focus(not InputSetup.using_pad)


## They changed something on the Weapons page.
func _new_look() -> void:
	_look = int(Settings.num("look"))
	for i in _models.size():
		var old := _models[i]
		var m := CharacterModel.create(i, MyGear.outfit(_defs, i), _team, _look, GameClient.wanted_number(), MySights.all(), MyCosmetics.all())
		old.get_parent().add_child(m)
		m.rotation = old.rotation
		old.queue_free()
		_models[i] = m
	look_changed.emit()


func _meter(title: String) -> Control:
	var bar := _bar()
	_bars[title] = bar
	var a := Kit.label(title, 20, Kit.DIM)
	a.custom_minimum_size.x = 88
	_facts[title] = Kit.label("", 20, Kit.TEXT, Kit.semi)
	_facts[title].custom_minimum_size.x = 34
	_facts[title].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return Kit.line_of([a, bar, _facts[title]], 10)


func _bar() -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 8)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", Kit.box(Color(0.20, 0.24, 0.30), 4, 0, 0))
	bar.add_theme_stylebox_override("fill", Kit.box(Kit.TEXT, 4, 0, 0))
	return bar


func _portrait(i: int) -> Control:
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.custom_minimum_size = Vector2(78, 0)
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
	cam.look_at_from_position(Vector3(0.0, 1.52, -2.15), Vector3(0.0, 1.42, 0.0))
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
		go = (event as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER]
	elif event is InputEventJoypadButton and event.pressed:
		go = (event as InputEventJoypadButton).button_index == JOY_BUTTON_X
		if (event as InputEventJoypadButton).button_index == JOY_BUTTON_Y:
			get_viewport().set_input_as_handled()
			_open_weapons()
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
