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
	sides.add_child(_table([[d.primary.display_name, gun(d.primary)], [d.secondary.display_name, gun(d.secondary, true)]]))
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


static func _n(v: float) -> String:
	return String.num(v, 2 if v < 1.0 else 1).trim_suffix(".0")


static func ability(d: ClassDef) -> Array:
	var f: Array = []
	match d.ability_type:
		ClassDef.Ability.RC_CAR:
			f = [["Bomb damage", _n(d.ability_power)], ["Blast radius", _n(d.ability_range) + " m"], ["Top speed", _n(d.ability_speed) + " m/s"],
				["Driving time", _n(d.ability_duration) + " s"], ["Set off by", "Fire or ability button"], ["Shots to destroy it", str(d.primary.car_shots)]]
		ClassDef.Ability.CHARGE:
			f = [["Damage on contact", _n(d.ability_power)], ["Speed", _n(d.ability_speed) + " m/s"], ["Duration", _n(d.ability_duration) + " s"],
				["Damage blocked", "%d%%" % roundi(d.ability_armor * 100.0)], ["Turning", "%s° per second" % _n(d.ability_turn) if d.ability_turn > 0.0 else "No limit"],
				["Breaks", "Doors, windows"], ["Ends at", "Walls"], ["Disabled", "Jumping, shooting, aiming"]]
		ClassDef.Ability.DECOY:
			f = [["Copies", str(d.ability_count)], ["Hits to destroy one", "1"], ["Damage of their bullets", _n(d.ability_speed)],
				["They last until", "Destroyed, or you die"], ["Enemy thermal sight", "Doesn't show them"]]
		ClassDef.Ability.HELLFIRE:
			f = [["Duration", _n(d.ability_duration) + " s"], ["Body hit", _n(d.ability_power)], ["Head hit", "Always kills"], ["Blast damage", "Up to " + _n(d.ability_speed)],
				["Blast radius", _n(d.ability_range) + " m"], ["Bullets curve to a target", "%d cm" % roundi(maxf(d.homing_body, d.homing_head) * 100.0)], ["Thermal sight", "In the scope or red dot"]]
	f.append(["Cooldown", _n(d.ability_cooldown) + " s"])
	f.append(["After respawn", "Ready in %s s" % _n(d.ability_first_wait)])
	return f


static func body(d: ClassDef) -> Array:
	return [["Health", str(d.health)], ["Walking", _n(d.walk_speed) + " m/s"], ["Sprinting", _n(d.sprint_speed) + " m/s"], ["Sliding", "Sprint, then crouch" if d.can_slide else "No"]]


static func gun(g: WeaponDef, brief := false) -> Array:
	var f := [["Damage", _n(g.damage) if g.pellets == 1 else "%d × %s" % [g.pellets, _n(g.damage)]], ["Head hit", "× " + String.num(g.headshot_multiplier, 2).trim_suffix(".0")]]
	if not brief:
		f.append(["Shots per minute", str(roundi(60.0 / g.fire_interval))])
	f.append(["Magazine", str(g.magazine)])
	f.append(["Reload", _n(g.reload_time) + (" s per shell" if g.one_at_a_time else " s")])
	if not brief:
		f.append(["Damage at distance", "Same as up close"])
	return f


func _input(event: InputEvent) -> void:
	# Nothing behind it may react while it's open.
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		closed.emit()
	elif event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index in [JOY_BUTTON_Y, JOY_BUTTON_B]:
		get_viewport().set_input_as_handled()
		closed.emit()
