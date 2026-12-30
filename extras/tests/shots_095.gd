extends "res://extras/tests/shots_093.gd"
# The spawn screen, the big map, the spawn radar, the Character tab. --out=folder [--map=creekside] [--scale=1.4] [--first=1]
var fails := 0
func ok(what: String, good: bool) -> void: print("  ", "ok   " if good else "FAIL ", what); if not good: fails += 1
class Lurker extends Node: # puts enemies next to our spawn, just outside of the radar, and a marked one
	var c: GameClient; var at: Array[Vector3] = []
	func _process(_d: float) -> void:
		if not is_instance_valid(c): return
		var n := 0
		for r: RemotePlayer in c.remotes.values():
			if r.team == c.my_team() or r.kit == null: continue
			r.shown = n < at.size(); r.shown_flags &= ~Protocol.F_MARKED
			if n < at.size(): r.shown_pos = at[n]
			if n == 2: r.shown_flags |= Protocol.F_MARKED
			n += 1
func put(all: Dictionary) -> void: for k: String in all: Settings.values[k] = all[k]
func key(k: Key) -> void:
	for d: bool in [true, false]: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = d; Input.parse_input_event(e); await get_tree().process_frame
	await wait(0.3)
func pad(b: JoyButton) -> void:
	for d: bool in [true, false]: var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = d; Input.parse_input_event(e); await get_tree().process_frame; await get_tree().process_frame
	await wait(0.3)
func click(at: Vector2) -> void:
	var v := get_viewport(); var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; v.push_input(m, true); await wait(0.1)
	for d: bool in [true, false]: var e := InputEventMouseButton.new(); e.position = at; e.global_position = at; e.button_index = MOUSE_BUTTON_LEFT; e.pressed = d; v.push_input(e, true); await get_tree().process_frame
	await wait(0.2)
func _ready() -> void:
	out = arg("out", "/tmp/s95"); DirAccess.make_dir_recursive_absolute(out); var id := arg("map", "creekside")
	put({"window_mode": 0, "quality": 0, "shadows": 0, "antialiasing": 0, "resolution": int(arg("res", "360")), "player_name": "Tester", "news_seen": "99", "host_score": 0, "host_score_creekside": 0, "host_minutes": 0, "host_bot_fill": 8, "host_bot_fill_creekside": 12, "host_team_size_creekside": 12, "host_off": "city" if id != "city" else "creekside", "host_last": "", "ui_scale": float(arg("scale", "1.0")), "host_who": 0, "fps_limit": 0, "minimap": true, "minimap_shape": 0, "minimap_turns": false, "minimap_size": 200.0, "show_net": true, "look": 3, "number": 42})
	main = load("res://main.tscn").instantiate(); add_child(main); await wait(1.0); var lab := preload("res://extras/tests/progress_lab.gd")
	if arg("first", "") == "": lab.everything()
	else: lab.somebody_new()
	quick = true; RenderingServer.render_loop_enabled = false; main._start_game(main.Mode.PRACTICE); var t := Time.get_ticks_msec()
	while (main.client == null or main.client.status != GameClient.Status.PLAYING or not main.overlay is ClassPicker) and Time.get_ticks_msec() - t < 90000: await wait(0.2)
	await wait(1.5); var c: GameClient = main.client; var p: ClassPicker = main.overlay; await shot("1_spawn_screen")
	if arg("first", "") != "": main._quit(); return
	var homes := c.spawns_of(c.my_team()); ok("three spawns, A in the north: %s" % [homes.map(func(h: GameClient.SpawnHome) -> String: return "%s %s #%d" % [h.title, h.at.snapped(Vector3.ONE), h.which])], homes.size() == 3 and homes[0].at.z < homes[1].at.z and homes[1].at.z < homes[2].at.z)
	await key(KEY_3); ok("3 picks Tucker", p._current == 2); var k := p._map.get_global_transform_with_canvas(); await click(k * p._map._to_view(homes[2].at)); ok("a click on C only picks it", p._map.picked == homes[2].which and not c.alive and p._spawns.get_item_text(p._spawns.selected) == homes[2].title); await shot("2_c_picked")
	p._spawns.show_popup(); await wait(0.3); await shot("3_list"); p._spawns.get_popup().hide()
	await click(p._deploy.get_global_transform_with_canvas() * (p._deploy.size * 0.5)); await wait(1.5); ok("Deploy: in at C", c.alive and c.state.pos.distance_to(homes[2].at) < 14.0 and main.overlay == null)
	c.ask_respawn(); await wait(6.0); ok("the next life starts there too (%.0f m)" % c.state.pos.distance_to(homes[2].at), c.alive and c.state.pos.distance_to(homes[2].at) < 14.0)
	await key(KEY_C); p = main.overlay; ok("it's still picked", p._map.picked == homes[2].which); p._pick_spawn(homes[0].which); await key(KEY_ENTER); await wait(1.5); ok("at home another spawn counts at once (%.0f m)" % c.state.pos.distance_to(homes[0].at), c.alive and c.state.pos.distance_to(homes[0].at) < 14.0)
	var l := Lurker.new(); l.c = c; l.process_priority = 5000; var side := signf(homes[1].at.x); var far := MapPlan.of(c.map_path).area.size.x * 0.1
	l.at = [homes[1].at + Vector3(-side * (far - 1.0), 0, 0), homes[1].at + Vector3(-side * (far + 6.0), 0, 0), Vector3(0, 0.2, 0), homes[0].at + Vector3(-side * 6.0, 0, 3.0)]; add_child(l); await wait(0.3)
	ok("the radar reaches %.1f m" % far, c.near_our_spawn(l.at[0]) and not c.near_our_spawn(l.at[1]) and c.near_our_spawn(l.at[3])); c.mark_on_map(Vector3(20, 0, 10)); await wait(0.6); ok("a mark from the map", c.squad_marks.size() == 1); await shot("4_game")
	await key(KEY_M); ok("M opens the map", main.overlay is BigMap); await shot("5_big_map"); await key(KEY_M); ok("and closes it", main.overlay == null)
	await key(KEY_C); p = main.overlay; await shot("6_with_radar"); await pad(JOY_BUTTON_RIGHT_SHOULDER); await pad(JOY_BUTTON_RIGHT_SHOULDER); ok("RB goes to the next class: %d" % p._current, p._current == 4); await shot("7_controller")
	await pad(JOY_BUTTON_Y); ok("Y: weapons", p._on_top != null); var w := p.find_children("*", "WeaponsPage", true, false); var page: WeaponsPage = p._on_top.find_children("*", "", true, false).filter(func(x: Node) -> bool: return x is WeaponsPage)[0]
	for b: Button in page.find_children("*", "Button", true, false): if b.text.begins_with("Character") or b.find_children("*", "Label", true, false).any(func(x: Label) -> bool: return x.text == "Character"): b.pressed.emit(); break
	await wait(0.5); await shot("8_character"); await pad(JOY_BUTTON_START); ok("Start saves", p._on_top == null);
	await pad(JOY_BUTTON_X); await wait(0.5); ok("X deploys", main.overlay == null); await pad(JOY_BUTTON_DPAD_RIGHT); ok("D-pad right: map", main.overlay is BigMap); await pad(JOY_BUTTON_B); ok("B closes it", main.overlay == null)
	print("failed: ", fails); main._quit()
