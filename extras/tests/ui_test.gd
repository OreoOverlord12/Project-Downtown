extends Node
# settings page driven by pretend mouse, keys and controller
var page: SettingsPage; var holder: Control; var fails := 0
func ok(what: String, good: bool) -> void:
	print("  ", "ok   " if good else "FAIL ", what); if not good: fails += 1
func frames(n: int) -> void: for i in n: await get_tree().process_frame
func key(k: Key, down := true) -> void:
	var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; get_viewport().push_input(e, true)
func mouse(at: Vector2, b: MouseButton, down: bool) -> void:
	var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; get_viewport().push_input(m, true)
	var e := InputEventMouseButton.new(); e.position = at; e.global_position = at; e.button_index = b; e.pressed = down; e.factor = 1.0; get_viewport().push_input(e, true)
func click(at: Vector2) -> void: mouse(at, MOUSE_BUTTON_LEFT, true); mouse(at, MOUSE_BUTTON_LEFT, false)
func center(c: Control) -> Vector2: return c.get_global_rect().get_center()
func slot(action: String, n: int) -> Button:
	for l: Label in page.find_children("*", "Label", true, false):
		if l.text == action and l.get_parent() is HBoxContainer:
			var b: Array = l.get_parent().get_children().filter(func(q: Node) -> bool: return q is Button); if b.size() == 2: return b[n]
	return null
func bring(c: Control) -> void: (page._holder.get_child(0) as ScrollContainer).ensure_control_visible(c); await frames(3)
func open_page(tab: int) -> void:
	if page != null: page.queue_free()
	page = SettingsPage.new(); holder.add_child(page); page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); await frames(3); page._show_tab(tab); await frames(4)
func _ready() -> void:
	get_tree().root.size = Vector2i(800, 700); holder = PanelContainer.new(); holder.theme = Kit.theme(); add_child(holder); holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); holder.size = Vector2(700, 650)
	Settings.binds.clear(); InputSetup.apply(); await frames(2)
	print("keys"); await open_page(1)
	var b := slot("Jump", 0); await bring(b); click(center(b)); await frames(2); ok("asks for a key: " + b.text, b.text.begins_with("Press a key"))
	key(KEY_F); key(KEY_F, false); await frames(5); ok("jump is F: " + str(InputSetup.binds("jump", 0)), InputSetup.binds("jump", 0) == ["k:F"]); ok("button shows F", slot("Jump", 0).text == "F")
	b = slot("Jump", 1); await bring(b); click(center(b)); await frames(2); mouse(Vector2(300, 300), MOUSE_BUTTON_XBUTTON1, true); await frames(5); ok("second slot takes a mouse button: " + str(InputSetup.binds("jump", 0)), InputSetup.binds("jump", 0) == ["k:F", "m:8"])
	b = slot("Jump", 0); await bring(b); click(center(b)); await frames(2); key(KEY_E); await frames(5); ok("E moves from the ability to jump: %s %s %s %s" % [page._notice.text, page._notice.visible, InputSetup.binds("ability", 0), InputSetup.binds("jump", 0)], InputSetup.binds("ability", 0).is_empty() and InputSetup.binds("jump", 0)[0] == "k:E" and page._notice.visible)
	b = slot("Reload", 0); await bring(b); click(center(b)); await frames(2); key(KEY_ESCAPE); await frames(5); ok("Esc cancels, page still open", InputSetup.binds("reload", 0) == ["k:R"] and is_instance_valid(page) and page.is_inside_tree())
	b = slot("Next weapon", 0); await bring(b); click(center(b)); await frames(2); key(KEY_DELETE); await frames(5); ok("Delete empties one slot: " + str(InputSetup.binds("swap_gun", 0)), InputSetup.binds("swap_gun", 0) == ["m:5"])
	b = slot("Crouch", 0); await bring(b); click(center(b)); await frames(2); mouse(Vector2(300, 300), MOUSE_BUTTON_LEFT, true); mouse(Vector2(300, 300), MOUSE_BUTTON_LEFT, false); await frames(5); ok("left click can be bound: " + page._notice.text, InputSetup.binds("crouch", 0) == ["m:1"] and InputSetup.binds("fire", 0).is_empty())
	page._on_cancel(); await frames(2); ok("Cancel brings everything back", InputSetup.binds("jump", 0) == ["k:Space"] and InputSetup.binds("fire", 0) == ["m:1"])
	await open_page(1); b = slot("Jump", 0); await bring(b); click(center(b)); await frames(2); key(KEY_F); await frames(5); page._on_save(); await frames(2)
	var e := InputEventKey.new(); e.physical_keycode = KEY_F; e.pressed = true; ok("after Save the game listens to F", InputMap.event_is_action(e, "jump")); e.physical_keycode = KEY_SPACE; ok("and not to Space", not InputMap.event_is_action(e, "jump"))
	Settings.binds.clear(); Settings.load_file(); ok("saved in the file", InputSetup.binds("jump", 0) == ["k:F"])
	await open_page(1); for q: Button in page.find_children("*", "Button", true, false): if q.text == "Reset to default": await bring(q); click(center(q)); break
	await frames(4); ok("reset button", InputSetup.binds("jump", 0) == ["k:Space"]); page._on_save()
	print("controller"); await open_page(2); b = slot("Reload", 0); await bring(b); click(center(b)); await frames(2); var j := InputEventJoypadButton.new(); j.button_index = JOY_BUTTON_RIGHT_SHOULDER; j.pressed = true; get_viewport().push_input(j, true); await frames(5); ok("reload on RB: " + str(InputSetup.binds("reload", 1)), InputSetup.binds("reload", 1) == ["b:10"])
	b = slot("Jump", 1); await bring(b); click(center(b)); await frames(2); var a := InputEventJoypadMotion.new(); a.axis = JOY_AXIS_TRIGGER_LEFT; a.axis_value = 0.9; get_viewport().push_input(a, true); await frames(5); ok("trigger can be used: " + page._notice.text, InputSetup.binds("jump", 1) == ["b:0", "a:4+"] and InputSetup.binds("aim", 1).is_empty()); page._on_cancel()
	print("wheel"); await open_page(0); var sc := page._holder.get_child(0) as ScrollContainer; var list: OptionButton = page.find_children("*", "OptionButton", true, false)[0]; var was := list.selected; var top := sc.scroll_vertical
	for i in 3: mouse(center(list), MOUSE_BUTTON_WHEEL_DOWN, true); mouse(center(list), MOUSE_BUTTON_WHEEL_DOWN, false)
	await frames(3); ok("wheel over the resolution list scrolls the page (%d -> %d)" % [top, sc.scroll_vertical], list.selected == was and sc.scroll_vertical > top)
	sc.scroll_vertical = 220; await frames(3); var sl: HSlider = null; for q: HSlider in page.find_children("*", "HSlider", true, false): if sc.get_global_rect().has_point(center(q)): sl = q; break
	var v := sl.value; top = sc.scroll_vertical; for i in 3: mouse(center(sl), MOUSE_BUTTON_WHEEL_UP, true); mouse(center(sl), MOUSE_BUTTON_WHEEL_UP, false)
	await frames(3); ok("wheel over a slider scrolls the page (%d -> %d), value stays %s" % [top, sc.scroll_vertical, v], sl.value == v and sc.scroll_vertical < top)
	print("resolutions offered: ", range(list.item_count).map(func(i: int) -> String: return list.get_item_text(i)))
	page._on_cancel(); print("failed: ", fails); get_tree().quit()
