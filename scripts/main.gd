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
var _changing := "" ## the title of the next map, while we load it
var _quick_games: Array[Dictionary] = [] ## found games that weren't tried yet
var _quick_port := 0
var _quick_six := 0
var _quick_strict := false
var _quick_varies := false
var _quick_hard := false ## the game we just tried can probably not be reached
var _last_pid := 0 ## the server of a match we left, until somebody else has taken over
var _last_server: GameServer ## the same, if it runs inside the game
var _code := "" ## the one we're joining with
var _again := false ## it's the second time
var _moving_on := false ## the game we tried is just moving to another host
var _quick_failed := false ## found games, but none let us in
var _quick_note := ""
var _move: HostMove ## the match is moving to another host
var _cover: MoveCover
var updater: Updater ## only in finished copies of the game
var squad := Squad.new() ## friends who play together
var _pending_follow := false ## as soon as we're back on the start page
var _following := false ## we're joining the match of our squad's leader
var _voting := false ## on the next map, after a match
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
	add_child(PadNav.new()) # before all pages, so that they get to see every button first
	add_child(squad)
	squad.follow.connect(func(_c: String) -> void: _follow_squad())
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
			_not_now = _not_now or updater.getting == Updater.Get.UPDATE
			if menu != null and menu.on_update_page():
				menu.update_failed(why))
		updater.wanted.connect(_get_version)
		updater.beta_checked.connect(_note_beta)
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
			"--places": o.places = GameServer.Place.read_all(value)
			"--map": o.map_path = value if value.begins_with("res://maps/") else MapList.of(value).path
			"--local": o.local_only = true
			"--open": o.open_to_all = true
			"--listed": o.listed = true
			"--broker": o.broker = value.uri_decode()
			"--no-internet": o.use_internet = false
			"--host-pid": o.host_pid = int(value)
			"--host-token":
				o.host_token = value
				o.quit_with_host = true
			"--stun": o.stun_servers.assign(Array(value.split(",", false)))
			"--resume": o.resume = true
			"--gen": o.gen = int(value)
			"--code": o.code = value if OpenListing.is_code(value) else ""
			"--game": o.game_id = value if value.length() == 16 and value.is_valid_hex_number() else ""
			"--external": o.external = value
			"--external-six": o.external_six = value
			"--six-port": o.six_port = int(value)
			"--strict": o.strict = true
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
	var place := _first_place(quick)
	o.map_path = place.path
	o.places = _places(quick)
	o.team_size = place.most if quick else clampi(int(Settings.num(place.setting("host_team_size"))), 1, place.most)
	o.bot_fill = place.usual if quick else clampi(int(Settings.num(place.setting("host_bot_fill"))), 0, place.most)
	o.bots = o.bot_fill > 0
	o.bot_skill = int(Settings.num("host_bot_skill")) if not quick else 1
	o.score_limit = place.goal_for(o.bot_fill) if quick else int(Settings.num(place.setting("host_score")))
	o.time_limit_minutes = 15 if quick else int(Settings.num("host_minutes"))
	o.local_only = practice
	o.open_to_all = quick
	o.listed = _mode == Mode.HOST and int(Settings.num("host_who")) == 2
	o.broker = _test_option("--broker=").uri_decode()
	o.stun_servers = _stun()
	o.host_token = _token
	return o


## All the maps that people can vote on after a match, with their rules.
func _places(quick: bool) -> Array[GameServer.Place]:
	var out: Array[GameServer.Place] = []
	for e in Settings.maps_on("quick_off" if quick else "host_off"):
		var p := GameServer.Place.new()
		p.path = e.path
		p.team_size = e.most if quick else clampi(int(Settings.num(e.setting("host_team_size"))), 1, e.most)
		p.bot_fill = e.usual if quick else clampi(int(Settings.num(e.setting("host_bot_fill"))), 0, e.most)
		p.score_limit = e.goal_for(p.bot_fill) if quick else int(Settings.num(e.setting("host_score")))
		out.append(p)
	return out


## The map for the first match when we host: those that are on take turns.
static func _first_place(quick: bool) -> MapList.Entry:
	return MapList.after(Settings.maps_on("quick_off" if quick else "host_off"), Settings.text("quick_last" if quick else "host_last"))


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
	args.append("--map=%s" % o.map_path)
	if not o.places.is_empty():
		args.append("--places=%s" % GameServer.Place.all_text(o.places))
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
	if o.listed:
		args.append("--listed")
	if o.broker != "":
		args.append("--broker=%s" % o.broker.uri_encode())
	if _test_option("--boards=") != "":
		args.append("--boards=" + _test_option("--boards="))
	if not o.stun_servers.is_empty():
		args.append("--stun=%s" % ",".join(o.stun_servers))
	if o.resume:
		args.append_array(["--resume", "--gen=%d" % o.gen, "--code=%s" % o.code, "--game=%s" % o.game_id])
		if o.external != "":
			args.append("--external=%s" % o.external)
		if o.external_six != "":
			args.append_array(["--external-six=%s" % o.external_six, "--six-port=%d" % o.six_port])
		if o.strict:
			args.append("--strict")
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
		menu.squad = squad
		menu.broker = _test_option("--broker=").uri_decode()
		menu.join_squad.connect(_follow_squad)
		menu.quick.connect(func() -> void:
			if squad.active() and not squad.i_lead():
				menu.say_who_leads()
			else:
				_named(_quick_search))
		menu.practice.connect(func() -> void: _named(_start_game.bind(Mode.PRACTICE)))
		menu.host.connect(func(only: bool) -> void:
			if only:
				_serve_only()
			else:
				_named(_start_game.bind(Mode.HOST)))
		menu.join.connect(func(address: String) -> void: _named(_join.bind(address)))
		menu.cancel_connecting.connect(func() -> void: _stop_everything())
		menu.quit.connect(_quit)
		menu.start_update.connect(_get_version)
		menu.look_again.connect(func() -> void:
			menu.show_no_answer(false)
			updater.check())
		menu.stop_update.connect(func() -> void:
			_not_now = _not_now or updater.getting == Updater.Get.UPDATE
			updater.cancel()
			menu.show_home())
		menu.home_shown.connect(func() -> void:
			if _pending_follow:
				_follow_squad.call_deferred()
			# Found while they were on another page of the menu.
			if updater != null and updater.version != "" and not _not_now and not updater.tried_before and not updater.busy:
				_offer_update.call_deferred())
		add_child(menu)
	menu.new_version = updater.version if updater != null else ""
	menu.new_beta = _newer_beta()
	menu.show_home(message)
	if updater == null:
		return
	if updater.version != "":
		_offer_update.call_deferred()
	elif _checked_at < 0 or Time.get_ticks_msec() - _checked_at > 300000:
		_checked_at = Time.get_ticks_msec()
		updater.check()


## Somebody pressed a button for it: an update, a beta, or the way back from one.
func _get_version(what: Updater.Get) -> void:
	var o := updater.offer_for(what)
	if o == null or client != null or server != null or _quick != null or _quitting:
		return
	menu.show_update(o.version, what)
	updater.start(what)


## Somebody with a beta sees on the start page when there's a newer one. It never comes by itself.
func _newer_beta() -> String:
	return updater.beta.version if updater != null and About.is_beta() and updater.beta != null else ""


func _note_beta() -> void:
	if menu != null and menu.new_beta != _newer_beta():
		menu.new_beta = _newer_beta()
		if menu.on_home():
			menu.show_home()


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
	var started := _token
	var o := _options()
	Settings.put("quick_last" if mode == Mode.QUICK_HOST else "host_last", MapList.of(o.map_path).id)
	if mode == Mode.HOST:
		# The match we just left may still be on its way to its next host, from the same port.
		var mine := _token
		var until := Time.get_ticks_msec() + 6000
		while _last_match_runs() and Time.get_ticks_msec() < until:
			await get_tree().create_timer(0.1).timeout
			if _token != mine or _quitting:
				return
		if _last_match_runs():
			o.port = randi_range(25000, 29999)
	if mode == Mode.QUICK_HOST and not _port_free(o.port):
		# Another game on this PC uses the usual port. Nobody has to type this one, so any will do.
		o.port = randi_range(25000, 29999)
	_start_server(o)
	if MapList.of(o.map_path) != MapList.all()[0]:
		menu.show_connecting("Loading %s..." % MapList.of(o.map_path).title)
		for i in 2:
			await get_tree().process_frame
		if _token != started or _quitting:
			return
	_connect_to("127.0.0.1", o.port, _token, o.map_path)


## The match runs in a program of its own, so it doesn't slow down the picture.
func _start_server(o: GameServer.Options) -> void:
	_server_dead = false
	server_pid = -1 if "--no-helper" in OS.get_cmdline_user_args() else OS.create_process(OS.get_executable_path(), _server_args(o))
	if server_pid <= 0:
		# This PC won't let us start a helper, so run the server inside the game instead.
		server_pid = -1
		server = GameServer.new()
		add_child(server)
		server.start(o)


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
		if server != null and server.can_move() and server.human_count() > 0 and not server.handing_over:
			server.hand_over() # the match goes on at somebody else's; then this server stops
			return
		_stop_server()
		_open_menu())
	server.start(_options())


# --- Quick Match --------------------------------------------------------------------------------------------

## Looks for an open game. Joins the fullest one it can get into, or hosts one with bots.
func _quick_search(message := "Looking for a match...", code := "", again := false) -> void:
	_mode = Mode.QUICK_JOIN if code == "" else Mode.CODE_JOIN
	_following = _following and code != ""
	_code = code
	_again = again
	_moving_on = false
	_quick_games.clear()
	_quick_failed = false
	if menu == null:
		_open_menu()
	menu.show_connecting(message)
	if _quick != null:
		_quick.queue_free()
	_quick = QuickMatch.new()
	_quick.code = code
	if code == "":
		_quick.maps.assign(Settings.maps_on("quick_off").map(func(e: MapList.Entry) -> String: return e.path))
	_quick.would_host = _first_place(true).path
	_quick.squad = squad.tag()
	_quick.party = squad.party() if code == "" else 1
	add_child(_quick)
	_quick.finished.connect(_on_quick_found)
	_quick.start(_test_option("--broker=").uri_decode(), _stun())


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
			_no_luck("Your version and the host's are different. Restart the game on both PCs to update. A beta and the normal version can't play together.")
		elif not reached:
			_no_luck("No connection to the game code service. Check your internet.")
		else:
			_no_luck("No match found with this code.")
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
	_quick_note = "" if reached else "No connection to Quick Match. Only players in your home network can join."
	_try_next_game()


func _try_next_game() -> void:
	if _quick_games.is_empty():
		if _mode == Mode.CODE_JOIN:
			if not _again and not _quick_hard:
				# Maybe the match has moved on to another host in the meantime.
				_quick_search("Still connecting...", _code, true)
				return
			_no_luck("Match found, but both routers are strict. Somebody else has to host." if _quick_hard else
				"Match found, but no connection. Try again, or let somebody else host.")
			return
		if _moving_on and not _again:
			_quick_search("Joining...", "", true)
			return
		if _quick_failed:
			_quick_note = "Match found, but no connection."
		_start_game(Mode.QUICK_HOST)
		return
	var g: Dictionary = _quick_games.pop_front()
	_quick_failed = true
	menu.show_connecting("Match found. Joining..." if _mode == Mode.CODE_JOIN else "Match found with %d %s. Joining..." % [g.people, "player" if int(g.people) == 1 else "players"])
	var ways: Array[String] = []
	ways.assign(Array(g.addresses as PackedStringArray))
	_quick_hard = g.hard
	_new_client("")
	if g.strict_host:
		client.caller.past = Caller.Past.NOTHING if _quick_varies else Caller.Past.KNOCK
	elif _quick_strict:
		client.caller.past = Caller.Past.OPEN
	client.hurry = _mode == Mode.CODE_JOIN and not _again
	client.join_found(ways, _quick_port, _quick_six, Settings.text("player_name"), _my_class())
	_keep_stage()


## Joining didn't work: back to the join page, with the reason.
func _no_luck(message: String) -> void:
	_drop_client()
	if _following:
		_following = false
		_open_menu("Couldn't join your squad's match. %s" % message)
		return
	_open_menu()
	menu.show_join(message)


## The leader of our squad is in a match, so off we go. In the middle of something else it's only a note.
func _follow_squad() -> void:
	var l := squad.match_to_join()
	_pending_follow = false
	if l == null or _quitting:
		return
	if client != null or server != null or _quick != null:
		if hud != null and client.game_id != l.game:
			hud.say("Your squad is in another match", "Leave this one to join them", 6.0)
		return
	if menu == null or not menu.may_follow() or (updater != null and updater.busy):
		_pending_follow = true
		return
	_following = true
	_quick_search("Joining your squad...", l.code)


## Lets the squad know what we're doing.
func _tell_squad() -> void:
	if not squad.active() or _changing != "" or _move != null:
		return # it's still the same match
	if client != null and client.status == GameClient.Status.PLAYING:
		if not client.can_move: # practice
			squad.tell(Squad.Doing.PLAYING)
		elif not client.is_host or client.host_reached > 0:
			squad.tell(Squad.Doing.PLAYING, client.game_id, client.game_code, MapList.of(client.map_path).id)
	elif client != null or _quick != null:
		squad.tell(Squad.Doing.SEARCHING)
	else:
		squad.tell(Squad.Doing.MENU)


func _join(address: String) -> void:
	if Squad.is_code(address.strip_edges()):
		menu.show_home()
		menu.open_squad()
		squad.enter(address)
		return
	if OpenListing.is_code(address.strip_edges()):
		_quick_search("Searching for code %s..." % address.strip_edges().to_upper(), address.strip_edges().to_upper())
		return
	var parts := GameClient.split_address(address)
	if String(parts[0]) == "" or int(parts[1]) <= 0:
		menu.show_home("\"%s\" is not a game code." % address)
		return
	_mode = Mode.JOIN
	menu.show_connecting("Connecting...")
	_connect_to(parts[0], parts[1], "")


# --- Playing ----------------------------------------------------------------------------------------------

func _connect_to(address: String, port: int, token: String, map_path := "") -> void:
	_new_client(token, map_path)
	client.join(address, port, Settings.text("player_name"), _my_class(), token)
	_keep_stage()


## The class they played last, if they still have it.
func _my_class() -> int:
	return Progress.class_or_first(ClassDef.load_all(), int(Settings.num("class_index")))


## "map_path": if we know already which map it is.
func _new_client(token: String, map_path := "") -> void:
	_local = token != ""
	client = GameClient.new()
	client.map_path = map_path
	client.mode = ["practice", "host", "quick", "quick", "join", "join"][_mode]
	client.visible = stage == null
	client.squad = squad.tag()
	client.party = squad.party() if _move == null and _changing == "" else 1
	add_child(client)
	client.joined.connect(_on_joined)
	client.closed.connect(_on_closed)
	client.moving.connect(_on_moving)
	client.next_place.connect(_on_next_place)
	client.host_lost.connect(_on_host_lost)
	client.place_known.connect(func(title: String) -> void:
		if menu != null:
			menu.show_connecting("Loading %s..." % title))
	client.need_code.connect(func(code: String, varies: bool) -> void:
		if menu != null:
			menu.show_trouble())


## Keeps showing the menu scene until we're really in.
func _keep_stage() -> void:
	if stage != null and client != null:
		client.visible = false
		stage.take_camera()


func _on_joined() -> void:
	_following = false
	if stage != null:
		stage.queue_free()
		stage = null
	if menu != null:
		menu.queue_free()
		menu = null
	client.visible = true
	client.map.light()
	client.camera.make_current()
	if _move != null:
		_after_move()
		return
	var cover := _loading_cover() if _changing == "" else null
	Graphics.match_shown()
	await client.warm_up()
	_changing = ""
	if cover != null:
		cover.queue_free()
	if client == null or client.status != GameClient.Status.PLAYING:
		return
	hud = Hud.new()
	hud.client = client
	add_child(hud)
	client.host_info_changed.connect(_on_host_info)
	_on_host_info()
	if client.deployed: # back in a match they were in before
		_grab_mouse()
	elif not client.can_vote(): # then it opens after that
		_open_picker()


## The next match is on another map. The line to the host stays as it is, everything else is set up anew.
func _on_next_place(path: String) -> void:
	var old := client
	if old == null or _move != null or _changing != "" or _quitting:
		return
	_changing = MapList.of(path).title
	if old.got_in:
		_show_cover()
	elif menu != null:
		menu.show_connecting("Loading %s..." % _changing)
	_close_overlay()
	var wanted := old.next_class if old.deployed else _my_class()
	var line := old.hand_line()
	var token := _token if _local else "" # only the one who hosts has one
	client = null
	old.leave()
	old.queue_free()
	if hud != null:
		hud.queue_free()
		hud = null
	# So that the text is on the screen, and the old map is gone before the new one takes its place.
	for i in 3:
		await get_tree().process_frame
	if _quitting or client != null or _move != null or _changing == "":
		line.close()
		return
	_new_client(token, path)
	client.adopt(line, Settings.text("player_name"), wanted, token)
	_keep_stage()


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
		hud.toast("%sYou are the host. Players join through Quick Match." % ("No open matches found.\n" if _quick_note == "" else _quick_note + "\n"))
	elif client.host_reached > 0:
		_told_host = true
		hud.toast("Game code:  %s\nFriends enter it under \"Custom Match\"." % client.host_code)


func _on_closed(reason: String) -> void:
	if _move != null and client != null and not client.got_in and not _quitting:
		_not_there.call_deferred() # the next host didn't work out, so on to the one after
		return
	if server_pid > 0 and not _server_alive() and _server_exit == 3:
		reason = "Port %d is already in use on this PC. Close the other program, or change the port under Custom Match > Host." % int(Settings.num("host_port"))
	var was_in := client != null and client.got_in
	_moving_on = _moving_on or reason == Protocol.MOVING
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
		_quick_search("The host left. Searching for another match...")
	else:
		_try_next_game()


func _drop_client() -> void:
	_end_move()
	_changing = ""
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
	var goes_on := _match_goes_on()
	_drop_client()
	if goes_on:
		_let_go()
	else:
		_stop_server()
	if not _quitting:
		_open_menu(message)


## The player pressed Cancel while something was starting.
func _stop_everything() -> void:
	_token = ""
	if _quick != null:
		_quick.queue_free()
		_quick = null
	_quick_games.clear()
	_end_match("")


## We're the host, and somebody else is still playing.
func _match_goes_on() -> bool:
	return client != null and client.is_host and client.can_move and client.company() > 0 and (server != null or _server_alive())


## The server on this PC keeps the match going until somebody else has taken over, and then stops
## by itself. So don't wait for it.
func _let_go() -> void:
	if server != null:
		var s := server
		server = null
		if _quitting:
			s.stop() # no time for a proper goodbye, but the others know what to do
			return
		s.stopped.connect(func(_reason: String) -> void: s.queue_free())
		s.hand_over()
		_last_server = s
		return
	var pid := server_pid
	_last_pid = pid
	server_pid = -1
	if not _quitting: # just in case it hangs
		get_tree().create_timer(90.0).timeout.connect(func() -> void:
			if OS.is_process_running(pid):
				OS.kill(pid))


func _last_match_runs() -> bool:
	return (_last_pid > 0 and OS.is_process_running(_last_pid)) or (is_instance_valid(_last_server) and _last_server.running)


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
		var goes_on := _match_goes_on()
		_drop_client()
		if goes_on:
			_let_go()
		else:
			_stop_server()
	LogBook.wait()
	get_tree().quit()


func _process(_dt: float) -> void:
	# The menu tune also plays under the final score.
	var in_match := client != null and hud != null and client.status == GameClient.Status.PLAYING and client.phase != Protocol.Phase.ENDED
	Sfx.music("match" if in_match else "menu")
	_tell_squad()
	if client == null:
		return
	var picker := overlay as ClassPicker
	client.say_choosing(picker != null and client.deployed)
	if picker != null and client.deployed:
		picker.show_waiting(not client.alive, client.respawn_seconds())
	client.controls_on = overlay == null and hud != null and _cover == null and not client.can_vote()
	_update_vote()
	if client.is_host and server_pid > 0 and _move == null and client.status == GameClient.Status.PLAYING and not _server_alive():
		client.server_died()
	_update_cover()
	if client.status == GameClient.Status.CONNECTING and server_pid > 0 and not _server_alive():
		client._close("The server stopped. Details: server.log")


## After a match the mouse pointer is there for the vote on the next map.
func _update_vote() -> void:
	var on := client.can_vote() and hud != null and _cover == null
	if on == _voting:
		return
	_voting = on
	if on and (overlay is ClassPicker or overlay is BigMap): # they would cover the maps to vote for
		_close_overlay()
	if not on and overlay == null and hud != null and _cover == null and _changing == "" and not client.deployed:
		_open_picker() # they hadn't picked a class yet when the vote began
	if overlay != null or _cover != null:
		return
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_grab_mouse()


func _grab_mouse() -> void:
	if client != null and client.can_vote() and hud != null:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if DisplayServer.window_is_focused() and _cover == null:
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
	client.check_spawn_pick()
	var spawn_before := client.spawn_pick
	var p := ClassPicker.create(client.defs, client.my_team(), client.next_class if not first else int(Settings.num("class_index")), int(Settings.num("look")), first)
	p.client = client
	p.deployed.connect(func(i: int) -> void:
		Settings.put("class_index", i)
		Settings.save_file()
		var armed := MyGear.outfit(client.defs, i) != client.kit
		var moved := client.spawn_pick != spawn_before
		var wait := client.alive and (armed or moved)
		var life := client.spawn_count
		client.deploy(i)
		_close_overlay()
		if wait:
			# If we're still at the base the switch happens right away and this never shows.
			await get_tree().create_timer(0.7).timeout
			if client != null and hud != null and client.alive and client.spawn_count == life and client.next_class == i:
				hud.say("%s after respawn" % (client.defs[i].display_name if client.class_index != i else ("New weapons" if armed else "New spawn")), "", 2.5))
	p.look_changed.connect(func() -> void:
		Settings.save_file()
		client.send_look())
	p.cancelled.connect(_open_pause if first else _close_overlay)
	_open_overlay(p)


func _open_pause() -> void:
	var p := PauseMenu.new()
	p.client = client
	p.resume.connect(func() -> void:
		if client.deployed or client.can_vote():
			_close_overlay()
		else:
			_open_picker())
	p.change_class.connect(_open_picker)
	p.leave.connect(func() -> void: _end_match(""))
	_open_overlay(p)


func _unhandled_input(event: InputEvent) -> void:
	if client == null or client.status != GameClient.Status.PLAYING or _cover != null:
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
	elif event.is_action_pressed("big_map") and hud != null and not _voting:
		get_viewport().set_input_as_handled()
		var big := BigMap.new()
		big.client = client
		big.closed.connect(_close_overlay)
		_open_overlay(big)
	elif event.is_action_pressed("pick_class"):
		get_viewport().set_input_as_handled()
		_open_picker()
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not _voting:
		_grab_mouse()


# --- When the host leaves ------------------------------------------------------------------------------------
#
# HostMove finds the way to the next host. This is what the player sees of it, and the changing over.


func _on_moving(step: Protocol.Move, heir: int, gen: int) -> void:
	match step:
		Protocol.Move.PREPARE:
			var list: Array[int] = [heir]
			_start_move(HostMove.Why.LEAVING, list, gen)
			if hud != null:
				hud.say("The host is leaving", ("Your PC takes over" if _move.is_me else "%s takes over" % _move.name_of(heir)), 6.0)
		Protocol.Move.NOW:
			if _move == null:
				_start_move(HostMove.Why.LOST, client.heirs_left(), gen)
			_move.go()
			_show_cover()
		Protocol.Move.GONE:
			if _move == null or _move.why != HostMove.Why.LOST:
				_start_move(HostMove.Why.LOST, client.heirs_left(), client.gen + 1)
				_show_cover()
		Protocol.Move.ELSEWHERE:
			_start_move(HostMove.Why.RETURN, [] as Array[int], gen)
			if hud != null:
				hud.say("The others moved to another host", "Connecting...", 12.0)


func _on_host_lost(only_us: bool) -> void:
	if _move != null and _move.why != HostMove.Why.RETURN:
		return # it's on its way already
	if only_us:
		_start_move(HostMove.Why.RETURN, [] as Array[int], client.gen)
		_move.may_return()
		if hud != null:
			hud.say("Connection lost", "Reconnecting...", 40.0)
	else:
		_start_move(HostMove.Why.LOST, client.heirs_left(), client.gen + 1)
		_show_cover()


func _start_move(why: HostMove.Why, list: Array[int], gen: int) -> void:
	if _move != null:
		if _move.is_me:
			_stop_own_server()
		_move.close()
		_move.queue_free()
	_move = HostMove.new()
	_move.start_server = _take_over
	_move.stop_server = _stop_own_server
	_move.server_runs = func() -> bool: return server != null or _server_alive()
	_move.broker = _test_option("--broker=").uri_decode()
	_move.stun = _stun()
	add_child(_move)
	_move.trying.connect(_update_cover)
	_move.ready_to_go.connect(_change_over)
	_move.gave_up.connect(_on_move_failed.bind(why))
	_move.never_mind.connect(_on_never_mind)
	_move.begin(why, client, list, gen)


## This PC goes on with the match: starts a server with the same rules and the same game code, on
## the port that everybody's router knows already.
func _take_over(m: HostMove) -> bool:
	var t := Baton.from_bytes(m.baton)
	if t == null:
		return false
	if server_pid > 0: # our own server broke down, or hangs
		if OS.is_process_running(server_pid):
			OS.kill(server_pid)
		server_pid = -1
	var o := GameServer.Options.new()
	o.port = m.local_port
	o.server_name = t.server_name
	o.map_path = t.map_path
	o.places = GameServer.Place.read_all(t.places)
	o.team_size = t.team_size
	o.bot_fill = t.bot_fill
	o.bots = t.bots
	o.bot_skill = t.bot_skill
	o.score_limit = t.score_limit
	o.time_limit_minutes = t.time_limit_minutes
	o.open_to_all = t.open_to_all
	o.listed = t.listed
	o.broker = m.broker
	o.stun_servers = m.stun
	o.host_token = m.token
	o.resume = true
	o.gen = m.gen
	o.code = t.code
	o.game_id = t.game_id
	o.external = m.me.seen
	o.external_six = m.me.six
	o.six_port = m.six_port if m.me.six != "" else 0
	o.strict = m.me.varies
	_start_server(o)
	return true


func _stop_own_server() -> void:
	if server != null:
		server.stop("")
		server.queue_free()
		server = null
	if server_pid > 0:
		if OS.is_process_running(server_pid):
			OS.kill(server_pid)
		server_pid = -1


## Everything is ready: hang up here, and go on there.
func _change_over() -> void:
	var m := _move
	var old := client
	if old != null and hud == null: # still loading the old match
		_show_cover()
	_show_cover()
	_close_overlay()
	if old != null:
		var was_host := old.is_host
		m.log = old.log
		old.log = null
		m.tally = old.tally
		old.tally = null
		m.wanted_class = old.next_class if old.deployed else _my_class()
		client = null
		if was_host:
			old.close_server()
		old.leave()
		old.queue_free()
		if was_host and not m.is_me:
			_stop_server()
	if hud != null:
		hud.queue_free()
		hud = null
	_told_host = false
	# The old match has to be gone completely before the new one is set up in the same place.
	await get_tree().process_frame
	await get_tree().process_frame
	if _quitting or _move != m or client != null:
		return
	if m.is_me:
		_mode = Mode.QUICK_HOST if _mode in [Mode.QUICK_JOIN, Mode.QUICK_HOST] else Mode.HOST
	elif _mode == Mode.HOST:
		_mode = Mode.JOIN
	elif _mode == Mode.QUICK_HOST:
		_mode = Mode.QUICK_JOIN
	_token = m.token if m.is_me else ""
	_new_client(_token, m.map_path)
	client.log = m.log
	m.log = null
	client.tally = m.tally
	m.tally = null
	client.baton = m.baton # until the new host sends us a fresh one
	client.adopt(m.caller, Settings.text("player_name"), m.wanted_class, _token, m.baton)


## In the match again, on another host.
func _after_move() -> void:
	hud = Hud.new()
	hud.client = client
	add_child(hud)
	client.host_info_changed.connect(_on_host_info)
	_told_host = true
	if client.is_host and _move.is_cut_off():
		hud.toast("Offline. Playing with bots.\nReconnects when your internet is back.", 14.0)
	elif client.is_host:
		hud.toast("You are the host now.\nGame code (unchanged):  %s" % client.game_code, 14.0)
	elif _move.heir != 0:
		hud.toast("%s is hosting now." % _move.name_of(_move.heir), 8.0)
	else:
		hud.toast("You're back in the match.", 8.0)
	_move.close()
	_move.queue_free()
	_move = null
	if not client.deployed:
		if _cover != null:
			_cover.fade()
			_cover = null
		_open_picker()


## Connected, but the next host didn't let us in, or is gone as well.
func _not_there() -> void:
	if client != null:
		var log := client.log
		client.log = null
		var tally := client.tally
		client.tally = null
		client.leave()
		client.queue_free()
		client = null
		if _move != null:
			_move.log = log
			_move.tally = tally
	if _move != null:
		_move.again()


func _on_move_failed(why: HostMove.Why) -> void:
	if why == HostMove.Why.RETURN and client != null and client.status == GameClient.Status.PLAYING and not client.is_cut():
		_end_move() # then stay here, with the bots
		if hud != null:
			hud.say("The others can't be reached", "The match continues here.", 5.0)
		return
	var quick := _mode in [Mode.QUICK_JOIN, Mode.QUICK_HOST]
	if _move != null and _move.log != null:
		if _move.log.seconds() >= LogBook.SHORTEST:
			LogBook.save(_move.log)
		_move.log = null
	_pay_for_move()
	_end_match.call_deferred("" if quick else ("Connection to the match lost." if why == HostMove.Why.RETURN else "The host left and no other player could be reached."))
	if quick and not _quitting:
		_quick_search.call_deferred("The host is gone. Searching for another match...")


func _on_never_mind() -> void:
	_end_move()
	if client != null:
		client.found_again()
	if hud != null:
		hud.say("You're back", "", 2.0)


## Nobody could go on with the match, or we left while it was moving. What we did in it still counts.
func _pay_for_move() -> void:
	if _move != null and _move.tally != null:
		if _move.tally.report == null and _move.tally.total().played > 0.0:
			_move.tally.settle(MatchTally.End.CUT_OFF)
		_move.tally = null


func _end_move() -> void:
	_pay_for_move()
	if _move != null:
		_move.close()
		_move.queue_free()
		_move = null
	if _cover != null:
		_cover.queue_free()
		_cover = null


func _show_cover() -> void:
	if _cover != null:
		return
	var picture: Texture2D = null
	if DisplayServer.get_name() != "headless" and client != null and client.visible:
		if hud != null: # only the city, without older messages in front of it
			hud.visible = false
			RenderingServer.force_draw(false)
			hud.visible = true
		var image := get_viewport().get_texture().get_image()
		if image != null and not image.is_empty():
			picture = ImageTexture.create_from_image(image)
	_cover = MoveCover.new("", "", picture)
	_cover.leave.connect(func() -> void: _end_match(""))
	add_child(_cover)
	_update_cover()


func _update_cover() -> void:
	if _cover == null:
		return
	if _changing != "":
		_cover.say("Next map: %s" % _changing, "Loading...")
	elif _move != null:
		var title := "The host is gone" if _move.why == HostMove.Why.LOST else "The host left"
		if _move.why == HostMove.Why.RETURN:
			_cover.say("Found the others", "Joining them...")
		elif _move.is_cut_off():
			_cover.say("No internet connection", "Continuing with bots...")
		elif _move.is_me:
			_cover.say(title, "Your PC takes over...")
		elif _move.heir != 0:
			_cover.say(title, "%s takes over..." % _move.name_of(_move.heir))
		else:
			_cover.say(title, "Looking for the others...")
	elif client != null and client.status == GameClient.Status.PLAYING:
		if client.alive or (client.match_waiting == 0 and not client.deployed) or client.phase == Protocol.Phase.ENDED:
			_cover.fade()
			_cover = null
			if overlay == null:
				_grab_mouse()
		elif client.match_waiting > 0:
			_cover.say("Almost there", "Waiting for %s..." % ("one more player" if client.match_waiting == 1 else "%d more players" % client.match_waiting))
