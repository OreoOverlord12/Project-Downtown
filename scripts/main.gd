extends Node
## Starts everything: the main menu, matches, and (with --server) a server without a window.

## How the current match came about.
enum Mode { PRACTICE, HOST, QUICK_HOST, QUICK_JOIN, JOIN, CODE_JOIN }

var menu: MainMenu
var stage: MenuStage
var client: GameClient
var hud: Hud
var overlay: Control ## class picker or Esc menu
var overlay_layer := CanvasLayer.new()
var server: GameServer ## only when the server runs inside this window
var server_pid := -1
var _token := ""
var _server_dead := false
var _server_exit := 0
var _local := false
var _asked_name := false ## only once per start
var _told_host := false
var _practice_port := 0
var _quitting := false
var _mode := Mode.PRACTICE
var _quick: QuickMatch ## while looking for an open game
var _quick_games: Array[Dictionary] = [] ## found games that weren't tried yet
var _quick_port := 0
var _quick_six := 0
var _quick_strict := false
var _quick_varies := false
var _quick_hard := false ## the game we just tried can probably not be reached
var _quick_failed := false ## found games, but none let us in
var _quick_note := ""
var updater: Updater ## only in finished copies of the game
var _not_now := false ## no automatic update anymore until the next start
var _checked_at := -1
var _city: PackedScene ## kept loaded so matches start faster


func _ready() -> void:
	if Graphics.leaving:
		set_process(false) # the game is starting again in the other graphics mode
		return
	InputSetup.apply()
	Engine.physics_jitter_fix = 0.0
	var args := OS.get_cmdline_user_args()
	if "--server" in args:
		_run_dedicated(args)
		return
	for a in args:
		if a.begins_with("--are-you="):
			# The updater asks this before it trusts a new copy.
			get_tree().quit(Updater.YES if a.trim_prefix("--are-you=") == Updater.mine() else 1)
			return
	get_tree().auto_accept_quit = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.apply()
	Sfx.preload_all()
	overlay_layer.layer = 8
	add_child(overlay_layer)
	if Updater.possible():
		updater = Updater.new()
		add_child(updater)
		updater.found.connect(func(_v: String) -> void: _offer_update())
		updater.no_answer.connect(func() -> void:
			if menu != null:
				menu.show_no_answer(true))
		updater.progress.connect(func(part: float, text: String) -> void:
			if menu != null:
				menu.update_progress(part, text))
		updater.failed.connect(func(why: String) -> void:
			_not_now = true
			if menu != null and menu.on_update_page():
				menu.update_failed(why))
		updater.restarting.connect(_quit)
	_open_menu(Graphics.message)
	Graphics.menu_shown()
	_clear_big_logs.call_deferred()
	for a in args:
		# Handy for shortcuts: "Project Downtown" -- --join=192.168.1.20:24777
		if a.begins_with("--join="):
			_join(a.trim_prefix("--join="))
		elif a == "--quick":
			_quick_search()
	if client == null and _quick == null and menu != null:
		menu.show_unseen_news()


## Versions 0.4.0 and 0.5.0 kept writing the same error to their log files, which could get big.
## Nobody needs those anymore.
func _clear_big_logs() -> void:
	for file in DirAccess.get_files_at("user://logs"):
		if file.ends_with(".log") and file != "godot.log" and file != "server.log":
			var path := "user://logs".path_join(file)
			var f := FileAccess.open(path, FileAccess.READ)
			var size := f.get_length() if f != null else 0
			f = null
			if size > 1000000:
				DirAccess.remove_absolute(path)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and client != null:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and client != null and overlay == null:
		_grab_mouse()


func _input(event: InputEvent) -> void:
	InputSetup.notice_device(event)


# --- Server without a window --------------------------------------------------------------------------

func _run_dedicated(args: PackedStringArray) -> void:
	# Check the clock often so ticks land on time, without hogging the processor.
	Engine.max_fps = 240
	var o := GameServer.Options.new()
	for a in args:
		var value := a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--port": o.port = int(value)
			"--name": o.server_name = Wire.clean_name(value.uri_decode())
			"--team-size": o.team_size = clampi(int(value), 1, GameConst.MAX_TEAM)
			"--bots": o.bots = value != "0"
			"--bot-fill": o.bot_fill = clampi(int(value), 0, GameConst.MAX_TEAM)
			"--bot-skill": o.bot_skill = clampi(int(value), 0, 2)
			"--score": o.score_limit = maxi(int(value), 0)
			"--minutes": o.time_limit_minutes = maxi(int(value), 0)
			"--map": o.map_path = value if value.begins_with("res://maps/") else o.map_path
			"--local": o.local_only = true
			"--open": o.open_to_all = true
			"--broker": o.broker = value.uri_decode()
			"--no-internet": o.use_internet = false
			"--host-pid": o.host_pid = int(value)
			"--host-token":
				o.host_token = value
				o.quit_with_host = true
			"--stun": o.stun_servers.assign(Array(value.split(",", false)))
	server = GameServer.new()
	add_child(server)
	server.stopped.connect(func(reason: String) -> void:
		print("[server] Stopped: ", reason)
		get_tree().quit(3 if not server.running and server.tick == 0 else 0))
	server.start(o)


## The rules for the match we're about to host.
func _options() -> GameServer.Options:
	var o := GameServer.Options.new()
	var practice := _mode == Mode.PRACTICE
	var quick := _mode == Mode.QUICK_HOST
	o.port = _practice_port if practice else int(Settings.num("host_port"))
	o.server_name = Wire.clean_name(Settings.text("player_name") + "'s game")
	o.team_size = GameConst.MAX_TEAM if practice or quick else int(Settings.num("host_team_size"))
	o.bot_fill = 6 if practice or quick else int(Settings.num("host_bot_fill"))
	o.bots = o.bot_fill > 0
	o.bot_skill = int(Settings.num("host_bot_skill")) if not quick else 1
	o.score_limit = 50 if practice or quick else int(Settings.num("host_score"))
	o.time_limit_minutes = (0 if practice else 15) if practice or quick else int(Settings.num("host_minutes"))
	o.local_only = practice
	o.open_to_all = quick or (_mode == Mode.HOST and Settings.flag("host_open"))
	o.broker = _test_option("--broker=").uri_decode()
	o.stun_servers = _stun()
	o.host_token = _token
	return o


## Extra settings for automatic tests, given on the command line.
func _test_option(prefix: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.trim_prefix(prefix)
	return ""


func _stun() -> Array[String]:
	var out: Array[String] = []
	out.assign(Array(_test_option("--stun=").split(",", false)))
	return out


func _server_args(o: GameServer.Options) -> PackedStringArray:
	var args := PackedStringArray(["--headless"])
	if OS.has_feature("editor"):
		args.append_array(["--path", ProjectSettings.globalize_path("res://")])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://logs"))
	args.append_array(["--log-file", ProjectSettings.globalize_path("user://logs/server.log"), "--", "--server"])
	args.append("--port=%d" % o.port)
	args.append("--name=%s" % o.server_name.uri_encode())
	args.append("--team-size=%d" % o.team_size)
	args.append("--bots=%d" % (1 if o.bots else 0))
	args.append("--bot-fill=%d" % o.bot_fill)
	args.append("--bot-skill=%d" % o.bot_skill)
	args.append("--score=%d" % o.score_limit)
	args.append("--minutes=%d" % o.time_limit_minutes)
	args.append("--host-token=%s" % o.host_token)
	args.append("--host-pid=%d" % OS.get_process_id())
	if o.local_only:
		args.append("--local")
	if o.open_to_all:
		args.append("--open")
	if o.broker != "":
		args.append("--broker=%s" % o.broker.uri_encode())
	if _test_option("--boards=") != "":
		args.append("--boards=" + _test_option("--boards="))
	if not o.stun_servers.is_empty():
		args.append("--stun=%s" % ",".join(o.stun_servers))
	return args


# --- Menu ------------------------------------------------------------------------------------------------

func _open_menu(message := "") -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _city == null:
		_city = load(GameConst.CITY)
	if stage == null:
		stage = MenuStage.new()
		add_child(stage)
	else:
		stage.take_camera()
	if menu == null:
		menu = MainMenu.new()
		menu.quick.connect(func() -> void: _named(_quick_search))
		menu.practice.connect(func() -> void: _named(_start_game.bind(Mode.PRACTICE)))
		menu.host.connect(func(only: bool) -> void:
			if only:
				_serve_only()
			else:
				_named(_start_game.bind(Mode.HOST)))
		menu.join.connect(func(address: String) -> void: _named(_join.bind(address)))
		menu.cancel_connecting.connect(func() -> void: _stop_everything())
		menu.quit.connect(_quit)
		menu.start_update.connect(func() -> void:
			menu.show_update(updater.version)
			updater.start())
		menu.look_again.connect(func() -> void:
			menu.show_no_answer(false)
			updater.check())
		menu.stop_update.connect(func() -> void:
			_not_now = true
			updater.cancel()
			menu.show_home())
		menu.home_shown.connect(func() -> void:
			# Found while they were on another page of the menu.
			if updater != null and updater.version != "" and not _not_now and not updater.tried_before and not updater.busy:
				_offer_update.call_deferred())
		add_child(menu)
	menu.new_version = updater.version if updater != null else ""
	menu.show_home(message)
	if updater == null:
		return
	if updater.version != "":
		_offer_update.call_deferred()
	elif _checked_at < 0 or Time.get_ticks_msec() - _checked_at > 300000:
		_checked_at = Time.get_ticks_msec()
		updater.check()


## Updates only happen on the start page, never while somebody is playing or joining.
func _offer_update() -> void:
	if menu == null or client != null or server != null or _quick != null or not menu.is_idle() or _quitting:
		return
	menu.new_version = updater.version
	if _not_now or updater.tried_before or updater.busy:
		if menu.on_home():
			menu.show_home()
		return
	menu.show_update(updater.version)
	updater.start()


## Someone still called "Player" gets asked for a name first, once. They can skip it.
func _named(go: Callable) -> void:
	if _asked_name or Settings.text("player_name").strip_edges().to_lower() not in ["", "player"]:
		go.call()
		return
	_asked_name = true
	menu.ask_name(go)


func _start_game(mode: Mode) -> void:
	_mode = mode
	_token = Crypto.new().generate_random_bytes(12).hex_encode()
	menu.show_connecting("Starting the match...")
	_practice_port = randi_range(41000, 48999)
	var o := _options()
	if mode == Mode.QUICK_HOST and not _port_free(o.port):
		# Another game on this PC uses the usual port. Nobody has to type this one, so any will do.
		o.port = randi_range(25000, 29999)
	_server_dead = false
	server_pid = OS.create_process(OS.get_executable_path(), _server_args(o))
	if server_pid <= 0:
		# This PC won't let us start a helper, so run the server inside the game instead.
		server_pid = -1
		server = GameServer.new()
		add_child(server)
		server.start(o)
	_connect_to("127.0.0.1", o.port, _token)


static func _port_free(port: int) -> bool:
	var u := PacketPeerUDP.new()
	var ok := u.bind(port, "0.0.0.0") == OK
	u.close()
	return ok


func _serve_only() -> void:
	_mode = Mode.HOST
	server = GameServer.new()
	add_child(server)
	server.stopped.connect(func(reason: String) -> void:
		_stop_server.call_deferred()
		_open_menu.call_deferred(reason if server.tick == 0 else ""))
	_token = ""
	menu.show_server(server, func() -> void:
		_stop_server()
		_open_menu())
	server.start(_options())


# --- Quick Match --------------------------------------------------------------------------------------------

## Looks for an open game. Joins the fullest one it can get into, or hosts one with bots.
func _quick_search(message := "Looking for a match...", code := "") -> void:
	_mode = Mode.QUICK_JOIN if code == "" else Mode.CODE_JOIN
	_quick_games.clear()
	_quick_failed = false
	if menu == null:
		_open_menu()
	menu.show_connecting(message)
	if _quick != null:
		_quick.queue_free()
	_quick = QuickMatch.new()
	_quick.code = code
	add_child(_quick)
	_quick.finished.connect(_on_quick_found)
	_quick.start(stage.map.fingerprint(), _test_option("--broker=").uri_decode(), _stun())


func _on_quick_found(games: Array[Dictionary], reached: bool) -> void:
	_quick_games = games
	_quick_port = _quick.local_port
	_quick_six = _quick.six_port
	_quick_strict = _quick.strict
	_quick_varies = _quick.varies
	if games.is_empty() and _mode == Mode.CODE_JOIN:
		var why := _quick.refusal
		_quick.queue_free()
		_quick = null
		if why == "full":
			_no_luck("That game is full.")
		elif why == "version":
			_no_luck("You and the host have different versions of the game. Both of you: close the game and start it again, then it gets the newest version by itself.")
		elif not reached:
			_no_luck("I couldn't reach any of the meeting points. Check your internet connection, or join with the host's address instead.")
		else:
			_no_luck("No game has that code right now. Check it with the host, and that they're still in the match.")
		return
	if games.is_empty():
		# Keeps our claim at the meeting point until our own game is listed there.
		var claim := _quick
		get_tree().create_timer(9.0).timeout.connect(func() -> void:
			if is_instance_valid(claim):
				claim.queue_free()
				if _quick == claim:
					_quick = null)
	else:
		_quick.queue_free()
		_quick = null
	_quick_note = "" if reached else "I couldn't reach any of the meeting points for Quick Match, so only people in your home can find this game."
	_try_next_game()


func _try_next_game() -> void:
	if _quick_games.is_empty():
		if _mode == Mode.CODE_JOIN:
			_no_luck("I found the game, but your internet and the host's are both too strict to reach each other. Let somebody else in your group host." if _quick_hard else
				"I found the game, but couldn't get through to it. Try again, or let somebody else host.")
			return
		if _quick_failed:
			_quick_note = "I found a match but couldn't get through to it."
		_start_game(Mode.QUICK_HOST)
		return
	var g: Dictionary = _quick_games.pop_front()
	_quick_failed = true
	menu.show_connecting("Found it! Joining..." if _mode == Mode.CODE_JOIN else "Found a match with %d %s. Joining..." % [g.people, "player" if int(g.people) == 1 else "players"])
	var ways: Array[String] = []
	ways.assign(Array(g.addresses as PackedStringArray))
	_quick_hard = g.hard
	_new_client("")
	if g.strict_host:
		client.past = GameClient.Past.NOTHING if _quick_varies else GameClient.Past.KNOCK
	elif _quick_strict:
		client.past = GameClient.Past.OPEN
	client.join_found(ways, _quick_port, _quick_six, Settings.text("player_name"), int(Settings.num("class_index")))
	_keep_stage()


## Joining didn't work: back to the join page, with the reason.
func _no_luck(message: String) -> void:
	_drop_client()
	_open_menu()
	menu.show_join(message)


func _join(address: String) -> void:
	if OpenListing.is_code(address.strip_edges()):
		_quick_search("Looking for the game with code %s..." % address.strip_edges().to_upper(), address.strip_edges().to_upper())
		return
	var parts := GameClient.split_address(address)
	if String(parts[0]) == "" or int(parts[1]) <= 0:
		menu.show_home("\"%s\" isn't a game code or an address." % address)
		return
	_mode = Mode.JOIN
	menu.show_connecting("Connecting to %s..." % parts[0])
	_connect_to(parts[0], parts[1], "")


# --- Playing ----------------------------------------------------------------------------------------------

func _connect_to(address: String, port: int, token: String) -> void:
	_new_client(token)
	client.join(address, port, Settings.text("player_name"), int(Settings.num("class_index")), token)
	_keep_stage()


func _new_client(token: String) -> void:
	_local = token != ""
	client = GameClient.new()
	client.mode = ["practice", "host", "quick", "quick", "join", "join"][_mode]
	add_child(client)
	client.joined.connect(_on_joined)
	client.closed.connect(_on_closed)
	client.need_code.connect(func(code: String, varies: bool) -> void:
		if menu != null:
			menu.show_code(code, varies))


## Keeps showing the menu scene until we're really in.
func _keep_stage() -> void:
	if stage != null and client != null:
		client.visible = false
		stage.take_camera()


func _on_joined() -> void:
	if stage != null:
		stage.queue_free()
		stage = null
	if menu != null:
		menu.queue_free()
		menu = null
	client.visible = true
	client.camera.make_current()
	var cover := _loading_cover()
	Graphics.match_shown()
	await client.warm_up()
	cover.queue_free()
	if client == null or client.status != GameClient.Status.PLAYING:
		return
	hud = Hud.new()
	hud.client = client
	add_child(hud)
	client.host_info_changed.connect(_on_host_info)
	_on_host_info()
	_open_picker()


func _loading_cover() -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 20
	var back := ColorRect.new()
	back.color = Kit.INK
	layer.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.theme = Kit.theme()
	var text := Kit.label("Loading the match...", 32, Kit.TEXT, Kit.semi)
	back.add_child(text)
	text.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	add_child(layer)
	return layer


func _on_host_info() -> void:
	if client == null or not client.is_host or hud == null or _told_host:
		return
	if _mode == Mode.QUICK_HOST:
		_told_host = true
		hud.toast("%sYou're hosting this one, with bots.\nAnyone who presses Quick Match can join you." % ("Nobody else is playing right now.\n" if _quick_note == "" else _quick_note + "\n"))
	elif client.host_reached > 0:
		_told_host = true
		hud.toast("Your game code is  %s\nFriends pick \"Join a friend\" and type it in." % client.host_code)


func _on_closed(reason: String) -> void:
	if server_pid > 0 and not _server_alive() and _server_exit == 3:
		reason = "Port %d is already in use on this PC. Close the other game, or pick another port under \"Host a game\"." % int(Settings.num("host_port"))
	var was_in := client != null and client.got_in
	if _mode == Mode.CODE_JOIN and not was_in and not _quitting:
		_after_quick.call_deferred(false)
		return
	if _mode == Mode.QUICK_JOIN and not _quitting:
		_after_quick.call_deferred(was_in)
		return
	_end_match.call_deferred(reason)


## A Quick Match game ended or wouldn't let us in: go on to the next one.
func _after_quick(was_in: bool) -> void:
	_drop_client()
	_open_menu()
	if was_in:
		_quick_search("The host left. Looking for another match...")
	else:
		_try_next_game()


func _drop_client() -> void:
	_close_overlay()
	if _quick != null:
		_quick.queue_free()
		_quick = null
	_told_host = false
	if client != null:
		if client.is_host:
			client.close_server()
		client.leave()
		client.queue_free()
		client = null
	if hud != null:
		hud.queue_free()
		hud = null


func _end_match(message: String) -> void:
	_drop_client()
	_stop_server()
	if not _quitting:
		_open_menu(message)


## The player pressed Cancel while something was starting.
func _stop_everything() -> void:
	if _quick != null:
		_quick.queue_free()
		_quick = null
	_quick_games.clear()
	_end_match("")


func _stop_server() -> void:
	if server != null:
		server.stop()
		server.queue_free()
		server = null
	if server_pid > 0:
		var pid := server_pid
		var dead := not _server_alive()
		server_pid = -1
		if dead:
			return
		# It closes by itself when told to; this is only in case it doesn't.
		if _quitting:
			for i in 10:
				OS.delay_msec(40)
				if not OS.is_process_running(pid):
					return
			OS.kill(pid)
		else:
			await get_tree().create_timer(1.2).timeout
			if OS.is_process_running(pid):
				OS.kill(pid)


func _server_alive() -> bool:
	if not _server_dead and server_pid > 0 and not OS.is_process_running(server_pid):
		_server_dead = true
		_server_exit = OS.get_process_exit_code(server_pid)
	return server_pid > 0 and not _server_dead


func _quit() -> void:
	if _quitting:
		return
	_quitting = true
	Settings.save_file()
	if client != null or server != null:
		_drop_client()
		_stop_server()
	LogBook.wait()
	get_tree().quit()


func _process(_dt: float) -> void:
	# The menu tune also plays under the final score.
	var in_match := client != null and hud != null and client.status == GameClient.Status.PLAYING and client.phase != Protocol.Phase.ENDED
	Sfx.music("match" if in_match else "menu")
	if client == null:
		return
	var picker := overlay as ClassPicker
	client.say_choosing(picker != null and client.deployed)
	if picker != null and client.deployed:
		picker.show_waiting(not client.alive, client.respawn_seconds())
	client.controls_on = overlay == null and hud != null
	if client.status == GameClient.Status.CONNECTING and server_pid > 0 and not _server_alive():
		client._close("The server stopped before you could join. Details are in the server.log file.")


func _grab_mouse() -> void:
	if DisplayServer.window_is_focused():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _open_overlay(c: Control) -> void:
	_close_overlay()
	overlay = c
	overlay_layer.add_child(c)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_overlay() -> void:
	if overlay != null:
		overlay.queue_free()
		overlay = null
	if client != null and client.status == GameClient.Status.PLAYING:
		_grab_mouse()


## Before the first Deploy this is the way into the match, so closing it leads to the menu.
func _open_picker() -> void:
	var first := not client.deployed
	var p := ClassPicker.create(client.defs, client.my_team(), client.next_class if not first else int(Settings.num("class_index")), int(Settings.num("look")), first)
	p.deployed.connect(func(i: int) -> void:
		Settings.put("class_index", i)
		Settings.save_file()
		var wait := client.alive and i != client.class_index
		client.deploy(i)
		_close_overlay()
		if wait:
			# If we're still at the base the switch happens right away and this never shows.
			await get_tree().create_timer(0.7).timeout
			if client != null and hud != null and client.alive and client.class_index != i and client.next_class == i:
				hud.say("You'll be %s when you respawn" % client.defs[i].display_name, "", 2.5))
	p.look_changed.connect(func() -> void:
		Settings.save_file()
		client.send_look())
	p.cancelled.connect(_open_pause if first else _close_overlay)
	_open_overlay(p)


func _open_pause() -> void:
	var p := PauseMenu.new()
	p.client = client
	p.resume.connect(func() -> void:
		if client.deployed:
			_close_overlay()
		else:
			_open_picker())
	p.change_class.connect(_open_picker)
	p.leave.connect(func() -> void: _end_match(""))
	_open_overlay(p)


func _unhandled_input(event: InputEvent) -> void:
	if client == null or client.status != GameClient.Status.PLAYING:
		return
	if event.is_action_pressed("net_stats") and hud != null:
		hud.net_details = not hud.net_details
	if overlay != null:
		return
	if event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		_open_pause()
	elif event.is_action_pressed("chat") and hud != null and Settings.flag("chat"):
		get_viewport().set_input_as_handled()
		hud.chat.open()
	elif event.is_action_pressed("pick_class"):
		get_viewport().set_input_as_handled()
		_open_picker()
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_grab_mouse()
