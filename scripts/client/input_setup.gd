class_name InputSetup
extends RefCounted
## Every control in the game: what it's called, what it does by default, and whatever the
## player changed it to in the settings.

const KEYS := 0
const PAD := 1

## Name of the action, what the settings page calls it, keyboard and mouse, controller.
## "k:" is a key, "m:" a mouse button, "b:" a controller button, "a:" a stick or trigger.
const ACTIONS: Array[Array] = [
	["move_forward", "Walk forward", ["k:W"], ["a:1-"]],
	["move_back", "Walk back", ["k:S"], ["a:1+"]],
	["move_left", "Step left", ["k:A"], ["a:0-"]],
	["move_right", "Step right", ["k:D"], ["a:0+"]],
	["jump", "Jump", ["k:Space"], ["b:0"]],
	["sprint", "Sprint", ["k:Shift"], ["b:7"]],
	["crouch", "Crouch", ["k:Ctrl"], ["b:1"]],
	["fire", "Shoot", ["m:1"], ["a:5+"]],
	["aim", "Aim", ["m:2"], ["a:4+"]],
	["reload", "Reload", ["k:R"], ["b:2"]],
	["ability", "Special ability", ["k:E"], ["b:9"]],
	["grenade", "Throw grenade", ["k:G"], ["b:10"]],
	["weapon_1", "Main gun", ["k:1"], []],
	["weapon_2", "Second weapon", ["k:2"], []],
	["weapon_3", "Melee weapon", ["k:3"], []],
	["weapon_4", "Grenade in the hand", ["k:4"], []],
	["quick_melee", "Quick melee", ["k:F"], ["b:8"]],
	["swap_gun", "Next weapon", ["m:4", "m:5"], ["b:3"]],
	["squad_mark", "Squad mark", ["m:3"], ["b:13"]],
	["big_map", "Map", ["k:M"], ["b:14"]],
	["pick_class", "Change class", ["k:C"], ["b:11"]],
	["scoreboard", "Scores", ["k:Tab"], ["b:4"]],
	["chat", "Text chat", ["k:T"], []],
	["talk", "Proximity chat", ["k:V"], ["b:12"]],
	["menu", "Menu", ["k:Escape"], ["b:6"]],
	["net_stats", "Network details", ["k:F3"], []],
	["look_up", "Look up", [], ["a:3-"]],
	["look_down", "Look down", [], ["a:3+"]],
	["look_left", "Look left", [], ["a:2-"]],
	["look_right", "Look right", [], ["a:2+"]],
]

const PAD_BUTTONS := {0: "A", 1: "B", 2: "X", 3: "Y", 4: "Back", 5: "Guide", 6: "Start", 7: "Left stick click",
	8: "Right stick click", 9: "LB", 10: "RB", 11: "D-pad up", 12: "D-pad down", 13: "D-pad left", 14: "D-pad right",
	15: "Share", 16: "Paddle 1", 17: "Paddle 2", 18: "Paddle 3", 19: "Paddle 4", 20: "Touchpad"}
const PAD_AXES := {"0-": "Left stick left", "0+": "Left stick right", "1-": "Left stick up", "1+": "Left stick down",
	"2-": "Right stick left", "2+": "Right stick right", "3-": "Right stick up", "3+": "Right stick down", "4+": "LT", "5+": "RT"}
const MOUSE := {1: "Left mouse", 2: "Right mouse", 3: "Middle mouse", 4: "Wheel up", 5: "Wheel down", 6: "Wheel left", 7: "Wheel right", 8: "Mouse 4", 9: "Mouse 5"}

## True while the player is using a controller, so hints show the right buttons.
static var using_pad := false


static func notice_device(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.4):
		using_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		using_pad = false


static func default_binds(action: String, device: int) -> Array:
	for row in ACTIONS:
		if row[0] == action:
			return (row[2 + device] as Array).duplicate()
	return []


## What an action is set to now: the player's own choice, or the default. A button that was given to
## something else stays there, also when an update brings a new action that would want it.
static func binds(action: String, device: int) -> Array:
	var custom: Variant = Settings.binds.get("%s/%d" % [action, device])
	if custom is Array:
		return custom
	return default_binds(action, device).filter(func(code: String) -> bool: return not _given_away(code, device))


static func _given_away(code: String, device: int) -> bool:
	for key: String in Settings.binds:
		if key.ends_with("/%d" % device) and Settings.binds[key] is Array and code in Settings.binds[key]:
			return true
	return false


## Name of the button for on-screen hints.
static func hint(action: String) -> String:
	var list := binds(action, PAD if using_pad else KEYS)
	return describe(list[0]) if not list.is_empty() else "-"


static func describe(code: String) -> String:
	var rest := code.substr(2)
	match code.left(2):
		"k:": return rest
		"m:": return MOUSE.get(int(rest), "Mouse %s" % rest)
		"b:": return PAD_BUTTONS.get(int(rest), "Button %s" % rest)
		"a:": return PAD_AXES.get(rest, "Axis %s" % rest)
	return "?"


## The code for something the player just pressed, or "" if it can't be used.
static func code_for(event: InputEvent, device: int) -> String:
	if device == KEYS:
		if event is InputEventKey and event.is_pressed() and not event.is_echo():
			var key := (event as InputEventKey).physical_keycode
			if key == KEY_NONE:
				key = (event as InputEventKey).keycode
			return "k:" + OS.get_keycode_string(key)
		if event is InputEventMouseButton and event.is_pressed():
			return "m:%d" % (event as InputEventMouseButton).button_index
	else:
		if event is InputEventJoypadButton and event.is_pressed():
			return "b:%d" % (event as InputEventJoypadButton).button_index
		if event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.6:
			var m := event as InputEventJoypadMotion
			return "a:%d%s" % [m.axis, "+" if m.axis_value > 0.0 else "-"]
	return ""


static func to_event(code: String) -> InputEvent:
	var rest := code.substr(2)
	match code.left(2):
		"k:":
			var e := InputEventKey.new()
			e.physical_keycode = OS.find_keycode_from_string(rest)
			return e if e.physical_keycode != KEY_NONE else null
		"m:":
			var e := InputEventMouseButton.new()
			e.button_index = int(rest) as MouseButton
			return e
		"b:":
			var e := InputEventJoypadButton.new()
			e.device = -1
			e.button_index = int(rest) as JoyButton
			return e
		"a:":
			var e := InputEventJoypadMotion.new()
			e.device = -1
			e.axis = int(rest.left(-1)) as JoyAxis
			e.axis_value = 1.0 if rest.ends_with("+") else -1.0
			return e
	return null


static func apply() -> void:
	for row in ACTIONS:
		var action: String = row[0]
		if InputMap.has_action(action):
			InputMap.erase_action(action)
		InputMap.add_action(action, 0.25 if action in ["fire", "aim"] else 0.12)
		for device in 2:
			for code: String in binds(action, device):
				var e := to_event(code)
				if e != null:
					InputMap.action_add_event(action, e)
	# These always open the menu, whatever else was changed.
	for code: String in ["k:Escape", "b:6"]:
		var e := to_event(code)
		if not InputMap.action_has_event("menu", e):
			InputMap.action_add_event("menu", e)
	# The arrow keys always walk too, unless they do something else now.
	for pair: Array in [["move_forward", KEY_UP], ["move_back", KEY_DOWN], ["move_left", KEY_LEFT], ["move_right", KEY_RIGHT]]:
		var used := false
		for row in ACTIONS:
			used = used or ("k:" + OS.get_keycode_string(pair[1])) in binds(row[0], KEYS)
		if not used:
			var e := InputEventKey.new()
			e.physical_keycode = pair[1]
			InputMap.action_add_event(pair[0], e)
	# Godot leaves these out, so menus would ignore a controller's A and B buttons.
	_also_button("ui_accept", JOY_BUTTON_A)
	_also_button("ui_cancel", JOY_BUTTON_B)


static func _also_button(action: String, button: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.device = -1
	e.button_index = button
	if not InputMap.action_has_event(action, e):
		InputMap.action_add_event(action, e)
