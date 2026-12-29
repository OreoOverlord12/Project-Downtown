class_name Hud
extends CanvasLayer
## Everything shown on top of the match while you play.

const HEAD_COLOR := Color(1.0, 0.80, 0.12) ## damage numbers and marks for head shots

const FLASH := 0.9 ## seconds the special bar flashes when it is full

var client: GameClient
var canvas := HudCanvas.new()

var _root := Control.new()
var _health: Label
var _health_max: Label
var _health_bar: ProgressBar
var _health_fill: StyleBoxFlat
var _ammo: Label
var _ammo_max: Label
var _weapon: Label
var _type: Label ## what it is, small below its name
var _others: Array[Label] = [] ## one for every slot, and the one in the hands doesn't show
var _grenade: Label
var _notes: VBoxContainer
var chat := ChatBox.new()
var _gun_parts: Array = []
var _ability: PanelContainer
var _ability_name: Label
var _ability_state: Label
var _ability_bar: ProgressBar
var _filling := {} ## specials that are charging, by the class's body: each gets one flash and chime
var _flash := 0.0 ## seconds left of that flash
var _chimed_at := -10000
var _ability_box: StyleBoxFlat
var _ability_fill: StyleBoxFlat
var _top: Control
var _red: Label
var _blue: Label
var _time: Label
var _goal: Label
var _feed: VBoxContainer
var _center: Label
var _center_small: Label
var _center_until := 0.0
var _target_name: Label
var _net: Label
var _talkers := TalkList.new()
var map := Minimap.new()
var _warn: Label
var _toast: PanelContainer
var _toast_label: Label
var _toast_until := 0.0
var _board: Scoreboard
var _numbers: Array[Dictionary] = []
var _number_next := 0
var _deny := 0.0
var _deny_grenade := 0.0
var _playing_parts: Array[Control] = []
var _death_box: PanelContainer
var _death_title: Label
var _death_text: Label
var _last_count := -1
var net_details := false


func _ready() -> void:
	layer = 5
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = Kit.theme()
	add_child(_root)
	canvas.client = client
	_root.add_child(canvas)
	for i in 14:
		var l := shadow_label("", 28, Color.WHITE, Kit.bold)
		l.visible = false
		_root.add_child(l)
		_numbers.append({"label": l, "life": 0.0, "at": Vector3.ZERO, "side": 0.0, "head": false, "total": 0})
	_build_bottom()
	_build_top()
	_build_center()
	chat.client = client
	_root.add_child(chat)
	_talkers.client = client
	_root.add_child(_talkers)
	map.client = client
	_root.add_child(map)
	_board = Scoreboard.new()
	_board.client = client
	_board.visible = false
	_root.add_child(_board)
	client.hit.connect(_on_hit)
	client.hurt.connect(_on_hurt)
	client.healed.connect(func(_a: int) -> void: canvas.heal_flash = 1.0)
	client.denied.connect(func() -> void: _deny = 0.35)
	client.no_grenade.connect(func() -> void: _deny_grenade = 0.35)
	client.no_spot.connect(func() -> void: canvas.spot_denied = 0.4)
	client.feed.connect(_on_feed)
	client.died.connect(_on_died)
	client.spawned.connect(_on_spawned)
	client.decoy_popped.connect(func() -> void: say("That was only a decoy", "", 1.6))
	client.kill_confirmed.connect(func(who: String) -> void: _note("Killed %s" % who, Color.WHITE))
	client.assisted.connect(func(who: String) -> void: _note("Assist: %s" % who, Color(0.78, 0.84, 0.92)))
	client.voice.no_microphone.connect(func() -> void: say("No microphone found", "Settings > Sound and more", 3.0))
	client.match_changed.connect(_on_match)
	client.paid.connect(_on_paid)
	_on_match()


static func shadow_label(text: String, size: int, color: Color, font: Font) -> Label:
	var l := Kit.label(text, size, color, font)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _anchor(c: Control, preset: Control.LayoutPreset, offset: Vector2, extent := Vector2.ZERO) -> void:
	_root.add_child(c)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if extent != Vector2.ZERO:
		c.custom_minimum_size = extent
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	c.position += offset


static func _bar(height: float, fill: StyleBoxFlat) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size.y = height
	b.add_theme_stylebox_override("background", Kit.box(Color(0, 0, 0, 0.45), 4, 0, 0))
	b.add_theme_stylebox_override("fill", fill)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _build_bottom() -> void:
	var left := Kit.column(0)
	_health = shadow_label("100", 62, Color.WHITE, Kit.bold)
	_health_max = shadow_label("", 24, Kit.DIM, Kit.semi)
	_health_max.size_flags_vertical = Control.SIZE_SHRINK_END
	_health_max.custom_minimum_size.y = 40
	left.add_child(Kit.line_of([_health, _health_max], 6))
	_health_fill = Kit.box(Kit.GOOD, 4, 0, 0)
	_health_bar = _bar(9, _health_fill)
	_health_bar.custom_minimum_size.x = 250
	left.add_child(_health_bar)
	_anchor(left, Control.PRESET_BOTTOM_LEFT, Vector2(34, -86), Vector2(250, 84))
	_playing_parts.append(left)

	var right := Kit.column(0)
	right.alignment = BoxContainer.ALIGNMENT_END
	_ammo = shadow_label("30", 62, Color.WHITE, Kit.bold)
	_ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ammo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ammo_max = shadow_label("/ 30", 26, Kit.DIM, Kit.semi)
	_ammo_max.custom_minimum_size = Vector2(46, 42)
	_ammo_max.size_flags_vertical = Control.SIZE_SHRINK_END
	right.add_child(Kit.line_of([_ammo, _ammo_max], 6))
	_weapon = shadow_label("", 20, Kit.TEXT, Kit.semi)
	_weapon.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_type = shadow_label("", 16, Kit.DIM, Kit.semi)
	_type.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var names := Kit.column(-4)
	names.add_child(_weapon)
	names.add_child(_type)
	right.add_child(names)
	for i in 3:
		var l := shadow_label("", 18, Kit.DIM, Kit.semi)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right.add_child(l)
		_others.append(l)
	_grenade = shadow_label("", 18, Kit.DIM, Kit.semi)
	_grenade.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_grenade)
	_gun_parts = [_ammo.get_parent(), names]
	_anchor(right, Control.PRESET_BOTTOM_RIGHT, Vector2(-34, -14), Vector2(240, 186))
	_playing_parts.append(right)

	_ability = PanelContainer.new() # right below the health
	_ability_box = Kit.box(Color(Kit.INK, 0.62), 8, 14, 8)
	_ability.add_theme_stylebox_override("panel", _ability_box)
	var col := Kit.column(5)
	_ability_name = Kit.label("", 20, Kit.TEXT, Kit.semi)
	_ability_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ability_state = Kit.label("", 20, Kit.ACCENT, Kit.bold)
	col.add_child(Kit.line_of([_ability_name, _ability_state], 14))
	_ability_fill = Kit.box(Kit.ACCENT, 3, 0, 0)
	_ability_bar = _bar(6, _ability_fill)
	_ability_bar.max_value = 1.0
	col.add_child(_ability_bar)
	_ability.add_child(col)
	_anchor(_ability, Control.PRESET_BOTTOM_LEFT, Vector2(34, -22), Vector2(250, 56))
	_playing_parts.append(_ability)


func _build_top() -> void:
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", Kit.box(Color(Kit.INK, 0.62), 8, 10, 5))
	var col := Kit.column(-2)
	_red = Kit.label("0", 34, GameConst.TEAM_COLORS[0].lightened(0.25), Kit.bold)
	_blue = Kit.label("0", 34, GameConst.TEAM_COLORS[1].lightened(0.25), Kit.bold)
	for l: Label in [_red, _blue]:
		l.custom_minimum_size.x = 62
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time = Kit.label("", 28, Kit.TEXT, Kit.semi)
	_time.custom_minimum_size.x = 84
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(Kit.line_of([_blue, _time, _red], 4)) # your own team is always on the left
	_goal = Kit.label("", 17, Kit.DIM)
	_goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_goal)
	top.add_child(col)
	_anchor(top, Control.PRESET_CENTER_TOP, Vector2(0, 12))
	_top = top

	_feed = Kit.column(3)
	_feed.alignment = BoxContainer.ALIGNMENT_BEGIN
	_root.add_child(_feed)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed.anchor_left = 1.0
	_feed.anchor_right = 1.0
	_feed.offset_left = -440
	_feed.offset_right = -20
	_feed.offset_top = 16

	_net = shadow_label("", 18, Kit.TEXT, Kit.medium)
	_net.position = Vector2(18, 12)
	_root.add_child(_net)


func _build_center() -> void:
	_center = shadow_label("", 34, Color.WHITE, Kit.bold)
	_center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_small = shadow_label("", 22, Kit.TEXT, Kit.semi)
	_center_small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var said := Kit.column(0)
	said.add_child(_center)
	said.add_child(_center_small)
	said.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notes = Kit.column(-2) # kills and assists
	_notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := Kit.column(2)
	col.add_child(said)
	col.add_child(_notes)
	_root.add_child(col)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.anchor_left = 0.0
	col.anchor_right = 1.0
	col.anchor_top = 0.24
	col.anchor_bottom = 0.24

	_target_name = shadow_label("", 20, Color(1.0, 0.70, 0.64), Kit.semi)
	_target_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_target_name)
	_target_name.anchor_left = 0.0
	_target_name.anchor_right = 1.0
	_target_name.anchor_top = 0.555
	_target_name.anchor_bottom = 0.555

	_warn = shadow_label("", 26, Kit.BAD.lightened(0.15), Kit.bold)
	_warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_warn)
	_warn.anchor_left = 0.0
	_warn.anchor_right = 1.0
	_warn.anchor_top = 0.16
	_warn.anchor_bottom = 0.16

	_death_box = PanelContainer.new()
	_death_box.add_theme_stylebox_override("panel", Kit.box(Color(Kit.INK, 0.78), 10, 28, 14))
	var dc := Kit.column(2)
	_death_title = Kit.label("", 32, Color.WHITE, Kit.bold)
	_death_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_text = Kit.label("", 21, Kit.DIM)
	_death_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dc.add_child(_death_title)
	dc.add_child(_death_text)
	_death_box.add_child(dc)
	_death_box.visible = false
	_death_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_death_box)
	_death_box.anchor_left = 0.5
	_death_box.anchor_right = 0.5
	_death_box.anchor_top = 0.70
	_death_box.anchor_bottom = 0.70
	_death_box.grow_horizontal = Control.GROW_DIRECTION_BOTH

	_toast = PanelContainer.new()
	_toast.add_theme_stylebox_override("panel", Kit.box(Color(Kit.INK, 0.86), 8, 18, 12, Color(Kit.ACCENT, 0.6)))
	_toast_label = Kit.label("", 21)
	_toast.add_child(_toast_label)
	_toast.visible = false
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_toast)
	_toast.position = Vector2(18, 90)


# --- Messages --------------------------------------------------------------------------------

func say(text: String, small := "", time := 3.0) -> void:
	_center.text = text
	_center_small.text = small
	_center_until = ViewClock.now() + time


## A small line in the upper middle that goes away by itself, newest on top.
func _note(text: String, color: Color) -> void:
	var l := shadow_label(text, 23, color, Kit.semi)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notes.add_child(l)
	_notes.move_child(l, 0)
	if _notes.get_child_count() > 3:
		_notes.get_child(3).queue_free()
	var t := l.create_tween()
	t.tween_interval(1.5)
	t.tween_property(l, "modulate:a", 0.0, 0.4)
	t.tween_callback(l.queue_free)


func toast(text: String, time := 25.0) -> void:
	_toast_label.text = text
	_toast.visible = true
	_toast.reset_size()
	_toast_until = ViewClock.now() + time


func _on_hit(amount: int, flags: int, spot: Vector3, early: bool) -> void:
	var kill := (flags & Protocol.HIT_KILL) != 0
	var head := (flags & Protocol.HIT_HEAD) != 0
	if flags & Protocol.HIT_BLOCKED:
		canvas.hit_color = Color(0.55, 0.75, 1.0)
	else:
		canvas.hit_color = Color(1.0, 0.25, 0.18) if kill else (HEAD_COLOR if head else Color.WHITE)
	canvas.hit_big = kill or head
	canvas.hit_time = 0.22
	if early or amount <= 0 or flags & Protocol.HIT_DECOY:
		return
	# Head shots get their own number in their own color. What bounces off Bob's charge is grey.
	var color := HEAD_COLOR if head else (Color(1.0, 0.36, 0.28) if kill else (Color(0.66, 0.76, 0.86) if flags & Protocol.HIT_ARMOR else Color.WHITE))
	# Rapid hits on the same spot add up into one number.
	for n in _numbers:
		if n.life > 0.55 and n.head == head and (n.at as Vector3).distance_to(spot) < 1.6:
			n.total += amount
			n.life = 0.95
			(n.label as Label).text = str(n.total)
			(n.label as Label).add_theme_color_override("font_color", color)
			return
	var slot := _numbers[_number_next]
	_number_next = (_number_next + 1) % _numbers.size()
	slot.life = 0.95
	slot.at = spot
	slot.side = randf_range(16, 34) if head else randf_range(-34, -14)
	slot.total = amount
	slot.head = head
	var l: Label = slot.label
	l.text = str(amount)
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", 36 if head else (32 if kill else 28))


func _on_hurt(amount: int, from: Vector3, cause: int) -> void:
	if cause == Protocol.Kill.FIRE:
		return # the edges of the screen burn already
	canvas.hurt_flash = clampf(canvas.hurt_flash + 0.25 + amount / 90.0, 0.0, 1.0)
	canvas.arcs.append({"from": from, "life": 1.3, "size": clampf(amount / 80.0, 0.0, 1.0)})
	if canvas.arcs.size() > 6:
		canvas.arcs.pop_front()
	if InputSetup.using_pad and Settings.flag("vibration"):
		Input.start_joy_vibration(0, 0.3, clampf(amount / 70.0, 0.2, 1.0), 0.14)


func _on_feed(killer: GameClient.Entry, victim: GameClient.Entry, cause: int, killer_class: int) -> void:
	var row := PanelContainer.new()
	var mine := victim.id == client.my_id or (killer != null and killer.id == client.my_id)
	row.add_theme_stylebox_override("panel", Kit.box(Color(Kit.INK, 0.72), 4, 8, 2, Color(1, 1, 1, 0.55) if mine else Color.TRANSPARENT))
	row.size_flags_horizontal = Control.SIZE_SHRINK_END
	var items: Array = []
	if killer != null and killer.id != victim.id:
		items.append(Kit.label(killer.name, 14, GameConst.team_color(killer.team).lightened(0.35), Kit.semi))
		items.append(Kit.label(_how(cause, killer_class), 13, Kit.DIM))
	else:
		items.append(Kit.label("car explosion" if cause == Protocol.Kill.VEHICLE else "own mistake", 13, Kit.DIM))
	items.append(Kit.label(victim.name, 14, GameConst.team_color(victim.team).lightened(0.35), Kit.semi))
	row.add_child(Kit.line_of(items, 6))
	_feed.add_child(row)
	if _feed.get_child_count() > 5:
		_feed.get_child(0).free()
	var tw := row.create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(row, "modulate:a", 0.0, 0.4)
	tw.tween_callback(row.queue_free)


func _on_died(killer: String, cause: int, killer_class: int) -> void:
	if cause == Protocol.Kill.SWITCHED:
		_death_title.text = "Respawning"
	elif killer != "":
		_death_title.text = "%s got you with %s" % [killer, _with(cause, killer_class)]
	elif cause == Protocol.Kill.VEHICLE:
		_death_title.text = "A burning car got you"
	elif _death_title.text == "" or not _death_box.visible:
		_death_title.text = "You're down"
	_death_box.visible = true
	_last_count = -1


func _on_spawned() -> void:
	_death_box.visible = false
	_death_title.text = ""
	canvas.arcs.clear()
	canvas.hurt_flash = 0.0


func _on_match() -> void:
	_red.text = str(client.scores[GameConst.on_screen(0)])
	_blue.text = str(client.scores[GameConst.on_screen(1)])
	_goal.text = "First to %d" % client.score_limit if client.score_limit > 0 else "Most kills wins"
	if client.phase == Protocol.Phase.ENDED:
		_center_until = 0.0 # the scoreboard says who won


## The scoreboard shows what a finished match paid. One without any limit has no end, so there it's only
## a note every now and then.
func _on_paid(r: Progress.Report) -> void:
	if not r.facts.endless or r.fresh <= 0:
		return
	r.shown = true
	Sfx.play("unlocked" if r.first_match else "tokens_in", -8.0)
	toast("%s for the last minutes.\nMatches without a limit pay every %d minutes." % [Tokenz.gain(r.fresh), roundi(Catalog.ENDLESS_MATCH / 60.0)]
		+ ("\nAll characters unlocked. %s: choose one." % InputSetup.hint("pick_class") if r.first_match else ""), 9.0)


# --- Every frame ---------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if client == null or client.status != GameClient.Status.PLAYING:
		return
	var now := ViewClock.now()
	var d := client.kit
	var s := client.state
	# With more than 12 on a team the scoreboard needs all the height there is.
	var covered := _board.visible and client.roster.size() > 24
	for p in _playing_parts:
		p.visible = client.alive and not covered
	if client.alive:
		_health.text = str(client.health)
		_health_max.text = "/ %d" % d.health
		var part := clampf(client.health / float(d.health), 0.0, 1.0)
		_health_bar.max_value = 1.0
		_health_bar.step = 0.001
		_health_bar.value = lerpf(_health_bar.value, part, 1.0 - exp(-14.0 * dt))
		_health_fill.bg_color = Kit.BAD if part < 0.35 else (Kit.ACCENT if part < 0.6 else Kit.GOOD)
		_show_weapons(d, s)
		_deny_grenade = maxf(_deny_grenade - dt, 0.0)
		_grenade.text = "%s  %s  %s" % [InputSetup.hint("grenade"), d.grenade.display_name, str(s.grenades) if s.grenades > 0 or s.grenade_t == 0 else "%d s" % ceili(s.grenade_t * GameConst.DT)]
		_grenade.add_theme_color_override("font_color", Kit.BAD if _deny_grenade > 0.0 else Kit.DIM)
		_grenade.modulate.a = 1.0 if s.grenades > 0 or _deny_grenade > 0.0 else 0.45
		_grenade.visible = not s.holding
		_update_ability(d, s, dt)

	_top.visible = client.controls_on # menus have their own title there
	var left := client.seconds_left()
	_time.text = "%d:%02d" % [left / 60, left % 60] if left >= 0 else "vs"
	if client.phase == Protocol.Phase.ENDED:
		_time.text = "End"

	_center.get_parent().visible = now < _center_until
	(_center.get_parent() as Control).modulate.a = clampf((_center_until - now) * 3.0, 0.0, 1.0)
	_target_name.text = client.aim_target.player_name if client.aim_target != null and Settings.flag("tags") else ""
	_target_name.add_theme_font_size_override("font_size", roundi(8.0 * Settings.num("name_size")))
	_toast.visible = now < _toast_until

	if client.phase == Protocol.Phase.ENDED:
		_death_box.visible = false
	if not client.alive and _death_box.visible:
		var wait := ceili(client.respawn_seconds())
		_death_text.text = "Back in %d   ·   %s to change class" % [maxi(wait, 1), InputSetup.hint("pick_class")]
		if wait != _last_count and wait <= 3 and wait > 0:
			Sfx.play("tick", -14.0)
		_last_count = wait

	for n in _numbers:
		if n.life > 0.0:
			n.life -= dt
			var l: Label = n.label
			var at: Vector3 = n.at + Vector3(0, (0.95 - n.life) * 0.7, 0)
			var cam := client.camera
			l.visible = n.life > 0.0 and not cam.is_position_behind(at)
			if l.visible:
				# The bottom of the number sits on that spot, so it stays clear of people far away
				# too. With a lot of zoom it doesn't leave the screen.
				l.position = cam.unproject_position(at) + Vector2(n.side - l.size.x * 0.5, -l.size.y)
				l.position.y = maxf(l.position.y, 70.0)
				l.modulate.a = clampf(n.life * 3.0, 0.0, 1.0)

	var quiet := client.silence()
	_warn.text = "Connection problem... %d" % ceili(quiet) if quiet > 1.0 else ("Pinged: enemies see where you are" if client.alive and client.is_marked else "")
	_warn.add_theme_color_override("font_color", Kit.BAD.lightened(0.15) if quiet > 1.0 else Color(HudCanvas.PINGED, 1.0))

	if net_details:
		_net.text = "%d FPS\nPing %d ms   lost %.1f%%\nOthers shown %d ms late (jitter %d ms)\nPosition fixes %d, largest %.2f m\nInputs waiting on server %d\nHits seen %d, confirmed %d" % [Engine.get_frames_per_second(), client.ping_ms, client.loss_percent, client.clock.delay * 1000.0, client.clock.jitter * 1000.0, client.stat_corrections, client.stat_correction_size, client.server_queue, client.stat_early_hits, client.stat_confirmed_hits]
	elif Settings.flag("show_net"):
		_net.text = "%d FPS   %d ms" % [Engine.get_frames_per_second(), client.ping_ms]
	else:
		_net.text = ""
	map.visible = map.shown() and _top.visible and not covered
	# FPS and ping, the minimap, who is talking, from top to bottom.
	var below := 12.0
	if _net.text != "":
		below += _net.get_minimum_size().y + 6.0
	map.position = Vector2(18, below)
	if map.visible:
		below += map.wide() + 8.0
	_toast.position.y = maxf(below + 32.0, 90.0)
	_talkers.position = Vector2(18, below + 4.0)

	var show_board := (Input.is_action_pressed("scoreboard") and not client.typing) or client.phase == Protocol.Phase.ENDED
	if show_board != _board.visible:
		_board.visible = show_board
		if show_board:
			_board.refresh()
	if show_board:
		_board.show_result(client.winner, client.seconds_left())


## What is in the hands, big, and below it the rest with the keys for it.
func _show_weapons(d: ClassDef, s: PlayerState) -> void:
	var g := d.weapon(s.slot)
	if s.holding:
		_ammo.text = str(s.grenades) if s.throw_t == 0 else ""
		_ammo_max.text = ""
		_weapon.text = d.grenade.display_name
		_type.text = "Mine" if d.grenade.kind == GrenadeDef.Kind.CLAYMORE else "Grenade"
	else:
		var bat := g.kind == WeaponDef.Kind.SWING
		_ammo.text = "" if bat else ("..." if s.reload_t > 0 and not g.one_at_a_time else str(s.loaded()))
		_ammo_max.text = "/ %d" % g.magazine if not bat else ""
		_weapon.text = g.display_name
		_type.text = g.type_name
	_type.visible = _type.text != "" and _type.text != _weapon.text
	_ammo_max.visible = _ammo_max.text != ""
	_ammo.add_theme_color_override("font_color", Kit.BAD if not s.holding and s.loaded() <= floori(g.magazine * 0.2) and s.reload_t == 0 else Color.WHITE)
	for i in 3:
		var l := _others[i]
		l.visible = not s.car_on and (s.holding or i != s.slot)
		if not l.visible:
			continue
		var other := d.weapon(i)
		var key := InputSetup.hint("weapon_%d" % (i + 1)) if not InputSetup.using_pad else ""
		if InputSetup.using_pad:
			if i == (s.slot if s.holding else GameClient.next_on_pad(s.slot)):
				key = InputSetup.hint("swap_gun")
			elif i == GameConst.Slot.MELEE and not s.holding and not InputSetup.binds("quick_melee", InputSetup.PAD).is_empty():
				key = InputSetup.hint("quick_melee")
		l.text = other.display_name if key == "" else "%s  %s" % [key, other.display_name]
		if other.kind != WeaponDef.Kind.SWING:
			l.text += "  %d" % (s.ammo if i == GameConst.Slot.MAIN else s.pistol_ammo)
	for part: Control in _gun_parts:
		part.visible = not s.car_on


func _update_ability(d: ClassDef, s: PlayerState, dt: float) -> void:
	_deny = maxf(0.0, _deny - dt)
	_ability_name.text = d.ability_name
	var state := ""
	var fill := 1.0
	var active := s.ability_t > 0
	if active:
		fill = s.ability_t / float(d.duration_ticks())
		match d.ability_type:
			ClassDef.Ability.RC_CAR: state = "%s: set it off" % InputSetup.hint("ability")
			ClassDef.Ability.CHARGE: state = "Running"
			ClassDef.Ability.DECOY: state = "Out there"
			ClassDef.Ability.HELLFIRE: state = "Bullets explode"
	elif s.ability_cd > 0:
		state = "%d" % ceili(s.ability_cd * GameConst.DT)
		fill = 1.0 - float(s.ability_cd) / maxi(d.cooldown_ticks(), s.ability_cd)
	else:
		state = InputSetup.hint("ability")
	_special_charged(d, s, dt)
	_ability_state.text = state
	_ability_bar.step = 0.001
	_ability_bar.value = fill
	var ready := s.ability_cd == 0 or active
	_ability_name.add_theme_color_override("font_color", Kit.BAD if _deny > 0.0 else (Kit.TEXT if ready else Kit.DIM))
	_ability_state.add_theme_color_override("font_color", Kit.ACCENT if ready else Kit.DIM)


## Once for every full recharge: the bar flashes twice and a chime plays. Also right after the spawn
## if it filled up while waiting.
func _special_charged(d: ClassDef, s: PlayerState, dt: float) -> void:
	if client.alive:
		if s.ability_cd > 0 or s.ability_t > 0:
			_filling[d.body] = true
		elif _filling.erase(d.body) and Time.get_ticks_msec() - _chimed_at > 2000:
			_chimed_at = Time.get_ticks_msec()
			_flash = FLASH
			Sfx.play("special_ready", -7.0)
	_flash = maxf(_flash - dt, 0.0)
	var lit := absf(sin(PI * 2.0 * (1.0 - _flash / FLASH))) if _flash > 0.0 else 0.0
	_ability_box.bg_color = Color(Kit.INK, 0.62).lerp(Color(Kit.ACCENT, 0.92), lit)
	_ability_fill.bg_color = Kit.ACCENT.lerp(Color.WHITE, lit)


## Short, for the list of who got whom. "code" is the class and the guns of whoever did it, see Gear.
func _how(cause: int, code: int) -> String:
	match cause:
		Protocol.Kill.HEADSHOT: return "head shot"
		Protocol.Kill.CAR: return "RC car"
		Protocol.Kill.CHARGE: return "dash"
		Protocol.Kill.HELLFIRE: return "Hellfire"
		Protocol.Kill.GRENADE: return "grenade"
		Protocol.Kill.CLAYMORE: return "claymore"
		Protocol.Kill.FIRE: return "fire"
		Protocol.Kill.FALL: return "fall"
		Protocol.Kill.VEHICLE: return "explosion"
	var gun := Gear.unpack(code, client.defs).weapon(Gear.slot_of(code))
	# Guns have names. What people get hit with are things, only the bat has a name too.
	return gun.display_name if gun.kind != WeaponDef.Kind.SWING or gun.model == "bat" else gun.display_name.to_lower()


## "an Em-Four", "a sledgehammer", but "fists" and "Louie".
func _with(cause: int, code: int) -> String:
	var how := _how(cause, code)
	if cause in [Protocol.Kill.HELLFIRE, Protocol.Kill.FIRE]:
		return how
	if cause == Protocol.Kill.MELEE and Gear.unpack(code, client.defs).melee.model in ["fists", "knuckles", "bat"]:
		return how
	return ("an " if how.left(1).to_lower() in ["a", "e", "i", "o", "u"] or how.left(3) == "SR-" or cause == Protocol.Kill.CAR else "a ") + how
