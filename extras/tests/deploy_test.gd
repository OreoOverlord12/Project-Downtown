extends Node
# The class screen and the name question, driven by pretend mouse and keys. Runs without a window too.
var main: Node; var fails := 0
func ok(what: String, good: bool) -> void:
	print("  ", "ok   " if good else "FAIL ", what); if not good: fails += 1
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func frames(n: int) -> void: for i in n: await get_tree().process_frame
func key(k: Key, u := 0) -> void:
	for d: bool in [true, false]: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.unicode = u if d else 0; e.pressed = d; get_viewport().push_input(e, true)
	await frames(3)
func type(t: String) -> void: for c in t: await key(OS.find_keycode_from_string(c.to_upper()), c.unicode_at(0))
func click(c: Control) -> void:
	var at := c.get_global_rect().get_center(); var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; get_viewport().push_input(m, true)
	for d: bool in [true, false]: var e := InputEventMouseButton.new(); e.position = at; e.global_position = at; e.button_index = MOUSE_BUTTON_LEFT; e.pressed = d; get_viewport().push_input(e, true)
	await frames(4)
func button(root: Node, text: String) -> Button:
	for b: Button in root.find_children("*", "Button", true, false): if b.text.begins_with(text) and b.is_visible_in_tree(): return b
	return null
func team_list() -> String:
	var n := [0, 0]; for e: GameClient.Entry in main.client.roster.values(): if e.deployed: n[e.team] += 1
	return "%d v %d" % n
func picker() -> ClassPicker: return main.overlay as ClassPicker
func _ready() -> void:
	get_tree().root.size = Vector2i(1280, 720); main = load("res://main.tscn").instantiate(); add_child(main)
	Settings.values["player_name"] = "Player"; Settings.values["number"] = 17; Settings.values["class_index"] = 0; Settings.values["host_bot_skill"] = 0; await wait(0.6)
	print("name"); await click(button(main.menu, "Practice")); await click(button(main.menu, "Start")); ok("still called Player: asks for a name first (%s)" % main.menu._page, main.client == null and button(main.menu, "Skip") != null)
	await type("Tester"); await click(button(main.menu, "Continue")); await frames(4); ok("typed name is used: " + Settings.text("player_name"), Settings.text("player_name") == "Tester")
	while main.client == null or main.client.status != GameClient.Status.PLAYING or main.overlay == null: await wait(0.1)
	await wait(0.6); var c: GameClient = main.client; var mine: GameClient.Entry = c.roster[c.my_id]
	print("class screen"); ok("not in the match yet, bots play %s" % team_list(), not c.alive and not mine.deployed and team_list() == "6 v 6"); ok("name arrived: " + mine.name, mine.name == "Tester")
	await click(picker()._cards[2]); await wait(0.5); ok("clicking Tucker only selects him: " + picker()._deploy.text, not c.alive and picker()._current == 2)
	await key(KEY_4); ok("4 selects James", picker()._current == 3 and not c.alive); await key(KEY_1); ok("1 selects Jim", picker()._current == 0)
	await key(KEY_ESCAPE); await wait(0.2); ok("Esc before deploying opens the menu", main.overlay is PauseMenu); await key(KEY_ESCAPE); await wait(0.3); ok("and Esc again goes back to the classes", main.overlay is ClassPicker)
	print("number"); var f := picker()._number_field; ok("there from the start: %s, on the shirt: %d" % [f.text, mine_now().number], f.text == str(GameClient.wanted_number()) and mine_now().number == int(f.text) and int(f.text) in range(0, 100))
	ok("no way to switch it off", not picker().find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text.contains("umber")))
	await click(f); f.select_all(); await type("4x2"); ok("takes only digits: " + f.text, f.text == "42" and GameClient.wanted_number() == 42)
	f.select_all(); await key(KEY_BACKSPACE); f.release_focus(); await frames(3); ok("left empty: back to %s" % f.text, f.text == "42"); await click(f)
	await key(KEY_ENTER); ok("Enter in the box doesn't deploy", not c.alive and main.overlay is ClassPicker); await wait(0.4); ok("others see the number: %d" % mine_now().number, mine_now().number == 42)
	await key(KEY_2); ok("2 selects Bob after typing (%d, box '%s')" % [picker()._current, f.text], picker()._current == 1 and f.text == "42")
	print("deploy"); await click(picker()._deploy); await wait(1.0); ok("Deploy puts us in as Bob, bots make room: " + team_list(), c.alive and c.class_index == 1 and team_list() == "6 v 6" and main.overlay == null)
	await key(KEY_C); ok("C opens the class screen", main.overlay is ClassPicker); await key(KEY_3); await key(KEY_ESCAPE); await wait(0.5); ok("closing it changes nothing", c.class_index == 1 and c.next_class == 1 and main.overlay == null)
	await key(KEY_C); await key(KEY_4); await key(KEY_ENTER); await wait(0.8); ok("Enter deploys, at home right away: %s" % c.defs[c.class_index].display_name, c.alive and c.class_index == 3 and main.overlay == null)
	var nav := BotNav.new(); nav.build(c.map); while not nav.is_ready(): await get_tree().physics_frame
	var path := nav.path(c.my_team(), c.state.pos, Vector3(0, 0, 0)); var at := [0]
	c.input_override = func(q: GameClient, cmd: PlayerCmd) -> void:
		while at[0] < path.size() - 1 and Vector2(path[at[0]].x - q.state.pos.x, path[at[0]].z - q.state.pos.z).length() < 0.6: at[0] += 1
		var g := path[at[0]] - q.state.pos; q.yaw = atan2(-g.x, -g.z); cmd.move_y = 127; cmd.buttons = PlayerCmd.SPRINT
	var t := 0; var from := c.state.pos
	while c.state.pos.distance_to(from) < 14.0 and t < 100: await wait(0.1); t += 1
	nav.cleanup()
	c.input_override = Callable(); await key(KEY_C); await key(KEY_1); await key(KEY_ENTER); await wait(0.9); ok("away from home (%.0f m) it waits for the next life: now %s, next %s, message '%s'" % [c.state.pos.distance_to(from), c.defs[c.class_index].display_name, c.defs[c.next_class].display_name, main.hud._center.text], c.class_index == 3 and c.next_class == 0)
	print("dead with the class screen open"); c.ask_respawn(); await wait(0.4); await key(KEY_C); await wait(0.2); ok("dead: '%s', '%s'" % [picker()._deploy.text, picker()._hint.text], not c.alive and picker()._hint.text.begins_with("You respawn when"))
	await wait(4.0); ok("still not spawned after the countdown: " + picker()._deploy.text, not c.alive and main.overlay is ClassPicker); await key(KEY_2); await wait(0.5); ok("picking isn't deploying", not c.alive)
	await key(KEY_ENTER); await wait(0.6); ok("Deploy: in at once as " + c.defs[c.class_index].display_name, c.alive and c.class_index == 1)
	c.ask_respawn(); await wait(0.4); await key(KEY_C); await wait(3.0); await key(KEY_3); await key(KEY_ESCAPE); await wait(0.6); ok("closing without Deploy: back as " + c.defs[c.class_index].display_name, c.alive and c.class_index == 1)
	print("failed: ", fails); main._quit()
func mine_now() -> GameClient.Entry: return main.client.roster[main.client.my_id]
