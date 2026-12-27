class_name ClassInfo
extends Control
## Everything about one class in numbers. Opens with the Info button on the class screen. The
## numbers come from the class itself, so they are always the ones this match is played with.

signal closed

var _def: ClassDef


static func create(d: ClassDef) -> ClassInfo:
	var c := ClassInfo.new()
	c._def = d
	return c


func _ready() -> void:
	var d := _def
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Kit.theme()
	var shade := ColorRect.new()
	shade.color = Color(Kit.INK, 0.80)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			closed.emit())
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var col := Kit.column(12)
	panel.add_child(col)
	var close := Kit.button("Close", func() -> void: closed.emit(), true)
	col.add_child(Kit.line_of([Kit.label(d.display_name, 34, Kit.TEXT, Kit.bold), Kit.spacer(), close]))
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 40)
	col.add_child(sides)
	sides.add_child(_table([[d.ability_name, ability(d)], ["Body", body(d)]]))
	var guns := Kit.column(2)
	guns.add_child(_compare("Primary", d.primaries))
	guns.add_child(Kit.spacer(8))
	guns.add_child(_compare("Secondary", d.secondaries))
	guns.add_child(Kit.spacer(8))
	guns.add_child(_compare("Melee", d.melees))
	sides.add_child(guns)
	Kit.keep_inside(center, panel)
	close.grab_focus.call_deferred(not InputSetup.using_pad)


func _table(parts: Array) -> Control:
	var col := Kit.column(2)
	col.custom_minimum_size.x = 370
	for part: Array in parts:
		if col.get_child_count() > 0:
			col.add_child(Kit.spacer(8))
		col.add_child(Kit.label(part[0], 23, Kit.ACCENT, Kit.bold))
		for fact: Array in part[1]:
			var value := Kit.label(fact[1], 20, Kit.TEXT, Kit.semi)
			col.add_child(Kit.line_of([Kit.label(fact[0], 20, Kit.DIM), Kit.spacer(), value], 10))
	return col


## The numbers of a few guns next to each other.
func _compare(title: String, guns: Array[WeaponDef]) -> Control:
	var grid := GridContainer.new()
	grid.columns = guns.size() + 1
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 2)
	grid.add_child(Kit.label(title, 23, Kit.ACCENT, Kit.bold))
	var names: Array[String] = [] # every kind of fact that any of them has
	var facts: Array[Dictionary] = []
	for g in guns:
		var head := Kit.column(-5)
		head.add_child(_cell(g.display_name, Kit.ACCENT))
		if g.type_name != "" and g.type_name.to_lower() != "melee weapon":
			var what := _cell(g.type_name, Kit.DIM)
			what.add_theme_font_size_override("font_size", 16)
			head.add_child(what)
		grid.add_child(head)
		var one := {}
		for fact: Array in gun(g):
			one[fact[0]] = fact[1]
			if fact[0] not in names:
				names.append(fact[0])
		facts.append(one)
	for n in names:
		grid.add_child(Kit.label(n, 20, Kit.DIM))
		for one in facts:
			grid.add_child(_cell(one.get(n, "-"), Kit.TEXT))
	return grid


static func _cell(text: String, color: Color) -> Label:
	var l := Kit.label(text, 20, color, Kit.semi)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.custom_minimum_size.x = 96
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func _n(v: float) -> String:
	return String.num(v, 2 if v < 1.0 else 1).trim_suffix(".0")


static func ability(d: ClassDef) -> Array:
	var f: Array = []
	match d.ability_type:
		ClassDef.Ability.RC_CAR:
			f = [["Bomb damage", _n(d.ability_power)], ["Blast radius", _n(d.ability_range) + " m"], ["Top speed", _n(d.ability_speed) + " m/s"],
				["Driving time", _n(d.ability_duration) + " s"], ["Set off by", "Fire or ability button"], ["Shots to destroy it", str(d.primaries[0].car_shots)]]
		ClassDef.Ability.CHARGE:
			f = [["Damage on contact", _n(d.ability_power)], ["Speed", _n(d.ability_speed) + " m/s"], ["Duration", _n(d.ability_duration) + " s"],
				["Damage blocked", "%d%%" % roundi(d.ability_armor * 100.0)], ["Loads one shell", "If the gun is empty"],
				["Breaks", "Doors, windows"], ["Ends at", "Walls"], ["Disabled", "Jumping, shooting, aiming"]]
		ClassDef.Ability.DECOY:
			f = [["Copies", str(d.ability_count)], ["Hits to destroy one", "1"], ["Damage of their bullets", _n(d.ability_speed)],
				["They last until", "Destroyed, or you die"], ["Enemy thermal sight", "Doesn't show them"]]
		ClassDef.Ability.MOLOTOV:
			var m := d.ability_throws
			f = [["Fire", "%s m wide" % _n(m.radius * 2.0)], ["Duration", _n(m.lasts) + " s"], ["Damage in it", "%s per second" % _n(m.damage)],
				["Burning after it", "%s s, %s per second" % [_n(m.burn_time), _n(m.burn_damage)]], ["Hurts you", "Half as much"], ["Hurts your team", "No"]]
		ClassDef.Ability.HELLFIRE:
			f = [["Duration", _n(d.ability_duration) + " s"], ["Body hit", _n(d.ability_power)], ["Head hit", "Always kills"], ["Blast damage", "Up to " + _n(d.ability_speed)],
				["Blast radius", _n(d.ability_range) + " m"], ["Bullets curve to a target", "%d cm" % roundi(maxf(d.homing_body, d.homing_head) * 100.0)], ["Thermal sight", "In the scope or red dot"]]
	f.append(["Cooldown", _n(d.ability_cooldown) + " s"])
	f.append(["At match start", "Ready in %s s" % _n(d.ability_first_wait)])
	f.append(["After dying", "Continues, minus %d s" % (GameConst.DEATH_DISCOUNT / GameConst.TICK_RATE)])
	return f


static func body(d: ClassDef) -> Array:
	return [["Health", str(d.health)], ["Walking", _n(d.walk_speed) + " m/s"], ["Sprinting", _n(d.sprint_speed) + " m/s"], ["Sliding", "Sprint, then crouch" if d.can_slide else "No"]]


static func gun(g: WeaponDef) -> Array:
	var f: Array = []
	match g.kind:
		WeaponDef.Kind.LAUNCH:
			f = [["Blast damage", "Up to " + _n(g.shell.damage)], ["Blast radius", _n(g.shell.radius) + " m"]]
		_:
			f = [["Damage", _n(g.damage) if g.pellets == 1 else "%d × %s" % [g.pellets, _n(g.damage)]], ["Head hit", "× " + String.num(g.headshot_multiplier, 2).trim_suffix(".0")],
				["Per minute", str(roundi(60.0 / g.fire_interval))]]
	if g.kind == WeaponDef.Kind.SWING:
		f.append(["Reach", _n(g.max_range) + " m"])
		f.append(["Lands after", _n(g.swing_time) + " s" if g.swing_time > 0.0 else "At once"])
		f.append(["Doors, fences", "× " + String.num(g.against_things, 1).trim_suffix(".0")])
		return f
	f.append(["Magazine", str(g.magazine)])
	var each := g.one_at_a_time and g.pumped
	var least := g.open_time + g.reload_time + g.close_time if g.one_at_a_time else g.reload_time - g.round_saves
	var most := g.open_time + g.reload_time * g.magazine + g.close_time if g.one_at_a_time else g.reload_time
	f.append(["Reload", _n(g.reload_time) + " s per shell" if each else (_n(most) + " s" if is_equal_approx(least, most) or not g.one_at_a_time else "%s-%s s" % [_n(least), _n(most)])])
	if g.kind == WeaponDef.Kind.BULLETS:
		f.append(["At %d m" % roundi(g.falloff_full), "-%d%%" % roundi(g.falloff * 100.0) if g.falloff > 0.0 else "Full damage"])
	return f


static func nade(g: GrenadeDef) -> Array:
	match g.kind:
		GrenadeDef.Kind.CLAYMORE:
			return [["Damage", "Up to " + _n(g.damage)], ["Blast radius", _n(g.radius) + " m"], ["Sees enemies", "Up to %s m" % _n(g.reach)], ["Explodes after", _n(g.fuse) + " s"]]
		GrenadeDef.Kind.CONCUSSION:
			return [["Damage", "Up to " + _n(g.damage)], ["Radius", _n(g.radius) + " m"], ["Blinds for", _n(g.lasts) + " s"], ["Explodes after", _n(g.fuse) + " s"]]
		GrenadeDef.Kind.PING:
			return [["Damage", "None"], ["Radius", _n(g.radius) + " m"], ["Lasts", _n(g.lasts) + " s"], ["Goes off after", _n(g.fuse) + " s"]]
	return [["Damage", "Up to " + _n(g.damage)], ["Blast radius", _n(g.radius) + " m"], ["Explodes after", _n(g.fuse) + " s"]]


func _input(event: InputEvent) -> void:
	# Nothing behind it may react while it's open.
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		closed.emit()
	elif event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index in [JOY_BUTTON_Y, JOY_BUTTON_B]:
		get_viewport().set_input_as_handled()
		closed.emit()
