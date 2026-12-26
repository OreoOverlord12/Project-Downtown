extends Node
# The Stats page driven by pretend mouse, wheel, keys and controller. Needs pages in /tmp/bal (new0). Works without a window.
var main: Node; var fails := 0; const DIR := "user://logbook"
func ok(what: String, good: bool) -> void:
	print("  ", "ok   " if good else "FAIL ", what); if not good: fails += 1
func frames(n: int) -> void: for i in n: await get_tree().process_frame
func mouse(at: Vector2, b: MouseButton, down: bool) -> void:
	var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; get_viewport().push_input(m, true)
	var e := InputEventMouseButton.new(); e.position = at; e.global_position = at; e.button_index = b; e.pressed = down; e.factor = 1.0; get_viewport().push_input(e, true)
func click(c: Control) -> void: var at := c.get_global_rect().get_center(); mouse(at, MOUSE_BUTTON_LEFT, true); await frames(1); mouse(at, MOUSE_BUTTON_LEFT, false); await frames(2)
func wheel(at: Vector2, n: int, down := true) -> void:
	for i in n: mouse(at, MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP, true); mouse(at, MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP, false); await frames(1)
func pad(b: JoyButton) -> void:
	for d: bool in [true, false]: var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = d; e.pressure = 1.0 if d else 0.0; Input.parse_input_event(e); await frames(2)
func stick(v: float) -> void: var e := InputEventJoypadMotion.new(); e.axis = JOY_AXIS_RIGHT_Y; e.axis_value = v; Input.parse_input_event(e)
func texts(n: Node) -> String: return " | ".join(n.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
func button(root: Node, text: String) -> Button:
	for b: Button in root.find_children("*", "Button", true, false): if b.text == text and b.is_visible_in_tree(): return b
	return null
func page() -> StatsPage:
	for c in main.menu._holder.get_children(): if c is StatsPage: return c
	return null
func settle() -> void:
	await frames(3)
	while page()._step != StatsPage.Step.READY or (page()._heat != null and page()._heat_at < page()._chosen.size()): await frames(1)
	await frames(3)
func wipe() -> void: for f in LogBook.files(): DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
func put(name: String, text: String) -> void: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR)); var f := FileAccess.open(DIR + "/" + name, FileAccess.WRITE); f.store_string(text); f.close()
func fill(copies: int) -> int:
	var n := 0; var src := []; for f in DirAccess.get_files_at("/tmp/bal"): if f.begins_with("new0_"): src.append(FileAccess.get_file_as_string("/tmp/bal/" + f))
	for k in copies: for s: String in src: put("2026-12-%02d_%05d.json" % [1 + k % 28, n], s.replace("\"when\":", "\"when\":%d,\"was\":" % (int(Time.get_unix_time_from_system()) - n * 5000)).replace("\"match\":\"", "\"match\":\"%d_" % k)); n += 1
	return n
func _ready() -> void:
	Settings.values["window_mode"] = 0; Settings.values["shadows"] = 0; Settings.values["quality"] = 0; Settings.values["resolution"] = 180; Settings.values["antialiasing"] = 0; Settings.values["player_name"] = "Mason"; Settings.values["ui_scale"] = 1.0
	get_window().size = Vector2i(1280, 720); main = load("res://main.tscn").instantiate(); add_child(main); await frames(10); wipe()
	print("empty logbook"); await click(button(main.menu, "Stats")); await settle(); ok("says so: " + texts(page()._holder).left(40), texts(page()._holder).begins_with("No matches yet")); ok("no choices at the top", page()._filters.get_child_count() == 0)
	await click(button(page(), "Kills")); await click(button(page(), "Heat map")); await click(button(page(), "Players")); ok("other tabs are fine too", texts(page()._holder).begins_with("No matches yet"))
	await click(button(page(), "Save logbook to a file")); ok("saving an empty one: " + page()._notice.text, page()._notice.text.begins_with("Saved as")); await click(button(page(), "Back")); ok("Back leads home", page() == null and button(main.menu, "Quick Match") != null); StatsPage._tab = 0
	print("damaged files"); put("a_broken.json", "{\"format\":1,\"match\":"); put("b_text.json", "hello"); put("c_other.json", "{\"format\":99}"); put("d_list.json", "[1,2,3]"); put("e_half.json", "{\"format\":1,\"when\":1,\"game\":\"0.5.0\",\"map\":\"res://maps/city.tscn\",\"classes\":[\"Jim\"],\"players\":[[\"AAAABBBB\",0,0]],\"lives\":[[7,9,0,10,1,1],[0,0,0,600,1,1]],\"deaths\":[[1,55,0,0,0,0,0,0,0,0,0,0,0],[1,0,0,0,0,0]],\"specials\":[[9,9,9]],\"places_size\":120,\"places\":\"notbase64!!\"}")
	put("f_oldmap.json", "{\"format\":1,\"when\":1,\"game\":\"0.5.0\",\"map\":\"res://maps/gone.tscn\",\"classes\":[\"Jim\",\"Zed\"],\"players\":[[\"AAAABBBB\",0,0]],\"lives\":[[0,1,0,600,1,1]],\"deaths\":[],\"specials\":[]}")
	await click(button(main.menu, "Stats")); await settle(); ok("only the readable ones count: %d" % page()._pages.size(), page()._pages.size() == 2); for t: String in ["Kills", "Weapons", "Heat map", "Players", "Classes"]: await click(button(page(), t)); await settle()
	ok("still standing", page() != null); await click(button(page(), "Back")); wipe()
	print("nineteen matches"); var n := fill(1); await click(button(main.menu, "Stats")); await settle(); ok("%d matches: %s" % [n, page()._summary.text], page()._summary.text.begins_with("%d matches" % n)); var p := page()
	ok("table has all classes", ["All classes", "Jim", "Bob", "Tucker", "James", "Carl", "RC car", "Dash", "Decoys", "Hellfire", "Molotov"].all(func(t: String) -> bool: return texts(p._holder).contains(t))); ok("no nicknames anywhere", not texts(p).contains("Mason") and not texts(p).contains("[bot]"))
	print("wheel"); await click(button(p, "Kills")); await settle(); get_window().content_scale_factor = 1.4; await frames(6); var drops: Array = p.find_children("*", "OptionButton", true, false); var before := drops.map(func(o: OptionButton) -> int: return o.selected)
	for o: OptionButton in drops: await wheel(o.get_global_rect().get_center(), 4); await wheel(o.get_global_rect().get_center(), 3, false)
	ok("wheel over a dropdown changes nothing: %s" % [before], drops.map(func(o: OptionButton) -> int: return o.selected) == before and not drops.any(func(o: OptionButton) -> bool: return o.get_popup().visible))
	p._scroll.scroll_vertical = 0; await wheel(p._scroll.get_global_rect().get_center(), 5); ok("wheel over the tables scrolls: %d" % p._scroll.scroll_vertical, p._scroll.scroll_vertical > 50); var at := p._scroll.scroll_vertical
	await click(button(p, "Heat map")); await settle(); get_window().content_scale_factor = 1.7; await frames(6); p._scroll.scroll_vertical = 0; await frames(2); print("     bar ", p._scroll.get_v_scroll_bar().max_value, " of ", p._scroll.get_v_scroll_bar().page, " view ", p._view.get_global_rect(), " scroll area ", p._scroll.get_global_rect()); await wheel(p._view.get_global_rect().position + Vector2(60, 20), 4); print("     under it: ", get_viewport().gui_get_hovered_control()); ok("and over the map: %d" % p._scroll.scroll_vertical, p._scroll.scroll_vertical > 20); await wheel(button(p, "Tucker").get_global_rect().get_center(), 3, false); ok("and over the buttons: %d" % p._scroll.scroll_vertical, p._scroll.scroll_vertical < 60)
	get_window().content_scale_factor = 1.0; await frames(6)
	print("choices"); if "--short" in OS.get_cmdline_user_args(): main._quit(); return
	await click(button(p, "Classes")); await settle(); var first := texts(p._holder); await click(button(p, "Bots")); await settle(); ok("bots show something else", texts(p._holder) != first and texts(p._holder).contains("All bots together")); await click(button(p, "Real players")); await settle(); ok("and back", texts(p._holder) == first)
	for i in 4: p._draw_filters(); await frames(2); drops = p.find_children("*", "OptionButton", true, false); (drops[0] as OptionButton).select(i); (drops[0] as OptionButton).item_selected.emit(i); await settle(); print("     ", StatsPage.SPANS[i][0], ": ", p._summary.text, " ", texts(p._holder).left(30))
	(p.find_children("*", "OptionButton", true, false)[0] as OptionButton).item_selected.emit(0); await settle(); ok("all time again", texts(p._holder) == first)
	await click(button(p, "Players")); await settle(); var code: Button = null; for b: Button in p._holder.find_children("*", "Button", true, false): if code == null: code = b
	var name := code.text; await click(code); await settle(); ok("clicking %s shows only them" % name, texts(p._holder).contains("Player " + name) and StatsPage._tab == 0); (p.find_children("*", "OptionButton", true, false)[-1] as OptionButton).item_selected.emit(0); await settle(); ok("everyone again", texts(p._holder) == first)
	print("heat map"); await click(button(p, "Heat map")); await settle(); var seen := {}
	for w: String in ["Time spent", "Paths they take", "Kills made", "Deaths"]:
		await click(button(p, w)); for f: String in ["Upstairs", "Ground floor"]: await click(button(p, f)); await frames(2); var img := (p._view._heat.texture as ImageTexture).get_image(); seen[w + f] = hash(img.get_data())
		var m := InputEventMouseMotion.new(); m.position = p._view.get_global_rect().position + p._view._picture.size * Vector2(0.45, 0.42); m.global_position = m.position; get_viewport().push_input(m, true); await frames(2); print("     ", w, ": ", p._here.text)
	ok("eight different pictures", seen.values().size() == 8 and seen.values().all(func(h: int) -> bool: return seen.values().count(h) == 1)); for c: String in ["Jim", "Bob", "Tucker", "James", "Carl", "All classes"]: await click(button(p, c))
	ok("upstairs shares: " + p._upstairs.text.replace("\n", " "), p._upstairs.text.contains("James"))
	print("controller"); InputSetup.using_pad = true; button(p, "Back").grab_focus(); var been := {}; for i in 14: await pad(JOY_BUTTON_DPAD_DOWN); var f := get_viewport().gui_get_focus_owner(); if f != null: been[(f as Button).text] = 1
	print("     down: ", been.keys()); ok("gets from the top into the page", been.size() >= 4); for i in 10: await pad(JOY_BUTTON_DPAD_RIGHT); var f2 := get_viewport().gui_get_focus_owner(); if f2 != null: been[(f2 as Button).text] = 1
	button(p, "Classes").grab_focus(); await pad(JOY_BUTTON_DPAD_RIGHT); await pad(JOY_BUTTON_A); await settle(); ok("A opens a tab: Kills", StatsPage._tab == 1); var fo := get_viewport().gui_get_focus_owner(); ok("and stays on it: %s" % (fo.text if fo else "nothing"), fo != null and fo.text == "Kills")
	get_window().content_scale_factor = 1.4; await frames(6); p._scroll.scroll_vertical = 0; stick(0.9); await get_tree().create_timer(0.4).timeout; stick(0.0); await frames(2); ok("right stick scrolls: %d" % p._scroll.scroll_vertical, p._scroll.scroll_vertical > 60); get_window().content_scale_factor = 1.0; await frames(4)
	button(p, "Real players").grab_focus(); await pad(JOY_BUTTON_DPAD_RIGHT); await pad(JOY_BUTTON_A); await settle(); var ff := get_viewport().gui_get_focus_owner(); ok("picking Bots keeps the place: %s, %s" % [ff.text if ff else "nothing", StatsPage._who], ff != null and ff.text == "Bots" and StatsPage._who == LogStats.Who.BOTS); await pad(JOY_BUTTON_DPAD_LEFT); await pad(JOY_BUTTON_A); await settle(); ok("and back", StatsPage._who == LogStats.Who.PEOPLE)
	await pad(JOY_BUTTON_B); await frames(3); ok("B leads back home", page() == null); InputSetup.using_pad = false; StatsPage._tab = 0
	print("saving"); await click(button(main.menu, "Stats")); await settle(); await click(button(page(), "Save logbook to a file")); var path := page()._saved_to; var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)); ok("%s: %d matches, %.1f MB" % [path, data.matches.size(), FileAccess.get_file_as_string(path).length() / 1e6], data.matches.size() == n); ok("no name in it", not FileAccess.get_file_as_string(path).to_lower().contains("mason")); DirAccess.remove_absolute(path); await click(button(page(), "Back")); wipe()
	print("a huge logbook"); n = fill(16); StatsPage._tab = 0; await click(button(main.menu, "Stats")); var worst := 0.0; var t0 := Time.get_ticks_usec(); var t := t0
	while page()._step != StatsPage.Step.READY: await get_tree().process_frame; var now := Time.get_ticks_usec(); worst = maxf(worst, (now - t) / 1e3); t = now
	print("     %d matches: open after %.1f s, longest pause %.0f ms, %s" % [n, (t - t0) / 1e6, worst, page()._summary.text]); ok("never freezes", worst < 120.0)
	worst = 0.0; t0 = Time.get_ticks_usec(); t = t0; StatsPage._tab = StatsPage.HEAT; page()._draw_tabs(); page()._redraw(); await get_tree().process_frame
	while page()._heat_at < page()._chosen.size(): await get_tree().process_frame; var now := Time.get_ticks_usec(); worst = maxf(worst, (now - t) / 1e3); t = now
	print("     heat map after %.1f s, longest pause %.0f ms; memory %.0f MB" % [(t - t0) / 1e6, worst, OS.get_static_memory_usage() / 1e6]); ok("nor there", worst < 160.0); wipe(); StatsPage._tab = 0
	print("failed: ", fails); main._quit()
