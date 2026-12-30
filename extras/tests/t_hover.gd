extends "res://extras/tests/t_pad.gd"
# With a controller, nothing lights up because the mouse pointer happens to rest there: the class in the middle did, until
# 0.9.92. With a window: xvfb-run ... boot.gd -- --node=res://extras/tests/t_hover.gd
func hovered(p: ClassPicker) -> Array:
	return range(p._cards.size()).filter(func(i: int) -> bool: return p._cards[i].is_hovered())
## The pointer rests here. Like the real thing: it moves there a little before.
func point(to: Vector2) -> void:
	for back in [6.0, 0.0]:
		var e := InputEventMouseMotion.new(); e.position = to - Vector2(back, 0); e.global_position = e.position; e.relative = Vector2(6, 0); Input.parse_input_event(e)
func go() -> void:
	quick()
	main = load("res://main.tscn").instantiate(); add_child(main); await frames(8); nav = PadNav.live
	for q: Array in [["window_mode", 0], ["quality", 0], ["shadows", 0], ["antialiasing", 0], ["resolution", 144], ["player_name", "Tester"], ["news_seen", About.version()]]: Settings.values[q[0]] = q[1]
	preload("res://extras/tests/progress_lab.gd").everything(); var defs := ClassDef.load_all()
	main.menu.visible = false; main.overlay_layer.visible = true
	for round_ in 3:
		await tap(JOY_BUTTON_DPAD_LEFT) # a controller is in use
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		await frames(6)
		var p := ClassPicker.create(defs, 0, 0, 0) if round_ < 2 else ClassPicker.create(defs, 1, 4, 0)
		main._open_overlay(p)
		await frames(1); point(get_viewport().get_visible_rect().size / 2.0) # the system puts it into the middle of the window
		await frames(3)
		if round_ == 1: # somebody bumped the mouse, then went on with the controller
			point(p._cards[2].get_global_transform_with_canvas() * (p._cards[2].size * 0.5)); await frames(4)
		await frames(6)
		for i in 5:
			await tap(JOY_BUTTON_DPAD_RIGHT, 4); await tap(JOY_BUTTON_A, 4)
			ok("round %d: class %d picked, nothing else lights up: %s" % [round_, p._current, hovered(p)], hovered(p).is_empty())
		point(p._cards[2].get_global_transform_with_canvas() * (p._cards[2].size * 0.5 + Vector2(20, 0))); await frames(6)
		point(p._cards[2].get_global_transform_with_canvas() * (p._cards[2].size * 0.5)); await frames(6)
		ok("round %d: with the mouse it does: %s" % [round_, hovered(p)], hovered(p) == [2])
		main._close_overlay()
		await frames(4)
	print("failed: ", fails); main._quit()
