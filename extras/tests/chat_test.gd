extends Node
# Text chat, driven by pretend keys. --pic=1 also takes a picture
var main: Node; var fails := 0
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + k + "="): return a.get_slice("=", 1)
	return d
func ok(what: String, good: bool) -> void: print("  ", "ok   " if good else "FAIL ", what); if not good: fails += 1
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func frames(n: int) -> void: for i in n: await get_tree().process_frame
func press(k: Key, u := 0, down := true) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.unicode = u if down else 0; e.pressed = down; Input.parse_input_event(e)
func key(k: Key, u := 0) -> void: press(k, u); await frames(3); press(k, u, false); await frames(2)
func type(t: String) -> void: for c in t: await key(KEY_SPACE if c == " " else OS.find_keycode_from_string(c.to_upper()), c.unicode_at(0))
func lines() -> Array: return main.hud.chat._list.get_children().map(func(l: Node) -> String: return "%s: %s" % [(l.get_child(0) as Label).text, (l.get_child(1) as Label).text])
func _ready() -> void:
	Settings.values["player_name"] = "Tester"; Settings.values["class_index"] = 0; Settings.values["chat"] = true; Settings.values["ui_scale"] = 1.0; Settings.values["quality"] = 1; Settings.values["resolution"] = 0
	main = load("res://main.tscn").instantiate(); add_child(main); await wait(0.5)
	main._practice_port = 45555 + randi() % 300; main._token = "x"; main._mode = main.Mode.PRACTICE; main.server = GameServer.new(); main.add_child(main.server); var o: GameServer.Options = main._options(); o.bot_fill = 2; o.bot_skill = 0; main.server.start(o); main._connect_to("127.0.0.1", o.port, "x")
	while main.client.status != GameClient.Status.PLAYING or main.overlay == null: await wait(0.1)
	main.overlay.deployed.emit(0); while not main.client.alive or main.hud == null: await wait(0.05)
	await wait(0.5); main._close_overlay(); await frames(5); var c: GameClient = main.client; var chat: ChatBox = main.hud.chat; var here := c.state.pos
	ok("closed at first", not chat.is_open and not c.typing); await key(KEY_T, "t".unicode_at(0)); ok("T opens it, without a t in it: '%s'" % chat._field.text, chat.is_open and chat._field.text == "" and chat._field.has_focus())
	await type("wasd c 12 gg"); ok("typing works: '%s'" % chat._field.text, chat._field.text == "wasd c 12 gg"); ok("nobody moved, no class screen, same gun: %.2f m" % c.state.pos.distance_to(here), c.state.pos.distance_to(here) < 0.05 and main.overlay == null and c.state.slot == 0)
	press(KEY_TAB); await frames(3); ok("Tab switches to the team, no scores: %s" % chat._who.text, chat._who.text == "My team" and not main.hud._board.visible); press(KEY_TAB, 0, false); await key(KEY_TAB); ok("and back: %s" % chat._who.text, chat._who.text == "Everybody")
	await key(KEY_ENTER); await wait(0.3); ok("Enter sends and closes: %s" % [lines()], not chat.is_open and not c.typing and lines() == ["Tester: wasd c 12 gg"])
	press(KEY_W); await wait(0.5); ok("walking works again: %.1f m" % c.state.pos.distance_to(here), c.state.pos.distance_to(here) > 0.5); press(KEY_W, 0, false)
	await key(KEY_T); await key(KEY_ESCAPE); ok("Esc only closes the line", not chat.is_open and main.overlay == null and lines().size() == 1); await key(KEY_T); await key(KEY_ENTER); await wait(0.2); ok("nothing typed, nothing sent", lines().size() == 1 and not chat.is_open)
	await wait(6.0); for i in 12: c.say_chat("flood %d" % i, false)
	await wait(0.4); ok("a flood gets cut off after 5: %d more" % (lines().size() - 1), lines().size() == 6)
	await wait(3.2); c.say_chat("  a\u202eb\nc" + "x".repeat(300), true); await wait(0.3); var last: String = lines()[-1]; ok("cleaned and shortened: %s... %d long" % [last.left(20), last.length()], last.begins_with("(team) Tester: abcxxx") and last.length() <= 15 + Protocol.CHAT_LENGTH)
	await key(KEY_T); main._open_pause(); await frames(4); ok("a menu closes it", not chat.is_open and not c.typing); main._close_overlay(); await frames(3)
	Settings.values["chat"] = false; await key(KEY_T); c.chat.emit("Duke", 1, false, "hi"); await frames(3); ok("switched off: no line, no messages", not chat.is_open and not lines()[-1].contains("Duke")); Settings.values["chat"] = true
	if arg("pic", "0") == "1":
		for q: Array in [["Duke", 1, false, "gg"], ["Tester", 0, true, "I'll take the left side, somebody go upstairs with a rifle and watch the street please"], ["Banjo", 0, true, "ok"], ["Rocket", 1, false, "that was only a decoy lol"]]: c.chat.emit(q[0], q[1], q[2], q[3])
		main.hud._note("Assist: Duke", Color(0.78, 0.84, 0.92)); main.hud._note("Killed Rocket", Color.WHITE); await key(KEY_T); await type("nice one"); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("/tmp/shots/chat.png"); print("shot")
	print("failed: ", fails); main._quit()
