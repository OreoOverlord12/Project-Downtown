extends Node
# The menus with a controller only: on every page something is always selected, everything can be reached, holding
# goes on, the ends lead around to the other side. Then thousands of random presses. --pics=folder takes pictures,
# --presses=2000, --seed=1, --only=home,host takes only these pages
var main: Node; var fails := 0; var pics := ""; var nav: PadNav; var said := {}
func ok(w: String, c: bool) -> void: fails += int(not c); print(("ok   " if c else "FAIL ") + w)
func opt(n: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--%s=" % n): return a.get_slice("=", 1)
	return d
func frames(n: int) -> void: for i in n: await get_tree().process_frame
func button(b: int, on: bool) -> void: var e := InputEventJoypadButton.new(); e.device = 0; e.button_index = b as JoyButton; e.pressed = on; e.pressure = float(on); Input.parse_input_event(e)
func tap(b: int, after := 3) -> void: button(b, true); await frames(1); button(b, false); await frames(after)
func stick(x: float, y: float) -> void:
	for q: Array in [[JOY_AXIS_LEFT_X, x], [JOY_AXIS_LEFT_Y, y]]: var e := InputEventJoypadMotion.new(); e.device = 0; e.axis = q[0]; e.axis_value = q[1]; Input.parse_input_event(e)
func on() -> Control: return nav._selected()
func called(c: Control) -> String:
	if c == null or not is_instance_valid(c): return "-"
	var t: String = c.text if c is Button or c is LineEdit else ""
	if t == "": for l: Label in c.find_children("*", "Label", true, false): t = l.text; break
	return "%s '%s'" % [c.get_class(), t if t != "" else c.tooltip_text]
func shot(n: String) -> void:
	if pics == "": return
	for v: SubViewport in get_tree().root.find_children("*", "SubViewport", true, false): v.disable_3d = false
	RenderingServer.render_loop_enabled = true; await get_tree().create_timer(0.25).timeout; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pics, n]); RenderingServer.render_loop_enabled = false
	for v: SubViewport in get_tree().root.find_children("*", "SubViewport", true, false): v.disable_3d = true
## Without a graphics card the pictures of people and guns take forever, and they only matter for shot()
func quick() -> void: get_viewport().disable_3d = true; get_tree().node_added.connect(func(n: Node) -> void: if n is SubViewport: (n as SubViewport).disable_3d = true); RenderingServer.render_loop_enabled = false; var w := Watch.new(); w.test = self; OS.add_logger(w)
## Says where a warning or an error comes from.
class Watch:
	extends Logger
	var test: Node
	func _log_error(_f: String, _file: String, _line: int, code: String, why: String, _n: bool, _type: int, back: Array[ScriptBacktrace]) -> void:
		test.told.call_deferred(why if why != "" else code, "" if back.is_empty() else back[0].format())
var trail: Array[String] = []; var tells := 0
func told(what: String, where: String) -> void: tells += 1; if tells < 9: print("  !!  ", what, " ", where, " after ", " | ".join(trail))
func offer(v: String) -> Updater.Offer: var o := Updater.Offer.new(); o.version = v; o.size = 171000000; return o
func btn(t: String) -> Button:
	for b in nav._all(): if b is Button and (b as Button).text == t: return b
	return null

## One page: is something selected, does everything get reached, do the ends lead around?
func look_at(n: String, more_presses := 260) -> void:
	await frames(6); var began := Time.get_ticks_msec(); var drawn := Engine.get_frames_drawn(); var ticks := Engine.get_process_frames()
	ok("%s: something is selected (%s)" % [n, called(on())], on() != null)
	if on() == null: return
	await tap(JOY_BUTTON_DPAD_DOWN); await shot(n)
	# down, down, down: it has to come back to where it was, and never stop
	for way: int in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP]:
		var first := on(); var stuck := 0; var back := false; var lost := 0; var count := 0; var path: Array[String] = []; var tops := 0; var before_y := -1.0
		for i in 260:
			var was := on(); var rolled := nav._pages().map(func(s: ScrollContainer) -> int: return s.scroll_vertical)
			await tap(way, 2); count += 1
			if on() == null: lost += 1; continue
			if path.size() < 40: path.append(called(on()))
			var y := nav._place(on()).position.y
			if (y < before_y - 60.0) == (way == JOY_BUTTON_DPAD_DOWN) and before_y >= 0.0: tops += 1
			before_y = y
			if on() == was and nav._pages().map(func(s: ScrollContainer) -> int: return s.scroll_vertical) == rolled and nav._glides.is_empty(): stuck += 1
			if on() == first and i > 0: back = true; break
		var single := nav._all().filter(func(c: Control) -> bool: return not nav._beside(on(), c, Vector2i.DOWN) and c != on()).is_empty() if on() != null else false
		if not back or lost > 0 or (stuck > 0 and not single): print("      ", " > ".join(path))
		ok("%s: %s comes around after %d (stuck %d, lost %d%s)" % [n, "down" if way == JOY_BUTTON_DPAD_DOWN else "up", count, stuck, lost, ", nothing else above or below" if single else ""], (back or single) and lost == 0 and (stuck == 0 or single))
	# everything reached?
	var seen := {}; var all := nav._all(); var rng := RandomNumberGenerator.new(); rng.seed = 5
	for i in more_presses:
		if on() != null: seen[on().get_instance_id()] = true
		if i % 20 == 0 and all.all(func(c: Control) -> bool: return is_instance_valid(c) and seen.has(c.get_instance_id())): break
		# mostly towards something that hasn't been reached yet
		var way: int = [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT][rng.randi() % 4]
		var goal: Control = null
		for c in all: if is_instance_valid(c) and not seen.has(c.get_instance_id()): goal = c; break
		if goal != null and on() != null and rng.randf() < 0.75:
			var d := nav._place(goal).get_center() - nav._place(on()).get_center()
			if absf(d.y) > 24.0: way = JOY_BUTTON_DPAD_DOWN if d.y > 0 else JOY_BUTTON_DPAD_UP
			else: way = JOY_BUTTON_DPAD_RIGHT if d.x > 0 else JOY_BUTTON_DPAD_LEFT
		if on() is Slider and way in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]: way = JOY_BUTTON_DPAD_DOWN
		await tap(way, 1)
	var missed := all.filter(func(c: Control) -> bool: return is_instance_valid(c) and c.is_inside_tree() and not seen.has(c.get_instance_id()))
	ok("%s (%.1f s, %d frames, %d drawn): %d of %d things can be reached%s" % [n, (Time.get_ticks_msec() - began) / 1000.0, Engine.get_process_frames() - ticks, Engine.get_frames_drawn() - drawn, all.size() - missed.size(), all.size(), "" if missed.is_empty() else ", not: " + ", ".join(missed.map(called))], missed.is_empty())

func pages() -> Dictionary:
	var m: MainMenu = main.menu
	var u: Updater = main.updater
	var list := {
		"home": m.show_home, "news": m.show_news, "host": m.show_host, "practice": m.show_practice, "join": m.show_join, "join_failed": m.show_join.bind("The host isn't there."), "name": m.ask_name.bind(func() -> void: pass),
		"update": m.show_update.bind("0.9.92", Updater.Get.BETA), "update_failed": func() -> void: m.show_update("0.9.92"); m.update_failed("No internet."), "connecting": m.show_connecting.bind("Connecting..."), "weapons": m.show_weapons, "stats": m.show_stats}
	for i in SettingsPage.TABS.size(): list["settings%d" % i] = func() -> void: SettingsPage._tab = i; m.show_settings()
	for i in StatsPage.TABS.size(): list["stats%d" % i] = func() -> void: StatsPage._tab = i; m.show_stats()
	return list

func _ready() -> void:
	pics = opt("pics", ""); go.call_deferred()
func go() -> void:
	quick()
	for f in DirAccess.get_files_at("/tmp/bal"): # some matches for the stats
		if f.begins_with("new0_") and f.length() < 12: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LogBook.FOLDER)); DirAccess.copy_absolute("/tmp/bal/" + f, ProjectSettings.globalize_path(LogBook.FOLDER + "/" + f))
	var u := Updater.new(); add_child(u); u.busy = true; u.latest = offer("0.9.2"); u.beta = offer("0.9.99"); u.beta_state = Updater.BetaState.THERE
	BetaBackup.make()
	main = load("res://main.tscn").instantiate(); add_child(main); await frames(8); nav = PadNav.live; main.updater = u; u.wanted.connect(main._get_version); u.beta_checked.connect(main._note_beta)
	Settings.values["player_name"] = "Tester"; Settings.values["news_seen"] = About.version(); Settings.values["fps_limit"] = 0; Settings.values["sync"] = 0; Settings.apply()
	for s: Signal in [main.menu.quit, main.menu.quick, main.menu.practice, main.menu.host, main.menu.join, main.menu.start_update]:
		for c in s.get_connections(): s.disconnect(c.callable)
		s.connect(func(..._a: Array) -> void: said[s.get_name()] = int(said.get(s.get_name(), 0)) + 1)
	var only := opt("only", "").split(",", false); var list := pages()
	# nothing shows until a controller is used, then the first press only shows where we are
	main.menu.show_home(); await frames(4); ok("no frame without a controller", not nav._clip.visible)
	var first := on(); await tap(JOY_BUTTON_DPAD_DOWN); ok("the first press only shows the frame", on() == first and nav._clip.visible)
	await tap(JOY_BUTTON_DPAD_DOWN); ok("the second one moves on (%s)" % called(on()), on() != first)
	# the bug: Settings > Updates > Download beta, and after that nothing worked any more
	if only.is_empty() or "beta" in only:
		main.menu.show_settings(); await frames(5); for i in 5: await tap(JOY_BUTTON_RIGHT_SHOULDER, 5)
		ok("RB goes through the tabs to Updates (%d), selected: %s" % [SettingsPage._tab, called(on())], SettingsPage._tab == 5 and on() != null)
		main.menu.show_home(); SettingsPage._tab = 0; await frames(3); btn("Settings").grab_focus(); await tap(JOY_BUTTON_A, 6); ok("A opens the settings, a tab is selected: %s" % called(on()), on() is Button and (on() as Button).text == "Picture")
		for i in 5: await tap(JOY_BUTTON_DPAD_RIGHT)
		await tap(JOY_BUTTON_A, 6); ok("A on the tab Updates keeps the selection there: %s" % called(on()), on() is Button and (on() as Button).text == "Updates" and SettingsPage._tab == 5)
		await frames(3); u.beta_state = Updater.BetaState.THERE; u.beta_checked.emit(); await frames(3)
		await tap(JOY_BUTTON_DPAD_DOWN); ok("down from there: %s" % called(on()), on() is Button and (on() as Button).text == "Download beta"); await shot("download_beta")
		u.beta_state = Updater.BetaState.LOOKING; u.beta_checked.emit(); await frames(4); ok("while it looks for betas something else is selected: %s" % called(on()), on() != null)
		u.beta_state = Updater.BetaState.THERE; u.beta_checked.emit(); await frames(4); await tap(JOY_BUTTON_DPAD_UP); btn("Download beta").grab_focus(); await frames(3)
		await tap(JOY_BUTTON_A, 4); ok("A asks first: %s" % called(on()), nav._all().size() == 2 and on() != null); await shot("ask_beta")
		await get_tree().create_timer(0.4).timeout; await tap(JOY_BUTTON_DPAD_RIGHT); ok("right: %s" % called(on()), (on() as Button).text == "Download"); await tap(JOY_BUTTON_A, 8); ok("download page: %s" % called(on()), main.menu.on_update_page() and on() != null); await shot("downloading")
		for part in 5: main.menu.update_progress(part * 0.2, "Downloading..."); await frames(3)
		ok("while it downloads: %s" % called(on()), on() != null); await tap(JOY_BUTTON_B, 6); ok("B goes back: %s, %s" % [main.menu._page, called(on())], main.menu.on_home() and on() != null)
	for n: String in list:
		if not only.is_empty() and n not in only: continue
		(list[n] as Callable).call(); await get_tree().create_timer(0.35).timeout
		await look_at(n)
	# holding the stick
	if only.is_empty() or "hold" in only:
		main.menu.show_home(); await frames(4); var steps := 0; var last := on(); var wraps := 0; stick(0.0, 1.0); var until := Time.get_ticks_msec() + 3200
		while Time.get_ticks_msec() < until:
			await frames(1)
			if on() != last: steps += 1; wraps += int(nav._place(on()).position.y < nav._place(last).position.y); last = on()
		stick(0.0, 0.0); await frames(3); var rest := on(); await get_tree().create_timer(0.5).timeout
		ok("holding the stick for 3.2 s: %d steps, %d times around, then it stands still" % [steps, wraps], steps >= 14 and wraps >= 1 and on() == rest)
	# lists, text fields, the color wheel
	if only.is_empty() or "fields" in only:
		SettingsPage._tab = 0; main.menu.show_settings(); await frames(6); var list_button: OptionButton = main.menu.find_children("*", "OptionButton", true, false)[0]; list_button.grab_focus(); await frames(3)
		await tap(JOY_BUTTON_A, 5); ok("A on a list opens it as a window, the current one is selected: %s" % called(on()), on() is Button and (on() as Button).text == list_button.get_item_text(list_button.selected)); await shot("list")
		await tap(JOY_BUTTON_DPAD_DOWN); await tap(JOY_BUTTON_A, 5); ok("picked: %s, back on the list: %s" % [list_button.get_item_text(list_button.selected), called(on())], list_button.selected == 1 and on() == list_button)
		await tap(JOY_BUTTON_B, 5); ok("B asks because something changed: %s" % called(on()), btn("Don't save") != null); await get_tree().create_timer(0.4).timeout; await shot("ask_save"); btn("Don't save").grab_focus(); await frames(2); await tap(JOY_BUTTON_A, 6); ok("not saved, home, on the button they came from: %s" % called(on()), main.menu.on_home() and Settings.num("resolution") == 0.0 and (on() as Button).text == "Settings")
		main.menu.show_join(); Settings.put("join_address", ""); main.menu.show_join(); await frames(6); ok("the field for the code is selected: %s" % called(on()), on() is LineEdit); await tap(JOY_BUTTON_A, 5); ok("the keyboard is there: %s" % called(on()), btn("Q") != null); await shot("keys")
		for c: String in ["K", "7", "P"]: btn(c).grab_focus(); await frames(2); await tap(JOY_BUTTON_A)
		btn("Q").grab_focus(); await frames(2); await tap(JOY_BUTTON_A); await tap(JOY_BUTTON_X); await look_at("keys", 420); await tap(JOY_BUTTON_START, 6); ok("typed with it: '%s'" % main.menu._join_field.text, main.menu._join_field.text == "K7P" and Settings.text("join_address") == "K7P" and on() != null)
		await tap(JOY_BUTTON_START, 4); ok("Start joins", int(said.get("join", 0)) == 1)
		main.menu.ask_name(func() -> void: said["named"] = 1); await frames(5); await tap(JOY_BUTTON_A, 5); await shot("keys_name"); btn("T").grab_focus(); await frames(2); await tap(JOY_BUTTON_A); btn("o").grab_focus(); await frames(2); await tap(JOY_BUTTON_A); await tap(JOY_BUTTON_Y); await tap(JOY_BUTTON_LEFT_SHOULDER); btn("M").grab_focus(); await frames(2); await tap(JOY_BUTTON_A); await tap(JOY_BUTTON_START, 6); await tap(JOY_BUTTON_START, 6); ok("a name: '%s'" % Settings.text("player_name"), Settings.text("player_name") == "To M" and said.get("named") == 1); Settings.put("player_name", "Tester")
	if only.is_empty() or "news" in only:
		main.menu.show_news(); await frames(6); var s: ScrollContainer = nav._pages()[0]; get_window().size = Vector2i(1280, 720); await frames(3); var long := nav._longest(s); await tap(JOY_BUTTON_DPAD_DOWN, 20); ok("What's new: down scrolls the text (%d of %d)" % [s.scroll_vertical, long], long <= 0.0 or s.scroll_vertical > 0)
	# random presses everywhere
	var rng := RandomNumberGenerator.new(); rng.seed = int(opt("seed", "1")); var lost := 0; var hidden := 0; var presses := int(opt("presses", "1500")); var names := list.keys()
	var what := [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_A, JOY_BUTTON_A, JOY_BUTTON_A, JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_START]
	for i in presses:
		if i % 60 == 0: (list[names[rng.randi() % names.size()]] as Callable).call(); await frames(5)
		if on() is Button and (on() as Button).text in ["Open the download page", "Show it", "Other folder", "Load file", "Run as a server only"]: await tap(JOY_BUTTON_DPAD_UP)
		var b: int = what[rng.randi() % what.size()]; trail.append("%s:%d on %s" % [main.menu._page, b, called(on())]); if trail.size() > 5: trail.pop_front()
		if b == JOY_BUTTON_A and on() is Button and (on() as Button).text in ["Open the download page", "Show it", "Other folder", "Load file", "Run as a server only"]: continue
		await tap(b, 4)
		if on() == null and not nav._all().is_empty(): await frames(4); lost += int(on() == null); if on() == null: print("      lost after ", " | ".join(trail))
		elif on() != null and not nav._clip.visible: hidden += 1; if hidden < 4: print("      no frame after ", " | ".join(trail))
	ok("%d random presses: lost %d times, no frame %d times. Pressed: %s" % [presses, lost, hidden, said], lost == 0 and hidden == 0)
	print("failed: ", fails); get_tree().quit()
