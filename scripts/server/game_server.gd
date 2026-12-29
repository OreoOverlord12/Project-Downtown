class_name GameServer
extends Node
## The referee. Runs the whole match and tells every player what happened.
## It never draws anything, so it works the same inside the game, as a hidden helper
## process, or alone on a spare PC.

signal started
signal stopped(reason: String)
signal log_line(text: String)

const HISTORY := 64 ## ticks of remembered positions, for rewinding shots
const CAR_HIT_RADIUS := 0.27
const CAR_BLAST_RADIUS := 3.0 ## how close to it an explosion destroys an RC car
const STARTED := 90 ## after this many messages from the controls a player's PC has settled down

## A map the next match could be on, and the rules there.
class Place:
	var path := ""
	var team_size := 8
	var bot_fill := 6
	var score_limit := 50

	## For the command line, and back.
	func text() -> String:
		return "%s:%d:%d:%d" % [MapList.of(path).id, team_size, bot_fill, score_limit]

	static func read(from: String) -> Place:
		var parts := from.split(":")
		if parts.size() != 4 or not MapList.has(MapList.of(parts[0]).path):
			return null
		var p := Place.new()
		p.path = MapList.of(parts[0]).path
		p.team_size = clampi(int(parts[1]), 1, GameConst.MAX_TEAM)
		p.bot_fill = clampi(int(parts[2]), 0, GameConst.MAX_TEAM)
		p.score_limit = maxi(int(parts[3]), 0)
		return p

	static func read_all(from: String) -> Array[Place]:
		var out: Array[Place] = []
		for part in from.split(",", false).slice(0, 8):
			var p := read(part)
			if p != null:
				out.append(p)
		return out

	static func all_text(places: Array[Place]) -> String:
		return ",".join(places.map(func(p: Place) -> String: return p.text()))


class Options:
	var port := GameConst.DEFAULT_PORT
	var server_name := About.title()
	var map_path := GameConst.CITY
	var places: Array[Place] = [] ## people vote on these after each match. With one or none it's always the same map
	var team_size := GameConst.MAX_TEAM ## how many real people fit on a team
	var bot_fill := 6 ## bots fill each team up to this many players
	var bots := true
	var bot_skill := 1
	var score_limit := 50
	var time_limit_minutes := 15
	var local_only := false ## practice: nobody else can join
	var listed := false ## a custom match that's on the list for everybody. Quick Match leaves it alone
	var open_to_all := false ## strangers can find this game with Quick Match
	var use_internet := true ## ask the router to let friends in
	var host_token := "" ## proves which player started this server
	var quit_with_host := false
	var host_pid := 0 ## the game that started this server, on the same PC
	var stun_servers: Array[String] = []
	var broker := "" ## address of the meeting point for Quick Match, if not the usual one
	# Only when this server goes on with the match of a host who left. The rest comes in the baton.
	var resume := false
	var gen := 0 ## how many times this match has moved
	var code := ""
	var game_id := ""
	var external := "" ## how the internet sees our port; the player's game found out already
	var external_six := ""
	var six_port := 0
	var strict := false

class Player:
	var id := 0
	var name := "Player"
	var team := 0
	var class_index := 0
	var next_class := 0
	var look := 0 ## see CharacterModel: skin color, chosen by the player
	var number := Protocol.NO_NUMBER ## on the shirt
	var sights := PackedByteArray() ## on their guns, only for others to see
	var worn := PackedByteArray() ## camos and weapon skins, only for others to see
	var stat_code := "" ## see PlayerCode; only for logbooks
	var proof := "" ## so we recognize them when they come back, see Baton
	var squad := 0 ## the same number for friends who play together, 0 = alone
	var deployed := false ## has picked a class; until then they only watch
	var home := 0 ## the spawn they have picked, from 1. 0: the safest one
	var choosing := false ## has the class screen open: no respawn until they're done
	var is_bot := false
	var is_host := false
	var peer: ENetPacketPeer
	var brain: BotBrain
	var decoy_of := 0 ## the player this is only a copy of
	var weak_def: ClassDef ## a decoy's weaker numbers
	var gear := Gear.new() ## the guns they want from their next life on
	var kit: ClassDef ## their class with the guns they have in this life

	var state := PlayerState.new()
	var alive := false
	var health := 0
	var spawn_count := 0
	var spawn_yaw := 0.0
	var spawn_tick := 0
	var respawn_tick := 0
	var protect_until := 0
	var yaw_q := 0
	var pitch_q := 0

	var kills := 0
	var deaths := 0
	var assists := 0
	var damage := 0 ## to enemies, decoys not counted, and never more than they had left
	var played := 0 ## seconds in which they took part in this match, see _count_time()
	var awake_at := 0 ## when they last touched the controls
	var _touch := 0
	var ping_ms := 0
	var last_attacker := 0
	var last_attacker_tick := 0
	var hurt_by := {} ## everybody who hurt them in this life, and when they last did
	var ready_at: Array[int] = [] ## for every class: when its special is ready. Dying doesn't reset it
	var burn_until := 0
	var burn_by := 0
	var burns: GrenadeDef ## what set them on fire
	var mark_at := -1000 ## when they last pointed at something for their squad
	var marked_until := 0 ## a ping grenade found them
	var dazed_until := 0
	var dazed_for := 0 ## ticks: how long the whole thing takes

	var cmds: Array[PlayerCmd] = []
	var last_seq := 0
	var tokens := 10.0
	var starving := 0
	var queue_low := 99
	var queue_window := 0
	var echo_ms := 0
	var echo_at := 0
	var heard := 0 ## messages with input so far, up to STARTED
	var last_input_at := 0
	var chat_room := 5.0 ## how many messages they can write right away
	var chat_at := 0
	var hears_voices := false
	var voice_room := 0.0 ## how many pieces of talking they can send right away
	var voice_at := 0
	var voices_near: Dictionary[int, Vector2i] = {} ## who talks close to them: how far (in cm), and when last

	var car_hp := 0.0 ## 1 = fine, 0 = it blows up
	var slammed: Array[int] = [] ## who this charge already hit

	var hist_pos := PackedVector3Array()
	var hist_crouch := PackedByteArray()
	var hist_car := PackedVector3Array() ## the RC car, or INF while there is none
	var hist_spawn := PackedInt32Array() ## spawn_count, or -1 while dead

	func _init() -> void:
		hist_pos.resize(HISTORY)
		hist_crouch.resize(HISTORY)
		hist_car.resize(HISTORY)
		hist_car.fill(Vector3.INF)
		hist_spawn.resize(HISTORY)
		hist_spawn.fill(-1)

class Pack:
	var pos := Vector3.ZERO
	var ready_at := 0
	var spots := PackedVector3Array() ## one in every room of its house
	var only := -1 ## the team that starts in this house, the other one can't get in. For the bots

	## To another room.
	func move() -> void:
		if spots.size() > 1:
			var others := Array(spots).filter(func(p: Vector3) -> bool: return p != pos)
			pos = others.pick_random()

## A claymore that somebody put down.
class Mine:
	var id := 0
	var owner := 0
	var team := 0
	var at := Transform3D.IDENTITY
	var def: GrenadeDef
	var since := 0
	var trips_at := 0 ## somebody walked in front of it: goes off then

## The burning floor where Carl's Molotov broke.
class Blaze:
	var id := 0
	var owner := 0
	var team := 0
	var def: GrenadeDef
	var spots := PackedVector3Array() ## on the floor, FLAME_GAP apart
	var middle := Vector3.ZERO
	var until := 0

class Drop:
	var id := 0
	var pos := Vector3.ZERO
	var gone_at := 0

var opts := Options.new()
var tick := 0
var running := false
var defs: Array[ClassDef] = []
var players: Dictionary[int, Player] = {}
var sides: Array[Array] = [[], []] ## the same people by team, copies included, as of the start of this tick
var world := SimWorld.new()
var map: GameMap
var wreck := Wreckage.new() ## everything that breaks, except for doors and windows
var car_fires := CarFires.new() ## the parked cars, the truck and the bus: how hurt they are, which burn
var nav: BotNav
var bot_map := BotMap.new()
var homes := HomePicker.new()
var packs: Array[Pack] = []
var drops: Array[Drop] = [] ## what people who got killed left behind
var _next_drop := 1
var grenades: Array[Grenade] = [] ## in the air or on the ground, about to go off
var _next_grenade := 1
var mines: Array[Mine] = []
var blazes: Array[Blaze] = []

var phase := Protocol.Phase.PLAYING
var scores: Array[int] = [0, 0]
var phase_end_tick := 0
var winner := -1
var match_no := 0 ## counts up with every match on this server
var match_began := 0 ## the tick it started
var ballot: Array[Place] = [] ## after a match: the maps to vote on
var votes: Dictionary[int, int] = {} ## player -> which one
var _ballot_dirty := false
var _over_at := 0 ## the tick the match ended

var router: RouterHelper
var listing: OpenListing
var external_address := ""
var external_six := "" ## the same for the newer kind of address
var code := "" ## what friends type to join
var game_id := Crypto.new().generate_random_bytes(8).hex_encode()
var gen := 0 ## how many times this match has moved to another host

# Moving the match to somebody else's PC
var heirs := Heirs.new()
var handing_over := false ## our host left, and the match goes on here until the next host is ready
var waiting_for_baton := false ## we are the next host, and don't know the score yet
var gathering_until := 0 ## everybody is on their way over to us; nobody starts before then
var _gather_told := 0
var _seats: Array[Baton.Seat] = [] ## people who aren't here right now, but were
var _early: Array[Array] = [] ## who said hello before we had the baton: [peer, message]
var _key := Crypto.new().generate_random_bytes(8) ## only people in this match know it
var _cards_due := false
var _heirs_at := 0
var _baton_due := false ## every second
var _baton_for_all := false ## every three seconds, and right after a kill or when somebody comes in
var _heir := 0
var _heir_at := 0
var _heir_ready_at := 0
var _heirs_tried: Array[int] = []
var _nobody_can := false
var _movers_ready := {}
var _hand_over_at := 0
var _moved_at := 0 ## everybody was told to go; we only wait for them to hang up
var _six_host: ENetConnection ## the newer kind of address has a port of its own after a move
var _ready_at := 0

var _host: ENetConnection
var _lan: PacketPeerUDP
var _viewport: SubViewport
var _pending: Dictionary = {} ## peer -> connect time, until they say hello
var _loading: Dictionary[ENetPacketPeer, int] = {} ## who is loading the next map, and which seat is theirs
var _held: Dictionary[int, Dictionary] = {} ## squad -> places kept free for the rest of it: team, seats, until
var _old_prints: Array[int] = [] ## of the maps before this one
var _by_peer: Dictionary = {}
var _next_id := 1
var _shots: Array[PackedByteArray] = []
var _shot_owners: Array[int] = []
var _ev := SimEvents.new()
var _rng := RandomNumberGenerator.new()
var _map_print := 0
var _roster_dirty := true
var _match_dirty := true
var _punch: Array[Dictionary] = []
var _knocks: Array[Dictionary] = [] ## for friends with a strict router: see ManyDoors
var _openers: Array[Dictionary] = [] ## the same when our own router is the strict one
var _side: Array[Dictionary] = [] ## extra ways into this match that came out of that
var _tries: Array[int] = []
var _host_seen := false
var _host_gone_at := 0

# Health numbers for testing and for the server window
var stat_tick_usec := 0.0
var stat_snapshot_most := 0 ## bytes, the biggest one so far
var stat_tick_worst := 0
var stat_bytes_out := 0.0
var stat_bytes_in := 0.0
var kill_log: Array[int] = [] ## how the last few people died


func start(options: Options) -> void:
	opts = options
	_rng.randomize()
	name = "GameServer"
	defs = ClassDef.load_all()
	gen = opts.gen
	if not opts.local_only:
		code = opts.code if opts.code != "" else OpenListing.new_code()
	if opts.game_id != "":
		game_id = opts.game_id
	_load_map()

	router = RouterHelper.new()
	add_child(router)
	if opts.resume:
		external_address = opts.external
		external_six = opts.external_six
		router.external = external_address
		router.mapping_varies = opts.strict
	elif opts.use_internet and not opts.local_only:
		say("Checking the internet connection...")
		external_address = await router.find_external_address(opts.port, opts.stun_servers)
		if not is_inside_tree():
			return
		external_six = await router.find_six(opts.port, opts.stun_servers)
		if not is_inside_tree():
			return
		say("Internet address: %s. Newer kind: %s." % ["found" if external_address != "" else "not found", "found" if external_six != "" else "none"])
	var err := await _open_port()
	if err != OK:
		say("Could not open port %d (%s)." % [opts.port, error_string(err)])
		stopped.emit("Port %d is already being used by another program. Close the other game or pick a different port." % opts.port)
		return
	if not opts.local_only:
		_open_lan()
		if opts.use_internet:
			router.finished.connect(_on_router_finished)
			router.open_port(opts.port)
			listing = OpenListing.new()
			listing.setup(self, code, game_id)
			add_child(listing)
			if opts.resume:
				router.learn_servers(opts.stun_servers)
	_ready_at = Time.get_ticks_msec()
	running = true
	if opts.resume:
		waiting_for_baton = true
	else:
		_new_match()
		_balance_bots()
	say("Server ready on port %d. Map check %d." % [opts.port, _map_print])
	started.emit()


## The map of the options, and everything that only knows this one.
func _load_map() -> void:
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.size = Vector2i(2, 2)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	map = (load(opts.map_path) as PackedScene).instantiate() as GameMap
	# The server doesn't need lights or a sky.
	for n in map.find_children("*", "", true, false):
		if n is Light3D or n is WorldEnvironment:
			n.free()
	_viewport.add_child(map)
	_map_print = map.fingerprint()
	world.setup(_viewport.find_world_3d())
	map.add_doors(world)
	_map_doors()
	map.add_windows(world)
	map.add_props(world)
	for spots in map.get_health_places():
		var pack := Pack.new()
		pack.spots = spots
		pack.pos = Array(spots).pick_random()
		for team in 2:
			if map.get_spawns(team).any(func(t: Transform3D) -> bool: return Array(spots).any(func(p: Vector3) -> bool: return p.distance_to(t.origin) < 4.0)):
				pack.only = team
		packs.append(pack)
	nav = BotNav.new()
	nav.build(map, world)
	wreck.setup(self)
	car_fires.setup(self, map.vehicles)
	bot_map.setup(map, nav, world)
	homes.setup(self)


func _open_port() -> Error:
	var err := ERR_CANT_CREATE
	if opts.resume:
		# The player's game has just let go of these ports. Everybody's router knows them already.
		for attempt in 60:
			_host = ENetConnection.new()
			err = _host.create_host_bound("0.0.0.0", opts.port, GameConst.MAX_HUMANS + 8, GameConst.CHANNELS)
			if err == OK:
				break
			_host = null
			await get_tree().create_timer(0.1).timeout
		if err == OK and opts.six_port > 0:
			_six_host = ENetConnection.new()
			if _six_host.create_host_bound("*", opts.six_port, GameConst.MAX_HUMANS + 8, GameConst.CHANNELS) == OK:
				_side.append({"host": _six_host, "ip": "", "port": 0, "until": 0, "stays": true})
			else:
				_six_host = null
		return err
	# After a crash the old server may need a few seconds to notice, so keep trying.
	for attempt in 36:
		var ways: Array = ["127.0.0.1"] if opts.local_only else (["*", "0.0.0.0"] if attempt == 0 else ["0.0.0.0"])
		for bind_ip: String in ways:
			_host = ENetConnection.new()
			err = _host.create_host_bound(bind_ip, opts.port, GameConst.MAX_HUMANS + 8, GameConst.CHANNELS)
			if err == OK:
				return OK
			_host = null
		if attempt == 0:
			say("Port %d is busy, waiting for it..." % opts.port)
		await get_tree().create_timer(1.0).timeout
	return err


func _open_lan() -> void:
	_lan = PacketPeerUDP.new()
	if _lan.bind(GameConst.LAN_PORT, "0.0.0.0") != OK:
		_lan = null


## Without a reason nobody gets told anything: they have all gone on to the next host.
func stop(reason := "The host closed the game.") -> void:
	if _host != null:
		var b := Wire.message(Protocol.S.BYE)
		Wire.put_text(b, reason)
		if reason != "" and can_move() and not waiting_for_baton and not _nobody_can and not _guests().is_empty():
			# No time to hand over properly, but the others can go on without us.
			b = _move_message(Protocol.Move.GONE)
		var everybody := _host.get_peers()
		for w in _side:
			everybody.append_array((w.host as ENetConnection).get_peers())
		for peer: ENetPacketPeer in everybody:
			if peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
				if reason != "":
					peer.send(GameConst.CH_CONTROL, b.data_array, ENetPacketPeer.FLAG_RELIABLE)
				peer.peer_disconnect_later()
		# Give the goodbye a moment to leave.
		for i in 12:
			_host.service(5)
			for w in _side:
				(w.host as ENetConnection).service(0)
		_host.destroy()
		_host = null
	for o in _openers:
		(o.doors as ManyDoors).close()
	for w in _side:
		(w.host as ENetConnection).destroy()
	_openers.clear()
	_side.clear()
	_six_host = null
	if router != null:
		router.close_port()
	if _lan != null:
		_lan.close()
		_lan = null
	if running:
		running = false
		stopped.emit(reason)


func _exit_tree() -> void:
	if _host != null:
		stop()
	if nav != null:
		nav.cleanup()
	world.cleanup()


func map_print() -> int:
	return _map_print


## This PC's addresses at home, for people in the same house.
func local_addresses() -> Array[String]:
	var out: Array[String] = []
	for ip in IP.get_local_addresses():
		if ip.count(".") == 3 and not ip.begins_with("127.") and not ip.begins_with("169.254."):
			out.append("%s:%d" % [ip, opts.port])
	return out.slice(0, 4)


func say(text: String) -> void:
	print("[server] ", text)
	log_line.emit(text)


# --- Main loop -------------------------------------------------------------------


func _physics_process(_delta: float) -> void:
	if not running:
		return
	var began := Time.get_ticks_usec()
	_poll()
	if not running:
		return
	tick += 1
	if not bot_map.is_done():
		bot_map.work(5000)
	if waiting_for_baton or _moved_at > 0:
		_only_talk()
		return
	_update_match()
	if gathering_until > 0:
		_update_gathering()
	_shots_expire()
	for side in sides:
		side.clear()
	for p: Player in players.values():
		sides[p.team].append(p)
	for p: Player in players.values():
		_run_player(p)
	_update_decoys()
	_update_doors()
	nav.update()
	_update_packs()
	_update_drops()
	_update_grenades()
	_update_mines()
	_update_blazes()
	car_fires.update()
	for p: Player in players.values():
		var slot := tick % HISTORY
		p.hist_pos[slot] = p.state.pos
		p.hist_crouch[slot] = p.state.crouch
		p.hist_car[slot] = p.state.car_pos if p.state.car_on else Vector3.INF
		p.hist_spawn[slot] = p.spawn_count if p.alive else -1
		if not p.alive and p.decoy_of == 0 and phase == Protocol.Phase.PLAYING and p.respawn_tick > 0 and tick >= p.respawn_tick and not p.choosing and gathering_until == 0:
			_spawn(p)
	if _roster_dirty or tick % 120 == 0:
		_roster_dirty = false
		_send_roster()
	if _ballot_dirty:
		_ballot_dirty = false
		_broadcast(GameConst.CH_CONTROL, _ballot_message())
	if _match_dirty or tick % 300 == 0:
		_match_dirty = false
		_broadcast(GameConst.CH_CONTROL, _match_message())
	if tick % GameConst.SNAPSHOT_EVERY == 0:
		_send_snapshots()
		_shots.clear()
		_shot_owners.clear()
	if _cards_due and tick % 20 == 0:
		_cards_due = false
		_send_cards()
		_choose_heirs()
	if handing_over:
		_update_hand_over()
		if _host == null:
			return
	_work_the_lines()
	if tick % 60 == 0:
		_every_second()
		if _host == null:
			return
	if _baton_due and tick % 6 == 0:
		_pass_on_baton(_baton_for_all)
		_baton_due = false
		_baton_for_all = false
	var took := Time.get_ticks_usec() - began
	stat_tick_usec = lerpf(stat_tick_usec, took, 0.02)
	stat_tick_worst = maxi(stat_tick_worst, took)


## Between two hosts there is no match to run, only people to talk to.
func _only_talk() -> void:
	if _moved_at > 0:
		var gone := _by_peer.is_empty() and Time.get_ticks_msec() - _moved_at > 300
		if gone or Time.get_ticks_msec() - _moved_at > 4000:
			say("The match has moved on.")
			stop("")
			return
	_work_the_lines()
	if tick % 60 == 0:
		_every_second()


func _work_the_lines() -> void:
	_update_punch()
	_update_knocks()
	_update_openers()
	_host.flush()
	for w in _side:
		(w.host as ENetConnection).flush()


func _every_second() -> void:
	stat_bytes_out = lerpf(stat_bytes_out, _host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA), 0.5)
	stat_bytes_in = lerpf(stat_bytes_in, _host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA), 0.5)
	var now := Time.get_ticks_msec()
	for peer: ENetPacketPeer in _pending.keys():
		if now - int(_pending[peer]) > (60000 if waiting_for_baton else 40000): # a slow PC loads the map first
			_pending.erase(peer)
			peer.peer_disconnect()
	_count_time()
	if opts.host_pid > 0 and OS.get_name() == "Linux" and not DirAccess.dir_exists_absolute("/proc/%d" % opts.host_pid):
		say("The game that started this server is gone.")
		_host_left()
		return
	if opts.quit_with_host and _host_gone_at > 0 and now - _host_gone_at > 1500:
		say("The host left.")
		_host_left()
		return
	elif opts.quit_with_host and not _host_seen and now - _ready_at > 40000:
		say("The host never connected, closing.")
		stop()
		return
	if tick % 180 == 0:
		_choose_heirs()
		_baton_for_all = true
	_baton_due = true


## Adds a second for everybody who takes part. That is more than being connected: they are in the match,
## did something on the controls lately, and there's somebody to play against. Being dead for a while
## or sitting behind a window with a rifle is taking part too.
func _count_time() -> void:
	if phase != Protocol.Phase.PLAYING or gathering_until > 0 or waiting_for_baton or _moved_at > 0:
		return
	var there := [false, false]
	for p: Player in players.values():
		there[p.team] = there[p.team] or (p.deployed and p.decoy_of == 0)
	for p: Player in players.values():
		if p.deployed and there[1 - p.team] and (p.is_bot or tick - p.awake_at < Catalog.ASLEEP * GameConst.TICK_RATE):
			p.played += 1


func _poll() -> void:
	_poll_host(_host)
	for i in range(_side.size() - 1, -1, -1):
		if i < _side.size():
			_poll_host(_side[i].host)
	if _lan != null:
		while _lan.get_available_packet_count() > 0:
			var q := _lan.get_packet().get_string_from_ascii()
			if q.left(7) == "CSHOOT?" and _lan.get_packet_ip() != "":
				_lan.set_dest_address(_lan.get_packet_ip(), _lan.get_packet_port())
				_lan.put_packet(("CSHOOT!\n%s\n%d\n%d\n%d\n%d\n%d\n%d\n%s\n%d\n%d\n%s" % [opts.server_name, opts.port, human_count(), GameConst.NET_VERSION, MapList.check(),
					int(opts.open_to_all), seats(), game_id, int(code != "" and q.substr(7) == code), gen, opts.map_path]).to_utf8_buffer())


func _poll_host(from: ENetConnection) -> void:
	while _host != null: # a message may close the whole match
		var event := from.service(0)
		var type: int = event[0]
		if type == ENetConnection.EVENT_NONE or type == ENetConnection.EVENT_ERROR:
			break
		var peer: ENetPacketPeer = event[1]
		match type:
			ENetConnection.EVENT_CONNECT:
				_pending[peer] = Time.get_ticks_msec()
				_tell_place(peer)
				_stop_knocking(peer.get_remote_address())
				# ENet normally throws away packets when ping gets jumpy. On a long-distance
				# connection that makes things worse, so turn it off.
				peer.throttle_configure(5000, 32, 0)
				_set_patience(peer, true)
			ENetConnection.EVENT_DISCONNECT:
				_pending.erase(peer)
				if _loading.has(peer): # nobody has to wait for them anymore
					for s in _seats:
						s.away = s.away or s.id == _loading[peer]
					_loading.erase(peer)
				if _by_peer.has(peer):
					var p: Player = _by_peer[peer]
					var silent := Time.get_ticks_msec() - p.last_input_at > 4000
					_remove_player(p)
					if silent and not p.is_host and listing != null and _guests().is_empty():
						# Nobody left who isn't on this PC: maybe it was our internet that broke.
						# Then the others have gone on without us.
						listing.tell_others(900)
			ENetConnection.EVENT_RECEIVE:
				var data := peer.get_packet()
				if data.size() > 0 and data.size() < 4000:
					_on_message(peer, data)


## How long a PC may be silent. A slow one can stand still for a long time while it loads the map and
## draws everything for the first time. Don't throw anyone out for that.
func _set_patience(peer: ENetPacketPeer, starting: bool) -> void:
	var here := peer.get_remote_address() == "127.0.0.1"
	if starting: # on this PC no longer than _open_port() keeps trying
		peer.set_timeout(32, 35000, 35000 if here else 45000)
	elif here:
		peer.set_timeout(32, 20000, 20000)
	else:
		peer.set_timeout(32, 15000, 30000)


func _on_message(peer: ENetPacketPeer, data: PackedByteArray) -> void:
	var b := Wire.reader(data)
	var type := b.get_u8()
	if not _by_peer.has(peer):
		match type:
			Protocol.C.HELLO:
				if waiting_for_baton:
					_early.append([peer, data])
				else:
					_on_hello(peer, b)
			Protocol.C.GUESTS:
				if _is_from_host(b):
					_on_guests(b)
			Protocol.C.BATON:
				if waiting_for_baton and _is_from_host(b):
					_take_baton(Baton.from_bytes(b.get_data(b.get_available_bytes())[1]))
		return
	var p: Player = _by_peer[peer]
	match type:
		Protocol.C.INPUT:
			_on_input(p, b)
		Protocol.C.DEPLOY:
			var i := b.get_u8()
			if i < defs.size():
				_deploy(p, i, b.get_u8())
		Protocol.C.CHOOSE_TEAM:
			var t := b.get_u8()
			if t < 2 and t != p.team:
				if p.alive:
					_kill(p, null, Protocol.Kill.SWITCHED, Vector3.ZERO)
				p.team = t
				p.home = 0
				if p.deployed:
					p.respawn_tick = tick + 60
				_roster_dirty = true
				_balance_bots()
		Protocol.C.LOOK:
			p.look = b.get_u8() % GameConst.LOOKS
			p.number = clean_number(b.get_u8())
			p.sights = Sights.read(b)
			p.worn = Cosmetics.read(b)
			p.gear = Gear.read(b)
			_roster_dirty = true
		Protocol.C.CHOOSING:
			p.choosing = b.get_u8() != 0
		Protocol.C.RESPAWN:
			if p.alive:
				_kill(p, null, Protocol.Kill.SWITCHED, Vector3.ZERO)
				p.respawn_tick = tick + 60
		Protocol.C.LET_IN:
			if p.is_host:
				let_in(Wire.get_text(b), 120)
		Protocol.C.CHAT:
			_on_chat(p, b.get_u8() == 1, Wire.get_text(b))
		Protocol.C.VOICE:
			_on_voice(p, data)
		Protocol.C.VOICES:
			p.hears_voices = b.get_u8() == 1
		Protocol.C.RESTART:
			if p.is_host:
				_new_match()
		Protocol.C.CLOSE_SERVER:
			if p.is_host:
				say("The host leaves.")
				_remove_player(p)
				_host_left()
		Protocol.C.CARD:
			_on_card(p, b)
		Protocol.C.LINKS:
			_on_links(p, b)
		Protocol.C.VOTE:
			_on_vote(p, b.get_u8())
		Protocol.C.MARK:
			_on_mark(p, Wire.get_place(b))
		Protocol.C.MOVE_READY:
			_movers_ready[p.id] = b.get_u8()


## "Look there": for everybody in the same squad, and for whoever did it. Nobody else hears of it.
func _on_mark(p: Player, at: Vector3) -> void:
	if not p.alive or tick - p.mark_at < GameConst.TICK_RATE / 3:
		return
	p.mark_at = tick
	var b := Wire.message(Protocol.S.MARK)
	b.put_u8(p.id)
	Wire.put_place(b, at)
	for o: Player in players.values():
		if o.peer != null and (o == p or (p.squad != 0 and o.squad == p.squad and o.team == p.team)):
			_send(o, GameConst.CH_CONTROL, b)


## Passes on what somebody wrote. A few messages in a row are fine, a flood isn't.
func _on_chat(p: Player, team_only: bool, text: String) -> void:
	text = Wire.clean_text(text, Protocol.CHAT_LENGTH)
	var now := Time.get_ticks_msec()
	p.chat_room = minf(p.chat_room + (now - p.chat_at) / 1500.0, 5.0)
	p.chat_at = now
	if text == "" or p.chat_room < 1.0:
		return
	p.chat_room -= 1.0
	var b := Wire.message(Protocol.S.CHAT)
	b.put_u8(p.id)
	b.put_u8(1 if team_only else 0)
	Wire.put_text(b, text)
	for o: Player in players.values():
		if not o.is_bot and (not team_only or o.team == p.team):
			_send(o, GameConst.CH_CONTROL, b)


## Passes a piece of somebody's voice on to everybody close enough to hear it.
func _on_voice(p: Player, data: PackedByteArray) -> void:
	var now := Time.get_ticks_msec()
	p.voice_room = minf(p.voice_room + (now - p.voice_at) * 0.001 * VoiceCode.PER_SECOND * 1.15, 12.0)
	p.voice_at = now
	if data.size() != 3 + VoiceCode.BYTES or p.voice_room < 1.0 or not p.deployed:
		return
	p.voice_room -= 1.0
	var out := PackedByteArray([Protocol.S.VOICE, p.id])
	out.append_array(data.slice(1))
	for o: Player in players.values():
		if o != p and o.hears_voices and o.deployed and o.peer != null and o.peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
			var far := o.state.pos.distance_to(p.state.pos)
			if o.state.car_on: # they listen from their car
				far = minf(far, o.state.car_pos.distance_to(p.state.pos))
			if far < GameConst.VOICE_REACH and _has_ear_for(o, p, far, now):
				o.peer.send(GameConst.CH_VOICE, out, 0)


## With half the match talking at the same time, everybody only hears the closest ones. That keeps
## it understandable, and it keeps the host's internet free for the match.
func _has_ear_for(o: Player, p: Player, far: float, now: int) -> bool:
	var cm := roundi(far * 100.0)
	o.voices_near[p.id] = Vector2i(cm, now)
	var closer := 0
	for id: int in o.voices_near.keys():
		if now - o.voices_near[id].y > 400:
			o.voices_near.erase(id)
		elif o.voices_near[id].x < cm:
			closer += 1
	return closer < GameConst.MOST_VOICES


## They have to know which map to load before they can join.
func _tell_place(peer: ENetPacketPeer) -> void:
	var b := Wire.message(Protocol.S.PLACE)
	Wire.put_text(b, opts.map_path)
	peer.send(GameConst.CH_CONTROL, b.data_array, ENetPacketPeer.FLAG_RELIABLE)


func _reject(peer: ENetPacketPeer, why: String) -> void:
	var b := Wire.message(Protocol.S.REJECT)
	Wire.put_text(b, why)
	peer.send(GameConst.CH_CONTROL, b.data_array, ENetPacketPeer.FLAG_RELIABLE)
	peer.peer_disconnect_later()
	_pending.erase(peer)


func _on_hello(peer: ENetPacketPeer, b: StreamPeerBuffer) -> void:
	var version := b.get_u16()
	var map_print := b.get_u32()
	var player_name := Wire.clean_name(Wire.get_text(b))
	var token := Wire.get_text(b)
	var wanted_class := b.get_u8()
	var look := b.get_u8()
	var number := b.get_u8()
	var sights := Sights.read(b)
	var worn := Cosmetics.read(b)
	var gear := Gear.read(b)
	var stat_code := PlayerCode.clean(Wire.get_text(b))
	var proof := Baton.proof_of(Wire.get_text(b).left(64))
	var squad := b.get_u32() if b.get_available_bytes() >= 5 else 0
	var party := clampi(b.get_u8(), 1, GameConst.SQUAD_SIZE) if squad != 0 else 1
	if version != GameConst.NET_VERSION:
		_reject(peer, "Your version and the host's are different. Restart the game on both PCs to update. A beta and the normal version can't play together.")
		return
	if map_print != _map_print and map_print in _old_prints:
		_tell_place(peer) # they said hello right before we changed the map
		return
	if map_print != _map_print:
		_reject(peer, "Your map and the host's are different. Restart the game on both PCs to update.")
		return
	if handing_over or _moved_at > 0:
		_reject(peer, Protocol.MOVING)
		return
	var seat := _find_seat(proof, stat_code, peer.get_remote_address())
	if human_count() + (missing() if seat == null else 0) + held_seats(squad) >= seats():
		_reject(peer, "The game is full.")
		return
	_pending.erase(peer)
	_loading.erase(peer)
	var p := Player.new()
	p.id = seat.id if seat != null and not players.has(seat.id) else _take_id()
	p.name = _unique_name(player_name if seat == null else seat.name)
	p.peer = peer
	p.last_input_at = Time.get_ticks_msec() + 4000 # they have to load the map first
	p.proof = proof
	p.is_host = opts.host_token != "" and token == opts.host_token
	if p.is_host:
		_host_seen = true
		_host_gone_at = 0
	p.class_index = gear.class_or_first(wanted_class if wanted_class < defs.size() else 0)
	p.next_class = p.class_index
	p.look = look % GameConst.LOOKS
	p.number = clean_number(number)
	p.sights = sights
	p.worn = worn
	p.gear = gear
	p.stat_code = stat_code if stat_code != "" else PlayerCode.fresh()
	p.squad = squad
	p.team = _team_for(squad, party)
	_wait_anew(p)
	if seat != null:
		_sit_down(p, seat)
	players[p.id] = p
	_by_peer[peer] = p
	_send_welcome(p)
	_roster_dirty = true
	_cards_due = true
	_baton_due = true
	_baton_for_all = true
	say("%s %s from %s." % [p.name, "joined" if seat == null else "is back", peer.get_remote_address()])


## Everybody has a number on the shirt.
func clean_number(n: int) -> int:
	return n if n >= 0 and n < 100 else _free_number()


## One that nobody else has right now.
func _free_number() -> int:
	var n := 0
	for i in 20:
		n = _rng.randi_range(1, 99)
		if not players.values().any(func(p: Player) -> bool: return p.number == n):
			break
	return n


func _take_id() -> int:
	while true:
		var id := _next_id
		_next_id = _next_id % 250 + 1
		if not players.has(id) and not _seats.any(func(s: Baton.Seat) -> bool: return s.id == id):
			return id
	return 0


func _unique_name(wanted: String) -> String:
	var taken: Array[String] = []
	for p: Player in players.values():
		taken.append(p.name)
	if wanted not in taken:
		return wanted
	for i in range(2, 100):
		var n := "%s (%d)" % [wanted.left(14), i]
		if n not in taken:
			return n
	return wanted


## Friends always play together. Whoever comes in first keeps places free for the others for a while.
func _team_for(squad: int, party: int) -> int:
	if squad == 0:
		return _smaller_team(0)
	var now := Time.get_ticks_msec()
	var people := _people_on_teams(squad)
	var ours := _team_of_squad(squad)
	if ours < 0 and party > 1:
		ours = _smaller_team(squad)
		if opts.team_size - people[ours] < party and people[1 - ours] < people[ours]:
			ours = 1 - ours
		_held[squad] = {"team": ours, "seats": party - 1, "until": now + 90000}
	elif _held.has(squad):
		_held[squad].seats -= 1
		if _held[squad].seats <= 0:
			_held.erase(squad)
	return ours if ours >= 0 and people[ours] < opts.team_size else _smaller_team(squad)


## Where the first of them is, or -1.
func _team_of_squad(squad: int) -> int:
	for p: Player in players.values():
		if not p.is_bot and p.squad == squad:
			return p.team
	return int(_held[squad].team) if _held.has(squad) and _held[squad].until > Time.get_ticks_msec() else -1


## Places that are kept free for friends of somebody here, except for this squad.
func held_seats(squad := 0) -> int:
	var n := 0
	for other: int in _held.keys():
		if _held[other].until < Time.get_ticks_msec():
			_held.erase(other)
		elif other != squad:
			n += int(_held[other].seats)
	return n


func _people_on_teams(squad: int) -> Array[int]:
	var count: Array[int] = [0, 0]
	for p: Player in players.values():
		if not p.is_bot:
			count[p.team] += 1
	for s in _seats:
		if not s.away:
			count[s.team] += 1
	held_seats()
	for other: int in _held:
		if other != squad:
			count[_held[other].team] += int(_held[other].seats)
	return count


func _smaller_team(squad: int) -> int:
	var count := _people_on_teams(squad)
	if count[0] == count[1]:
		return GameConst.TEAM_RED if scores[0] <= scores[1] else GameConst.TEAM_BLUE
	return GameConst.TEAM_RED if count[0] < count[1] else GameConst.TEAM_BLUE


func _remove_player(p: Player) -> void:
	if p.alive:
		p.alive = false
	_end_decoys_of(p)
	players.erase(p.id)
	if p.peer != null:
		_by_peer.erase(p.peer)
	_roster_dirty = true
	if not p.is_bot:
		say("%s left." % p.name)
		votes.erase(p.id)
		_ballot_dirty = not ballot.is_empty()
		heirs.forget(p.id)
		_cards_due = true
		if not waiting_for_baton and _moved_at == 0:
			_keep_seat(p)
		if p.is_host:
			_host_gone_at = Time.get_ticks_msec()
		_balance_bots()


# --- Bots ------------------------------------------------------------------------

const BOT_NAMES: Array[String] = ["Waffles", "Moose", "Static", "Biscuit", "Comet", "Pickle", "Duke", "Ziggy", "Tater", "Rocket",
	"Banjo", "Cricket", "Domino", "Gizmo", "Hank", "Jitter", "Kazoo", "Lefty", "Mango", "Nacho", "Otis", "Pogo", "Radar", "Scooter",
	"Turbo", "Whiskers", "Yeti", "Bagel", "Cobra", "Doc", "Noodle", "Rusty", "Pretzel", "Bandit", "Sprocket", "Marbles", "Ranger",
	"Tugboat", "Wombat", "Zippy"]


func _balance_bots() -> void:
	if waiting_for_baton or gathering_until > 0:
		return # wait until everybody is here
	for team in 2:
		var humans := 0
		var bots: Array[Player] = []
		for p: Player in players.values():
			if p.team == team and p.decoy_of == 0:
				if p.is_bot:
					bots.append(p)
				elif p.deployed:
					humans += 1
		var want := maxi(0, mini(opts.bot_fill, opts.team_size) - humans) if opts.bots else 0
		while bots.size() > want:
			_remove_player(bots.pop_back())
		while bots.size() < want:
			var names := BOT_NAMES.duplicate()
			for o: Player in players.values():
				names.erase(o.name.trim_suffix(" [bot]"))
			var p := _add_bot(_take_id(), team, _least_used_class(team))
			p.look = _rng.randi() % GameConst.LOOKS
			p.number = _free_number()
			p.name = (names[_rng.randi() % names.size()] if not names.is_empty() else "Bot %d" % p.id) + " [bot]"
			p.respawn_tick = tick + _rng.randi_range(10, 60)
			bots.append(p)


func _add_bot(id: int, team: int, class_index: int) -> Player:
	var p := Player.new()
	p.id = id
	p.is_bot = true
	p.deployed = true
	p.team = team
	p.class_index = class_index
	p.next_class = class_index
	p.gear = _bot_gear(class_index)
	_wait_anew(p)
	p.brain = BotBrain.new(self, p, opts.bot_skill)
	players[id] = p
	_roster_dirty = true
	return p


func _least_used_class(team: int) -> int:
	var used: Array[int] = []
	used.resize(defs.size())
	for p: Player in players.values():
		if p.team == team and p.decoy_of == 0:
			used[p.next_class] += 1
	var best := 0
	for i in used.size():
		if used[i] < used[best]:
			best = i
	return best


## Bots try out all the guns too. Most of them like the usual second weapon and grenade best.
func _bot_gear(class_index: int) -> Gear:
	var g := Gear.new()
	var dice := _rng.randf()
	var second := 0 if dice < 0.6 else (1 if dice < 0.8 else 2)
	if defs[class_index].secondaries.size() > 3 and dice >= 0.9:
		second = 3
	dice = _rng.randf()
	var nade := 0 if dice < 0.40 else (4 if dice < 0.55 else (3 if dice < 0.72 else (2 if dice < 0.86 else 1)))
	g.put(class_index, _rng.randi() % maxi(1, defs[class_index].primaries.size()), second, nade, _rng.randi() % maxi(1, defs[class_index].melees.size()))
	return g


## Something different for a bot to play next, without ending up with a team of snipers.
func pick_bot_class(p: Player) -> int:
	var i := _rng.randi() % defs.size()
	var same := 0
	for o: Player in players.values():
		if o != p and o.team == p.team and o.decoy_of == 0 and o.next_class == i:
			same += 1
	var most := 2 if defs[i].primary.scope else 3
	return i if same < most else _least_used_class(p.team)


## A bot that got itself hopelessly stuck starts over from its house.
func restart_bot(p: Player) -> void:
	say("%s was stuck at %s and started over." % [p.name, p.state.pos.snapped(Vector3.ONE * 0.1)])
	if p.decoy_of != 0:
		_end_decoy(p, null)
	else:
		_kill(p, null, Protocol.Kill.SWITCHED, Vector3.ZERO)
		p.respawn_tick = tick + 30


# --- Input and simulation ----------------------------------------------------------


func _on_input(p: Player, b: StreamPeerBuffer) -> void:
	if b.get_available_bytes() < 7:
		return
	var newest := b.get_u32()
	var echo := b.get_u16()
	var count := b.get_u8()
	if b.get_available_bytes() < count * PlayerCmd.BYTES:
		return
	if newest > p.last_seq + 100000 and p.last_seq > 0:
		return
	if p.heard < STARTED:
		p.heard += 1
		if p.heard == STARTED:
			_set_patience(p.peer, false)
	p.echo_ms = echo
	p.echo_at = Time.get_ticks_msec()
	p.last_input_at = p.echo_at
	# Oldest first. Skip the ones we already have.
	for i in count:
		var seq := newest - (count - 1 - i)
		var known := seq <= p.last_seq or (not p.cmds.is_empty() and seq <= p.cmds[-1].seq)
		if known:
			b.seek(b.get_position() + PlayerCmd.BYTES)
			continue
		var c := PlayerCmd.new()
		c.read(b)
		c.seq = seq
		p.cmds.append(c)
	if p.cmds.size() > 45:
		# Way behind (a long freeze). Jump ahead instead of replaying seconds of input.
		p.cmds = p.cmds.slice(p.cmds.size() - 6)


func _run_player(p: Player) -> void:
	if p.is_bot:
		var c := p.brain.think()
		c.seq = p.last_seq + 1
		_execute(p, c, tick)
		return
	# A small budget stops modified games from moving faster by sending extra input.
	p.tokens = minf(p.tokens + 1.02, 20.0)
	if p.cmds.is_empty():
		p.starving += 1
		return
	p.starving = 0
	var runs := 1
	# If inputs keep piling up, run an extra one now and then to get back in step.
	p.queue_low = mini(p.queue_low, p.cmds.size() - 1)
	p.queue_window += 1
	if p.queue_window >= 45:
		if p.queue_low >= 1:
			runs = 2
		p.queue_low = 99
		p.queue_window = 0
	if p.cmds.size() > 12:
		runs = 3
	while runs > 0 and not p.cmds.is_empty() and p.tokens >= 1.0:
		p.tokens -= 1.0
		runs -= 1
		var c: PlayerCmd = p.cmds.pop_front()
		_execute(p, c, clampf(c.view_tick(), tick - GameConst.MAX_REWIND_TICKS, tick))


func _execute(p: Player, c: PlayerCmd, view: float) -> void:
	p.last_seq = c.seq
	if not p.is_bot:
		var touch := c.buttons ^ (c.yaw_q << 16) ^ ((c.pitch_q & 0xFFFF) << 32) ^ ((c.move_x & 255) << 48) ^ ((c.move_y & 127) << 56)
		if touch != p._touch:
			p._touch = touch
			p.awake_at = tick
	if not p.alive:
		p.state.buttons = c.buttons
		return
	var d := def_of(p)
	Sim.step(p.state, c, d, world, tick, _ev)
	var s := p.state
	if not s.car_on and s.stow_t == 0:
		p.yaw_q = c.yaw_q
		p.pitch_q = c.pitch_q
	if s.pos.y < -15.0:
		_kill(p, null, Protocol.Kill.FALL, Vector3.ZERO)
		return
	var ev := _ev
	if ev.fired:
		p.protect_until = 0
		if tick % 4 == 0:
			_make_noise(p)
		match d.weapon(s.slot).kind:
			WeaponDef.Kind.SWING:
				_note_shot(p, c, 0.0)
			WeaponDef.Kind.LAUNCH:
				_note_shot(p, c, 0.0)
				var way := Ballistics.directions(c.yaw(), c.pitch(), Ballistics.shot_seed(p.id, c.seq), ev.spread, 1)[0]
				_throw(p, c, d.weapon(s.slot).shell, view, way)
			_:
				_fire_bullets(p, c, d, view, ev.spread)
	if ev.struck:
		_swing(p, c, d, view)
	if ev.thrown:
		p.protect_until = 0
		_throw(p, c, d.ability_throws if s.throws_special else d.grenade, view, c.aim_dir())
	if ev.mine_placed:
		p.protect_until = 0
		_place_mine(p, d.grenade, ev.mine_at)
	if ev.car_started:
		p.car_hp = 1.0
	if ev.car_boom:
		p.protect_until = 0
		_car_blast(p, d, view, c.seq)
	elif s.car_on and s.car_pos.y < -15.0:
		_end_car(p)
	elif ev.car_drowned:
		_blast_message(p, ev.car_at, 0.0, 0, Protocol.Bang.CAR_BROKE)
	if p.burn_until > tick and world.water_at(s.pos) - s.pos.y > GameConst.WET:
		p.burn_until = 0 # water helps
	if ev.charge_started:
		p.protect_until = 0
		p.slammed.clear()
	if s.charging or ev.charge_ended:
		_charge_hits(p, d, view, c)
	if ev.decoy:
		p.protect_until = 0
		_make_decoys(p, d)
	if ev.car_started or ev.charge_started or ev.decoy or ev.hellfire or (ev.throw_started and s.throws_special):
		var b := Wire.message(Protocol.S.SPECIAL)
		b.put_u8(p.id)
		b.put_u8(p.class_index)
		_broadcast(GameConst.CH_EVENTS, b)


var _rewound := Vector3.ZERO ## answers from rewind()
var _rewound_crouch := 0.0
var _rewound_car := Vector3.INF


## Where a player was at an earlier moment, exactly as other players' screens showed it.
## Returns false if they were dead or hadn't spawned yet.
func rewind(o: Player, view: float) -> bool:
	var step := GameConst.SNAPSHOT_EVERY
	var t0 := floori(view / step) * step
	var t1 := t0 + step
	var newest := tick - 1 # this tick isn't written down yet
	if t0 >= newest:
		_rewound = o.state.pos
		_rewound_crouch = GameConst.crouch_amount(o.state.crouch)
		_rewound_car = o.state.car_pos if o.state.car_on else Vector3.INF
		return o.alive
	if t0 <= tick - HISTORY + 2 or t0 < 1:
		return false
	var s0 := t0 % HISTORY
	if o.hist_spawn[s0] != o.spawn_count:
		return false
	if t1 > newest:
		t1 = newest
	var s1 := t1 % HISTORY
	_rewound = o.hist_pos[s0]
	_rewound_crouch = GameConst.crouch_amount(o.hist_crouch[s0])
	_rewound_car = o.hist_car[s0]
	if o.hist_spawn[s1] != o.spawn_count or t1 <= t0:
		return true
	var f := clampf((view - t0) / float(t1 - t0), 0.0, 1.0)
	_rewound = _rewound.lerp(o.hist_pos[s1], f)
	_rewound_crouch = lerpf(_rewound_crouch, GameConst.crouch_amount(o.hist_crouch[s1]), f)
	if _rewound_car != Vector3.INF and o.hist_car[s1] != Vector3.INF:
		_rewound_car = _rewound_car.lerp(o.hist_car[s1], f)
	return true


func _fire_bullets(p: Player, c: PlayerCmd, d: ClassDef, view: float, spread: float) -> void:
	var g := d.weapon(p.state.slot)
	var eye := p.state.eye()
	var dirs := Ballistics.directions(c.yaw(), c.pitch(), Ballistics.shot_seed(p.id, c.seq), spread, g.pellets, g.pattern)
	var aim := c.aim_dir()
	# Work out where everyone was on the shooter's screen, skipping people who are clearly
	# not in the line of fire.
	var targets: Array[Player] = []
	var places := PackedVector3Array()
	var downs := PackedFloat32Array()
	var cars: Array[Player] = []
	var car_places := PackedVector3Array()
	var cone := tan(deg_to_rad(spread + g.pattern)) * 1.1
	for o: Player in players.values():
		if o.team == p.team or not o.alive or not rewind(o, view):
			continue
		var gap := _rewound + Vector3(0.0, 0.9, 0.0) - eye
		var ahead := gap.dot(aim)
		if ahead > -1.5 and (gap - aim * ahead).length() < 1.6 + maxf(ahead, 0.0) * cone:
			targets.append(o)
			places.append(_rewound)
			downs.append(_rewound_crouch)
		if _rewound_car != Vector3.INF:
			cars.append(o)
			car_places.append(RcCar.middle(_rewound_car))
	var hurt: Dictionary[int, float] = {}
	var heads: Dictionary[int, float] = {} ## how much of that went to the head
	var spots: Dictionary[int, Vector3] = {}
	var car_hits: Dictionary[int, int] = {}
	var fire := Loadout.bullets_explode(p.state, d)
	var bang := Vector3.INF ## where a Hellfire bullet blows up
	var glass: Dictionary[int, int] = {} ## how many hit each window; doors count as negative numbers
	var glass_at: Dictionary[int, Vector3] = {}
	var wood: Dictionary[int, float] = {} ## damage to other things that break; doors count as negative numbers
	var metal: Dictionary[int, float] = {} ## and to the parked cars, the truck and the bus
	var tripped: Array[Mine] = []
	# Doors the shooter is walking through don't stop their own bullets.
	var solid := func(a: Vector3, b: Vector3) -> bool:
		if not world.ray(a, b, view):
			return false
		return world.ray_door == 0 or not _walks_through(p, world.get_door(world.ray_door)) or world.ray_past_doors(a, b)
	if Loadout.bullets_bend(p.state, d):
		# Only towards real people: decoys have no body heat.
		var sizes: Array[ClassDef] = []
		var warm := PackedVector3Array()
		var warm_downs := PackedFloat32Array()
		for i in targets.size():
			if targets[i].decoy_of == 0:
				sizes.append(def_of(targets[i]))
				warm.append(places[i])
				warm_downs.append(downs[i])
		var reach := eye.distance_to(world.ray_pos) if solid.call(eye, eye + dirs[0] * g.max_range) else g.max_range
		dirs[0] = Ballistics.bend(eye, dirs[0], reach, warm, sizes, warm_downs, d.homing_body, d.homing_head, solid)
	_note_shot(p, c, spread, dirs[0] if fire else Vector3.ZERO)
	var walks := func(o: SimWorld.Door) -> bool: return _walks_through(p, o)
	world.viewer = p.id
	for dir in dirs:
		Piercing.trace(world, eye, dir, g.max_range, 0.0 if fire else g.pierce, view, walks)
		var limit := minf(Piercing.reach, g.max_range)
		var pane := 0
		var prop := 0
		var door := 0
		var vehicle := -1
		if Piercing.stopped:
			vehicle = map.vehicle_at(world.ray_body, world.ray_part)
			pane = world.ray_pane
			prop = world.ray_prop
			door = world.ray_door
			if door != 0 and world.get_door(door).glass:
				pane = -door
				door = 0
		var best := limit
		var victim := -1
		var car := -1
		var head := false
		for i in targets.size():
			var t := Ballistics.ray_player(eye, dir, places[i], def_of(targets[i]), downs[i])
			if t < best:
				best = t
				victim = i
				head = Ballistics.hit_head
		for i in cars.size():
			var t := Ballistics.ray_sphere(eye, dir, car_places[i], CAR_HIT_RADIUS)
			if t < best:
				best = t
				victim = -1
				car = i
		for m in mines:
			if m.team != p.team and not m in tripped:
				var t := Ballistics.ray_sphere(eye, dir, Claymore.middle(m.at), Claymore.TOUCH)
				if t < best:
					best = t
					victim = -1
					car = -1
					pane = 0
					tripped.append(m)
		if victim >= 0:
			var o := targets[victim]
			var amount := g.damage * g.strength_at(best) * Piercing.strength(best) if not fire else d.ability_power * g.hellfire
			if head and g.headshot_multiplier > 1.0:
				amount *= g.headshot_multiplier if not fire else 50.0 # nobody survives that
				heads[o.id] = heads.get(o.id, 0.0) + amount
			hurt[o.id] = hurt.get(o.id, 0.0) + amount
			spots[o.id] = eye + dir * best
		elif car >= 0:
			car_hits[cars[car].id] = car_hits.get(cars[car].id, 0) + 1
		if fire and best < g.max_range:
			bang = eye + dir * maxf(best - 0.08, 0.0)
		for h in Piercing.holes:
			if h.at >= best:
				break
			if h.pane != 0 or (h.door != 0 and world.get_door(h.door).glass):
				var k := h.pane if h.pane != 0 else -h.door
				glass[k] = glass.get(k, 0) + 1
				glass_at[k] = h.pos
			else:
				var k := h.prop if h.prop != 0 else -h.door
				wood[k] = wood.get(k, 0.0) + g.damage * g.strength_at(h.at) * h.before * (world.get_prop(k).softness(eye, dir) if k > 0 else 1.0)
		if victim >= 0 or car >= 0:
			continue
		if vehicle >= 0 and best == limit:
			metal[vehicle] = metal.get(vehicle, 0.0) + g.damage * g.strength_at(best) * Piercing.strength(best)
		if pane != 0:
			glass[pane] = glass.get(pane, 0) + 1
			glass_at[pane] = eye + dir * best
		elif (prop != 0 or door != 0) and best == limit:
			var k := prop if prop != 0 else -door
			wood[k] = wood.get(k, 0.0) + g.damage * g.strength_at(best) * Piercing.strength(best) * (world.get_prop(k).softness(eye, dir) if k > 0 else 1.0)
	world.viewer = 0
	var cause := Protocol.Kill.PISTOL if p.state.slot == 1 else (Protocol.Kill.HELLFIRE if fire else Protocol.Kill.GUN)
	if fire:
		for id: int in hurt:
			if players[id].protect_until <= tick:
				players[id].state.vel += Ballistics.blast_push(eye, players[id].state.pos, 1.0, 6.0)
	for id: int in hurt:
		if players.has(id):
			_damage(players[id], roundi(hurt[id]), p, Protocol.Kill.HEADSHOT if Ballistics.is_headshot(heads.get(id, 0.0), hurt[id]) else cause, spots[id], c.seq, aim * 4.0)
	for id: int in car_hits:
		_hit_car(players.get(id), p, 1.0 / g.car_shots, c.seq) # one bullet or pellet is enough, except from a decoy
	for id: int in glass:
		_hit_glass(id, _share(g, glass[id], 0.25) / g.window_shots, glass_at[id], aim, p)
	for id: int in wood:
		if id > 0:
			wreck.bullet(id, wood[id], aim, p)
		else:
			_wear_door(world.get_door(-id), wood[id], Breakable.Cause.BULLET, p.state.pos)
	wreck.tell(p)
	for id: int in metal:
		car_fires.hurt(id, metal[id])
	for m in tripped:
		m.trips_at = tick
	if bang != Vector3.INF:
		_blast_message(p, bang, d.ability_range, c.seq, Protocol.Bang.HELLFIRE)
		_boom(p, bang, d.ability_range, d.ability_speed * g.hellfire, 8.0, view, c.seq, Protocol.Kill.HELLFIRE, hurt.keys())


func _hit_car(o: Player, by: Player, amount: float, seq: int) -> void:
	if o == null or not o.state.car_on:
		return
	o.car_hp -= amount
	var gone := o.car_hp < 0.001
	if by != null and not by.is_bot:
		_send_hit(by, 0, 0, Protocol.HIT_CAR | (Protocol.HIT_KILL if gone else 0), RcCar.middle(o.state.car_pos), seq)
	if gone:
		# Shooting it sets the bomb off, right where it is.
		RcCar.stop(o.state, def_of(o)) # first, or two cars would keep setting each other off
		_car_blast(o, def_of(o), tick, 0)


## The bat and everything else that swings hits everybody right in front, and everything made of glass.
func _swing(p: Player, c: PlayerCmd, d: ClassDef, view: float) -> void:
	var g := d.weapon(p.state.slot)
	var eye := p.state.eye()
	var aim := c.aim_dir()
	var look := Basis(Vector3.UP, c.yaw()) * Basis(Vector3.RIGHT, c.pitch())
	for o: Player in players.values():
		if o.team == p.team or not o.alive or not rewind(o, view):
			continue
		if _rewound.distance_to(p.state.pos) < g.max_range + 1.5:
			var feet := _rewound
			var down := _rewound_crouch
			var at := Vector3.INF
			var head := false
			for up: float in [0.0, -0.16, 0.13, -0.34]:
				for turn: float in [0.0, 0.07, -0.07, 0.2, -0.2, 0.35, -0.35, 0.5, -0.5]:
					if absf(turn) > g.swing_width:
						continue
					var way := look * (Basis(Vector3.UP, turn) * Vector3(0.0, sin(up), -cos(up)))
					var t := Ballistics.ray_player(eye, way, feet, def_of(o), down)
					if t < g.max_range and not world.ray(eye, eye + way * maxf(t - 0.02, 0.01), view):
						at = eye + way * t if at == Vector3.INF else at
						head = head or (Ballistics.hit_head and absf(turn) < 0.1 and absf(up) < 0.1)
			if at != Vector3.INF:
				_damage(o, roundi(g.damage * (g.headshot_multiplier if head else 1.0)), p, Protocol.Kill.HEADSHOT if head else Protocol.Kill.MELEE, at, c.seq, aim * (6.0 if g.damage >= 40.0 else 2.5))
		if o.alive and _rewound_car != Vector3.INF and eye.distance_to(_rewound_car) < g.max_range + 0.4 and (_rewound_car - eye).normalized().dot(aim) > 0.6:
			_hit_car(o, p, 1.0, c.seq)
	for m in mines:
		if m.team != p.team and eye.distance_to(Claymore.middle(m.at)) < g.max_range and (Claymore.middle(m.at) - eye).normalized().dot(aim) > 0.75:
			m.trips_at = tick
	var swung: Array[int] = []
	var dented := -1
	for turn: float in [0.0, 0.25, -0.25, 9.0]:
		if absf(turn) > g.swing_width and turn < 9.0:
			continue
		var way := look * (Basis(Vector3.UP, turn) * Vector3.FORWARD) if turn < 9.0 else (aim + Vector3(0.0, -0.7, 0.0)).normalized() # low things too
		if world.ray_through(eye, eye + way * g.max_range, view, [], true):
			var vehicle := map.vehicle_at(world.ray_body, world.ray_part)
			if vehicle >= 0 and dented < 0: # fists hardly leave a mark on metal
				dented = vehicle
				car_fires.hurt(vehicle, g.damage * (1.5 if g.damage >= 90.0 else (1.0 if g.damage >= 40.0 else 0.25)))
			var what := world.ray_prop if world.ray_prop != 0 else -world.ray_door
			if world.ray_prop != 0 and what not in swung:
				wreck.hit(world.get_prop(what), g.damage * g.against_things, Breakable.Cause.BAT, aim, p)
			elif world.ray_door != 0 and what not in swung:
				_wear_door(world.get_door(-what), g.damage * g.against_things, Breakable.Cause.BAT, p.state.pos)
			swung.append(what)
			if world.ray_pane != 0:
				_hit_glass(world.ray_pane, 1.0 / g.window_shots, world.ray_pos, aim, p)
			elif world.ray_door != 0 and world.get_door(world.ray_door).glass:
				_hit_glass(-world.ray_door, 1.0 / g.window_shots, world.ray_pos, aim, p)
	wreck.tell(p)


## Guns with pellets need a decent part of them on something for a full hit.
static func _share(g: WeaponDef, hits: int, enough: float) -> float:
	return clampf(hits / maxf(1.0, g.pellets * enough), 0.0, 1.0)


## Is this door open for them, because they're in it or about to be?
func _walks_through(p: Player, door: SimWorld.Door) -> bool:
	return door.keeps_out != p.team and SimWorld.at_door(door, p.state.pos, p.state.vel)


## For everybody else's screen. "straight" is where the bullet really went, for Hellfire, which
## bends some of them.
func _note_shot(p: Player, c: PlayerCmd, spread: float, straight := Vector3.ZERO) -> void:
	var yaw_q := c.yaw_q
	var pitch_q := c.pitch_q
	if straight != Vector3.ZERO:
		yaw_q = Wire.turn_q(atan2(-straight.x, -straight.z))
		pitch_q = clampi(roundi(asin(clampf(straight.y, -1.0, 1.0)) / (PI * 0.5) * 32767.0), -32767, 32767)
		spread = 0.0
	var b := StreamPeerBuffer.new()
	b.put_u8(p.id)
	b.put_u16(Gear.pack_def(p.class_index, def_of(p), p.state.slot))
	Wire.put_place(b, p.state.eye())
	b.put_u16(yaw_q)
	b.put_16(pitch_q)
	b.put_u32(Ballistics.shot_seed(p.id, c.seq))
	b.put_u8(clampi(roundi(spread * 10.0), 0, 255))
	_shots.append(b.data_array)
	_shot_owners.append(p.id)


func _shots_expire() -> void:
	# Never let one update grow past a safe packet size, with a crowd of decoys around either.
	var most := clampi((1200 - players.size() * 25) / 19, 8, 24)
	if _shots.size() > most:
		_shots = _shots.slice(_shots.size() - most)
		_shot_owners = _shot_owners.slice(_shot_owners.size() - most)


class Sound:
	var pos := Vector3.ZERO
	var team := 0
	var tick := -9999
var _noises: Array[Sound] = []
var _noise_at := 0


## Remembers where shots were fired, so bots can come and look.
func _make_noise(p: Player) -> void:
	if _noises.size() < 12:
		_noises.append(Sound.new())
	_noise_at = (_noise_at + 1) % _noises.size()
	var n := _noises[_noise_at]
	n.pos = p.state.pos
	n.team = p.team
	n.tick = tick


func nearest_noise(from: Vector3, team: int, reach: float) -> Vector3:
	var best := reach
	var spot := Vector3.INF
	for n in _noises:
		if n.team != team and tick - n.tick < 150:
			var dist := n.pos.distance_to(from)
			if dist < best:
				best = dist
				spot = n.pos
	return spot


## Roughly where the other team comes from.
func enemy_direction(team: int, from: Vector3) -> Vector3:
	var theirs := map.get_spawns(GameConst.other_team(team))
	if theirs.is_empty():
		return Vector3.FORWARD
	var to := theirs[0].origin - from
	to.y = 0.0
	return to.normalized()


func human_count() -> int:
	var n := 0
	for p: Player in players.values():
		if not p.is_bot:
			n += 1
	return n


## Only the people who are really there. If our internet was gone for a moment, all the others may
## be in another match by now, and we just haven't noticed yet.
func people_here() -> int:
	var now := Time.get_ticks_msec()
	var n := missing()
	for p: Player in players.values():
		if not p.is_bot and (p.is_host or now - p.last_input_at < 3000):
			n += 1
	return n


## How many people can play in this match.
func seats() -> int:
	return clampi(opts.team_size * 2, 2, GameConst.MAX_HUMANS)


## The numbers someone plays by, with the guns they have right now. Decoys use weaker ones.
func def_of(p: Player) -> ClassDef:
	if p.weak_def != null:
		return p.weak_def
	if p.kit == null:
		p.kit = p.gear.outfit(defs[p.class_index], p.class_index)
	return p.kit


# --- Cooldowns of the specials ---------------------------------------------------------


## A new match, or somebody new: everybody starts with the whole wait.
func _wait_anew(p: Player) -> void:
	p.ready_at.clear()
	for d in defs:
		p.ready_at.append(tick + d.first_wait_ticks())


## Writes down when the special of the class somebody plays is ready, before that life is over.
func _note_wait(p: Player, died: bool) -> void:
	var left := p.state.ability_cd
	p.ready_at[p.class_index] = tick + (GameConst.RESPAWN_TICKS + maxi(left - GameConst.DEATH_DISCOUNT, 0) if died else left)


## Every kill brings the special closer. A dead one, from a grenade that was still on its way, counts too.
func _hasten(p: Player) -> void:
	if p.alive:
		p.state.ability_cd = maxi(p.state.ability_cd - GameConst.KILL_HASTE, 0)
	elif p.class_index < p.ready_at.size():
		p.ready_at[p.class_index] = maxi(p.ready_at[p.class_index] - GameConst.KILL_HASTE, mini(p.ready_at[p.class_index], tick))


## Seconds until the special of the class somebody plays next is ready, for the next host.
func _wait_of(p: Player) -> int:
	if p.alive and p.next_class == p.class_index:
		return ceili(p.state.ability_cd / float(GameConst.TICK_RATE))
	return ceili(maxi(p.ready_at[p.next_class] - tick, 0) / float(GameConst.TICK_RATE))


# --- Jim's RC car --------------------------------------------------------------------


## The bomb goes off.
func _car_blast(p: Player, d: ClassDef, view: float, seq: int) -> void:
	var center := RcCar.middle(p.state.car_pos)
	var radius := d.ability_range
	_blast_message(p, center, radius, seq, Protocol.Bang.CAR)
	_boom(p, center, radius, d.ability_power, 9.0, view, seq, Protocol.Kill.CAR, [])


## Something blows up: breaks doors and windows, and hurts and throws everybody nearby except
## teammates. "spared" were hit directly and already had their share. "gentle" leaves doors whole.
## A claymore does half as much to those behind it: "facing" is where it looks.
func _boom(p: Player, center: Vector3, radius: float, power: float, push: float, view: float, seq: int, cause: Protocol.Kill, spared: Array, gentle := false, facing := Vector3.ZERO) -> void:
	for door in world.doors:
		var far := door.pos.distance_to(center)
		if door.broken or far >= radius or wreck.hides(center, door.to_local, door.width, door.height, 0.0):
			continue
		if not gentle and door.keeps_out != p.team and far < radius * 0.75:
			_smash_door(door, center)
		elif door.glass and not door.glass_gone:
			_break_door_glass(door, center, p)
	for pane in world.panes:
		if not pane.broken and pane.distance_to(center) < radius * 0.85 and not wreck.hides(center, pane.to_local, pane.width, pane.height, -pane.height * 0.5):
			_break_pane(pane, center, p)
	if not gentle:
		wreck.blast(center, radius, power, p)
		wreck.tell(p)
		car_fires.blast(center, radius, power)
	for m in mines:
		if m.team != p.team and m.trips_at == 0 and not gentle and m.at.origin.distance_to(center) < radius * 0.8 and not world.ray_fixed(center, Claymore.middle(m.at)):
			m.trips_at = tick + 3
	for o: Player in players.values():
		if not o.alive or (o.team == p.team and o != p) or o.id in spared:
			continue
		# Judge it by what the one who set it off saw.
		var feet := o.state.pos
		var down := GameConst.crouch_amount(o.state.crouch)
		if o != p and rewind(o, view):
			feet = _rewound
			down = _rewound_crouch
		var strength := Ballistics.blast_strength(center, feet, down, radius)
		if facing != Vector3.ZERO and (feet - center).dot(facing) < -0.3:
			strength *= 0.5
		if strength <= 0.0 or not Ballistics.blast_reaches(center, feet, world, view):
			continue
		var shove := Ballistics.blast_push(center, feet, strength, push)
		if o.protect_until <= tick:
			o.state.vel += shove
		_damage(o, roundi(power * strength * (0.5 if o == p else 1.0)), p, cause, feet + Vector3(0.0, 1.0, 0.0), seq, shove, true)
	_boom_cars(p, center, view, seq)


## A parked car, the truck or the bus blows up. That's nobody's doing: it hurts everybody alike and counts for nobody.
func vehicle_blows_up(center: Vector3, radius: float, power: float, push: float) -> void:
	var b := Wire.message(Protocol.S.BLAST)
	b.put_u8(0)
	b.put_u32(0)
	b.put_u8(Protocol.Bang.VEHICLE)
	b.put_u32(tick)
	Wire.put_vec3(b, center)
	b.put_float(radius)
	_broadcast(GameConst.CH_EVENTS, b)
	var from := center + Vector3.UP * 0.5
	for door in world.doors:
		var far := door.pos.distance_to(from)
		if door.broken or far >= radius or wreck.hides(from, door.to_local, door.width, door.height, 0.0):
			continue
		if far < radius * 0.6:
			_smash_door(door, from)
		elif door.glass and not door.glass_gone:
			_break_door_glass(door, from, null)
	for pane in world.panes:
		if not pane.broken and pane.distance_to(from) < radius * 0.9 and not wreck.hides(from, pane.to_local, pane.width, pane.height, -pane.height * 0.5):
			_break_pane(pane, from, null)
	wreck.blast(from, radius, power, null)
	wreck.tell(null)
	for m in mines:
		if m.trips_at == 0 and m.at.origin.distance_to(from) < radius * 0.8 and not world.ray_fixed(from, Claymore.middle(m.at)):
			m.trips_at = tick + 3
	for o: Player in players.values():
		if not o.alive:
			continue
		var strength := Ballistics.blast_strength(from, o.state.pos, GameConst.crouch_amount(o.state.crouch), radius)
		if strength <= 0.0 or not Ballistics.blast_reaches(from, o.state.pos, world, tick):
			continue
		var shove := Ballistics.blast_push(from, o.state.pos, strength, push)
		if o.protect_until <= tick:
			o.state.vel += shove
		_damage(o, roundi(power * strength), null, Protocol.Kill.VEHICLE, o.state.pos + Vector3(0.0, 1.0, 0.0), 0, shove, true)
	_boom_cars(null, from, tick, 0)
	for g in grenades:
		if g.resting and g.pos.distance_to(from) < radius * 0.5:
			g.resting = false


## Right against a burning car: "from" is where the heat comes from.
func scorch(o: Player, amount: int, from: Vector3) -> void:
	_damage(o, amount, null, Protocol.Kill.VEHICLE, o.state.pos + Vector3(0.0, 0.9, 0.0), 0, (o.state.pos - from) * Vector3(0.6, 0.0, 0.6), true)


## A car just became a low pile: what lay on top of it comes down.
func sink_onto_wreck(i: int) -> void:
	var xf := map.vehicles.place(i)
	var room := map.vehicles.room(i).grow(0.2)
	var down := func(at: Vector3) -> Vector3:
		var q := xf.affine_inverse() * at
		if not room.has_point(q) or q.y < 0.4:
			return at
		return world.ray_pos if world.ray_floor(at + Vector3(0.0, 0.1, 0.0), at - Vector3(0.0, 9.0, 0.0)) else at
	for drop in drops:
		drop.pos = down.call(drop.pos)
	for z in blazes:
		for k in z.spots.size():
			z.spots[k] = down.call(z.spots[k])
	for g in grenades:
		if g.resting and room.has_point(xf.affine_inverse() * g.pos):
			g.resting = false


## Every explosion also destroys enemy RC cars close to it, unless there is something solid in between.
## Without a "p" (a parked car blowing up) it destroys everybody's.
func _boom_cars(p: Player, center: Vector3, view: float, seq: int) -> void:
	var gone: Array[Player] = []
	for o: Player in players.values():
		if (p != null and o.team == p.team) or not o.state.car_on:
			continue
		var at := RcCar.middle(o.state.car_pos)
		if rewind(o, view) and _rewound_car != Vector3.INF:
			at = RcCar.middle(_rewound_car)
		if at.distance_to(center) < CAR_BLAST_RADIUS and (not world.ray_sight(center, at, view) or not world.ray_sight(center, at + Vector3(0.0, 0.25, 0.0), view)):
			gone.append(o)
	for o in gone: # each of them is a bomb too, so this can go on
		_hit_car(o, p, 9.0, seq)


# --- Everything that gets thrown -------------------------------------------------------


## Grenades, Carl's Molotov, and the rounds of his launcher. "way" is where it goes.
func _throw(p: Player, c: PlayerCmd, d: GrenadeDef, view: float, way: Vector3) -> void:
	var g := Grenade.throw(p.state, c, d, world, view, way)
	g.id = _next_grenade
	_next_grenade = _next_grenade % 60000 + 1
	g.owner = p.id
	g.team = p.team
	g.seq = c.seq
	g.late = clampf(tick - view, 0.0, GameConst.MAX_REWIND_TICKS)
	g.thrown_at = tick - 1 # it takes its first step later this tick
	grenades.append(g)
	var b := Wire.message(Protocol.S.GRENADE)
	b.put_u16(g.id)
	b.put_u8(g.owner)
	b.put_u8(g.kind)
	b.put_u32(g.seq)
	b.put_u32(g.thrown_at)
	b.put_u16(g.fuse)
	Wire.put_vec3(b, g.pos)
	Wire.put_vec3(b, g.vel)
	_broadcast(GameConst.CH_EVENTS, b)


## They fly, bounce, break the windows in their way, and go off when their time is up.
func _update_grenades() -> void:
	for i in range(grenades.size() - 1, -1, -1):
		var g := grenades[i]
		g.step(world, tick)
		var p: Player = players.get(g.owner)
		if g.bursts and p != null:
			_find_touch(g, p)
		if g.pos != g.before:
			var pane := world.pane_between(g.before, g.pos)
			if pane != 0:
				_break_pane(world.get_pane(pane), g.before, p)
			var door := world.glass_door_between(g.before, g.pos, tick)
			if door != 0:
				_break_door_glass(world.get_door(door), g.before, p)
		if not g.is_over():
			continue
		grenades.remove_at(i)
		# Whoever threw it may have left, or changed sides. Then it's a dud.
		if p == null or p.team != g.team or phase != Protocol.Phase.PLAYING:
			continue
		_go_off(g, p)


## Things that go off when they touch something do that on people too. Like for bullets, it counts
## where the one who shot it saw them.
func _find_touch(g: Grenade, p: Player) -> void:
	var way := g.pos - g.before
	var length := way.length()
	if length < 0.001:
		return
	way /= length
	var first := length + 0.05
	for o: Player in players.values():
		if o.team == g.team or not o.alive or not rewind(o, tick - g.late):
			continue
		var t := Ballistics.ray_player(g.before, way, _rewound, def_of(o), _rewound_crouch)
		if t < first:
			first = t
			g.touched = o.id
		if _rewound_car != Vector3.INF:
			t = Ballistics.ray_sphere(g.before, way, RcCar.middle(_rewound_car), CAR_HIT_RADIUS)
			if t < first:
				first = t
				g.touched = o.id
				_hit_car(o, p, 1.0, 0)
	if g.touched != 0:
		g.pos = g.before + way * maxf(first - 0.03, 0.0)
		g.wall = Vector3.UP
		g.burst = true
		g.age = g.fuse


func _go_off(g: Grenade, p: Player) -> void:
	var d := g.def
	match d.kind:
		GrenadeDef.Kind.SHELL:
			_blast_message(p, g.pos, d.radius, g.id, Protocol.Bang.SHELL)
			_boom(p, g.pos, d.radius, d.damage, d.push, tick - g.late, 0, Protocol.Kill.LAUNCHER, [])
		GrenadeDef.Kind.CONCUSSION:
			_blast_message(p, g.pos, d.radius, g.id, Protocol.Bang.CONCUSSION)
			for o: Player in players.values():
				if o.alive and (o.team != p.team or o == p) and o.protect_until <= tick and Ballistics.blast_distance(g.pos, o.state.pos, GameConst.crouch_amount(o.state.crouch)) < d.radius \
						and Ballistics.blast_reaches(g.pos, o.state.pos, world, tick):
					_daze(o, d.lasts_ticks())
			_boom(p, g.pos, d.radius, d.damage, d.push, tick, 0, Protocol.Kill.GRENADE, [], true)
		GrenadeDef.Kind.PING:
			_blast_message(p, g.pos, d.radius, g.id, Protocol.Bang.PING)
			for o: Player in players.values():
				# Height doesn't count. A ball would reach less far on the ground when it goes off on a roof.
				if o.alive and o.team != p.team and Vector2(o.state.pos.x - g.pos.x, o.state.pos.z - g.pos.z).length() < d.radius:
					o.marked_until = tick + d.lasts_ticks()
		GrenadeDef.Kind.MOLOTOV:
			_blast_message(p, g.pos, d.radius, g.id, Protocol.Bang.BOTTLE)
			_start_blaze(p, g.pos, d)
		_:
			_blast_message(p, g.pos, d.radius, g.id, Protocol.Bang.GRENADE)
			# One that goes off on somebody counts where its thrower saw them, like a round.
			_boom(p, g.pos, d.radius, d.damage, d.push, tick - g.late if d.kind == GrenadeDef.Kind.IMPACT else float(tick), 0, Protocol.Kill.GRENADE, [])


## Blurry eyes and ringing ears.
func _daze(o: Player, ticks: int) -> void:
	o.dazed_until = maxi(o.dazed_until, tick + ticks)
	o.dazed_for = ticks
	if not o.is_bot:
		var b := Wire.message(Protocol.S.DAZE)
		b.put_u16(ticks)
		_send(o, GameConst.CH_EVENTS, b)


# --- Claymores -------------------------------------------------------------------------

const MINE_WAKES := 30 ## ticks after putting it down until it looks out for anybody
const MINE_CLICKS := 12 ## ticks from the click to the bang


func _place_mine(p: Player, d: GrenadeDef, at: Transform3D) -> void:
	var m := Mine.new()
	m.id = _next_grenade
	_next_grenade = _next_grenade % 60000 + 1
	m.owner = p.id
	m.team = p.team
	m.at = at
	m.def = d
	m.since = tick
	mines.append(m)
	_broadcast(GameConst.CH_EVENTS, _mine_message(m))


func _mine_message(m: Mine) -> StreamPeerBuffer:
	var b := Wire.message(Protocol.S.MINE)
	b.put_u16(m.id)
	b.put_u8(m.owner)
	b.put_u8(m.team)
	b.put_u32(m.since)
	b.put_u16(m.def.fuse_ticks())
	Wire.put_vec3(b, m.at.origin)
	var q := m.at.basis.get_rotation_quaternion()
	for v: float in [q.x, q.y, q.z, q.w]:
		b.put_float(v)
	return b


func _update_mines() -> void:
	for i in range(mines.size() - 1, -1, -1):
		var m := mines[i]
		var p: Player = players.get(m.owner)
		if p == null or p.team != m.team or phase != Protocol.Phase.PLAYING:
			mines.remove_at(i)
			_tell_mine(m, false)
			continue
		if m.trips_at == 0 and tick >= m.since + MINE_WAKES and _sees_enemy(m):
			m.trips_at = tick + MINE_CLICKS
			_tell_mine(m, true)
		if (m.trips_at > 0 and tick >= m.trips_at) or tick >= m.since + m.def.fuse_ticks():
			mines.remove_at(i)
			var center := m.at * Claymore.EYE
			_blast_message(p, center, m.def.radius, m.id, Protocol.Bang.CLAYMORE)
			_boom(p, center, m.def.radius, m.def.damage, m.def.push, tick, 0, Protocol.Kill.CLAYMORE, [], false, -m.at.basis.z)


## It clicked, or it's gone without a bang.
func _tell_mine(m: Mine, clicked: bool) -> void:
	var b := Wire.message(Protocol.S.MINE_NEWS)
	b.put_u16(m.id)
	b.put_u8(1 if clicked else 0)
	_broadcast(GameConst.CH_EVENTS, b)


func _sees_enemy(m: Mine) -> bool:
	for o: Player in players.values():
		if o.team == m.team or not o.alive or tick < o.protect_until:
			continue
		if Claymore.sees(m.at, m.def.reach, o.state.pos, GameConst.crouch_amount(o.state.crouch)):
			var from := m.at * Claymore.EYE
			for h: float in [0.9, 0.3]:
				if not world.ray(from, o.state.pos + Vector3(0.0, h, 0.0), tick):
					return true
	return false


# --- Fire on the floor -----------------------------------------------------------------

const FLAME_GAP := 0.9 ## meters between two flames
const FLAME_REACH := 0.62 ## this close to one burns
const BURN_EVERY := 15 ## ticks


## It spreads over the floor from where the bottle broke, but not through walls or closed doors.
func _start_blaze(p: Player, from: Vector3, d: GrenadeDef) -> void:
	if not world.ray_floor(from + Vector3(0.0, 0.1, 0.0), from - Vector3(0.0, 7.0, 0.0)) or world.ray_pos.y < world.water_at(world.ray_pos):
		return
	var z := Blaze.new()
	z.id = _next_grenade
	_next_grenade = _next_grenade % 60000 + 1
	z.owner = p.id
	z.team = p.team
	z.def = d
	z.middle = world.ray_pos
	z.until = tick + d.lasts_ticks()
	z.spots = _spread_fire(z.middle, d.radius)
	blazes.append(z)
	_broadcast(GameConst.CH_EVENTS, _blaze_message(z))


func _spread_fire(middle: Vector3, radius: float) -> PackedVector3Array:
	var out := PackedVector3Array([middle])
	var cells: Array[Vector2i] = [Vector2i.ZERO]
	var seen := {Vector2i.ZERO: true}
	var i := 0
	while i < cells.size():
		var from := out[i] + Vector3(0.0, 0.35, 0.0)
		for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
			var cell := cells[i] + way
			if seen.has(cell):
				continue
			var flat := Vector3(cell.x + cell.y * 0.5, 0.0, cell.y * 0.866) * FLAME_GAP
			if flat.length() > radius - 0.15:
				seen[cell] = true
				continue
			var to := Vector3(middle.x + flat.x, from.y, middle.z + flat.z)
			if world.ray(from, to, tick) or not world.ray_floor(to, to - Vector3(0.0, 1.1, 0.0)):
				continue # maybe there's a way around from another side
			seen[cell] = true
			if world.ray_pos.y < world.water_at(world.ray_pos):
				continue
			cells.append(cell)
			out.append(world.ray_pos)
		i += 1
	return out


func _blaze_message(z: Blaze) -> StreamPeerBuffer:
	var b := Wire.message(Protocol.S.FIRE)
	b.put_u16(z.id)
	b.put_u8(z.owner)
	b.put_u8(z.team)
	b.put_u32(z.until - z.def.lasts_ticks())
	b.put_u32(z.until)
	Wire.put_vec3(b, z.middle)
	b.put_u8(mini(z.spots.size(), 255))
	for at in z.spots.slice(0, 255):
		var off := ((at - z.middle) * 20.0).round().clampf(-127.0, 127.0)
		b.put_8(int(off.x))
		b.put_8(int(off.y))
		b.put_8(int(off.z))
	return b


func in_blaze(z: Blaze, feet: Vector3) -> bool:
	if absf(feet.x - z.middle.x) > z.def.radius + 0.6 or absf(feet.z - z.middle.z) > z.def.radius + 0.6:
		return false
	for at in z.spots:
		var x := at.x - feet.x
		var h := at.z - feet.z
		if x * x + h * h < FLAME_REACH * FLAME_REACH and feet.y - at.y > -0.5 and feet.y - at.y < 0.9:
			return true
	return false


## Standing in it hurts a lot, and whoever gets out of it burns for a bit longer. It hurts whoever
## threw it too, but only half as much, and never their team.
func _update_blazes() -> void:
	if tick % BURN_EVERY != 0:
		return
	for i in range(blazes.size() - 1, -1, -1):
		var p: Player = players.get(blazes[i].owner)
		if tick >= blazes[i].until or p == null or p.team != blazes[i].team:
			blazes.remove_at(i)
	if phase != Protocol.Phase.PLAYING:
		return
	for z in blazes:
		wreck.burn(z, BURN_EVERY * GameConst.DT, players.get(z.owner))
		car_fires.burn(z, BURN_EVERY * GameConst.DT)
	wreck.tell(null)
	for o: Player in players.values():
		if not o.alive or tick < o.protect_until:
			continue
		var under: Blaze = null
		for z in blazes:
			if (o.team != z.team or o.id == z.owner) and in_blaze(z, o.state.pos):
				under = z
				break
		if under != null:
			o.burn_by = under.owner
			o.burns = under.def
			o.burn_until = tick + roundi(under.def.burn_time * GameConst.TICK_RATE)
			_burn(o, under.def.damage * BURN_EVERY * GameConst.DT)
		elif tick <= o.burn_until and (o.burn_until - tick) % (BURN_EVERY * 2) == 0:
			_burn(o, o.burns.burn_damage * BURN_EVERY * 2.0 * GameConst.DT)


func _burn(o: Player, amount: float) -> void:
	var by: Player = players.get(o.burn_by)
	if by == null or (by.team == o.team and by != o):
		o.burn_until = 0
		return
	_damage(o, roundi(amount * (0.5 if by == o else 1.0)), by, Protocol.Kill.FIRE, o.state.pos + Vector3(0.0, 0.9, 0.0), 0, Vector3.ZERO, true)


## The car is gone without a bang: shot to pieces, or its driver died.
func _end_car(p: Player) -> void:
	if not p.state.car_on:
		return
	_blast_message(p, RcCar.middle(p.state.car_pos), 0.0, 0, Protocol.Bang.CAR_BROKE)
	RcCar.stop(p.state, def_of(p))


## For everything that was thrown or put down, "seq" is its number.
func _blast_message(p: Player, center: Vector3, radius: float, seq: int, kind: Protocol.Bang) -> void:
	var b := Wire.message(Protocol.S.BLAST)
	b.put_u8(p.id)
	b.put_u32(seq)
	b.put_u8(kind)
	b.put_u32(tick)
	Wire.put_vec3(b, center)
	b.put_float(radius)
	_broadcast(GameConst.CH_EVENTS, b)


# --- Bob's charge --------------------------------------------------------------------


func _charge_hits(p: Player, d: ClassDef, view: float, c: PlayerCmd) -> void:
	var s := p.state
	var ahead := Movement.charge_ahead(s)
	for door in world.doors:
		if not door.broken and door.keeps_out != p.team:
			var q: Vector3 = door.to_local * (s.pos + ahead * 0.5)
			if absf(q.y) < 1.4 and absf(q.x) < door.width * 0.5 + 0.2 and absf(q.z) < 0.7:
				_smash_door(door, s.pos)
	for pane in world.panes:
		if not pane.broken and pane.touches(s.pos + ahead * 0.55, 0.5):
			_break_pane(pane, s.pos, p)
	wreck.charge(s, ahead, p)
	if _ev.charge_crashed:
		wreck.crash(s, ahead, d.ability_power, p)
		if car_fires.cars.size() > 0:
			for i in map.vehicles.count():
				if map.vehicles.distance(i, s.pos + ahead * 0.6 + Vector3.UP * 0.6) < 0.35:
					car_fires.hurt(i, CarFires.RAM)
					break
	wreck.tell(p)
	for o: Player in players.values():
		if o.team == p.team or not o.alive or o.id in p.slammed or not rewind(o, view):
			continue
		var gap := _rewound - s.pos
		if absf(gap.y) > 1.5:
			continue
		gap.y = 0.0
		var reach := d.body_radius + def_of(o).body_radius + 0.4
		if gap.length() > reach or (gap.length() > 0.3 and gap.normalized().dot(ahead) < -0.1):
			continue
		if world.ray_world(s.pos + Vector3(0.0, 1.0, 0.0), _rewound + Vector3(0.0, 1.0, 0.0)):
			continue
		p.slammed.append(o.id)
		# Forwards and a bit aside, off their feet for a moment.
		var side := gap - ahead * gap.dot(ahead)
		if side.length_squared() < 0.0025:
			side = Vector3(-ahead.z, 0.0, ahead.x) * (1.0 if (tick & 1) else -1.0)
		var push := (side.normalized() * 0.4 + ahead).normalized() * d.ability_range
		push.y = 3.6
		if o.protect_until <= tick:
			o.state.vel = push
			o.state.on_ground = false
		var spot := _rewound + Vector3(0.0, 1.1, 0.0)
		var b := Wire.message(Protocol.S.SLAM)
		b.put_u8(p.id)
		b.put_u8(o.id)
		Wire.put_vec3(b, spot)
		_broadcast(GameConst.CH_EVENTS, b)
		_damage(o, roundi(d.ability_power), p, Protocol.Kill.CHARGE, spot, c.seq, push)


# --- Tucker's decoy --------------------------------------------------------------------


## Sends out all copies at once, each running its own way. They stay until somebody shoots them
## or Tucker dies; new ones take the place of any that are still around.
func _make_decoys(p: Player, d: ClassDef) -> void:
	_end_decoys_of(p)
	var turn := _rng.randf_range(-0.3, 0.3)
	for i in d.ability_count:
		_make_decoy(p, d, p.yaw_q * TAU / 65536.0 + turn + TAU * i / d.ability_count)


func _make_decoy(p: Player, d: ClassDef, way: float) -> void:
	var q := Player.new()
	q.id = _take_id()
	q.name = p.name
	q.is_bot = true
	q.decoy_of = p.id
	q.team = p.team
	q.class_index = p.class_index
	q.next_class = p.class_index
	q.weak_def = d.duplicate() as ClassDef
	q.weak_def.health = roundi(d.ability_power)
	q.weak_def._carry(d.main_pick, d.second_pick, d.nade_pick, d.melee_pick)
	q.weak_def.primary = _weak_gun(d.primary, d.ability_speed)
	q.weak_def.secondary = _weak_gun(d.secondary, d.ability_speed)
	q.weak_def.melee = _weak_gun(d.melee, d.ability_speed)
	q.brain = BotBrain.new(self, q, 0)
	q.state.reset(p.state.pos, d, p.team)
	q.state.slides = false
	q.state.vel = p.state.vel
	q.state.on_ground = p.state.on_ground
	q.state.crouch = p.state.crouch
	q.state.ability_cd = 60000
	q.state.grenades = 0
	q.alive = true
	q.health = q.weak_def.health
	q.spawn_count = 1
	q.spawn_tick = tick
	q.yaw_q = p.yaw_q
	q.pitch_q = p.pitch_q
	q.brain.start_decoy(p.yaw_q * TAU / 65536.0, way)
	players[q.id] = q
	_broadcast(GameConst.CH_EVENTS, _decoy_message(q))


## A copy's gun: the same little bit of damage no matter how strong the real one is.
func _weak_gun(g: WeaponDef, damage: float) -> WeaponDef:
	var w := g.duplicate() as WeaponDef
	w.damage = damage / g.pellets
	w.headshot_multiplier = 1.0
	w.window_shots = 20
	w.car_shots = 12
	return w


func _decoy_message(q: Player) -> StreamPeerBuffer:
	var b := Wire.message(Protocol.S.DECOY)
	b.put_u8(q.id)
	b.put_u8(q.decoy_of)
	return b


func _end_decoy(q: Player, _by: Player) -> void:
	q.alive = false
	players.erase(q.id)
	var b := Wire.message(Protocol.S.DECOY_END)
	b.put_u8(q.id)
	Wire.put_vec3(b, q.state.pos)
	_broadcast(GameConst.CH_EVENTS, b)


func _end_decoys_of(p: Player) -> void:
	for o: Player in players.values():
		if o.decoy_of == p.id:
			_end_decoy(o, null)


func _update_decoys() -> void:
	for q: Player in players.values():
		if q.decoy_of != 0 and (phase != Protocol.Phase.PLAYING or not players.has(q.decoy_of) or players[q.decoy_of].team != q.team):
			_end_decoy(q, null)


# --- Doors ---------------------------------------------------------------------------


const DOOR_SQUARE := 4.5 ## meters; see _map_doors()

var _doors_by: Dictionary[Vector2i, Array] = {} ## for every square of the ground: the doors that somebody there could be about to open
var _ajar: Dictionary[int, SimWorld.Door] = {} ## the ones that are open or broken


## A big map has hundreds of doors, and nobody is close to most of them.
func _map_doors() -> void:
	for d in world.doors:
		var middle := Vector2i(floori(d.pos.x / DOOR_SQUARE), floori(d.pos.z / DOOR_SQUARE))
		for x in range(-1, 2):
			for z in range(-1, 2):
				var square := middle + Vector2i(x, z)
				if not _doors_by.has(square):
					_doors_by[square] = []
				_doors_by[square].append(d)


## Every door gets a look every other tick.
func _update_doors() -> void:
	var at: Dictionary[int, bool] = {}
	for p: Player in players.values():
		if p.alive:
			_push_doors(p, p.state.pos, p.state.vel, at)
			if p.state.car_on:
				_push_doors(p, p.state.car_pos, p.state.car_vel, at)
	for d: SimWorld.Door in _ajar.values():
		if (d.id + tick) & 1 == 0 and tick >= d.hold_until and not at.has(d.id):
			_set_door(d, Protocol.DoorState.CLOSED)


func _push_doors(p: Player, pos: Vector3, vel: Vector3, at: Dictionary[int, bool]) -> void:
	var near: Variant = _doors_by.get(Vector2i(floori(pos.x / DOOR_SQUARE), floori(pos.z / DOOR_SQUARE)))
	if near == null:
		return
	for d: SimWorld.Door in near:
		if (d.id + tick) & 1 or p.team == d.keeps_out or at.has(d.id) or not SimWorld.at_door(d, pos, vel):
			continue
		at[d.id] = true
		if d.broken:
			d.hold_until = maxi(d.hold_until, tick + 120)
			continue
		d.hold_until = tick + GameConst.DOOR_STAY_OPEN_TICKS
		if not d.open:
			d.side = 1.0 if (d.to_local * pos).z > 0.0 else -1.0
			_set_door(d, Protocol.DoorState.OPEN)


func _set_door(d: SimWorld.Door, state: Protocol.DoorState) -> void:
	if state == Protocol.DoorState.CLOSED:
		if not d.open and not d.broken:
			return
		if d.broken:
			world.set_door_glass(d, false) # it's a new door
		if d.broken:
			d.wear = 0.0
		d.open = false
		d.broken = false
		d.closed_at = tick + GameConst.DOOR_SWING_TICKS
	else:
		if not d.open and not d.broken:
			d.opened_at = tick
		d.open = state == Protocol.DoorState.OPEN
		d.broken = state == Protocol.DoorState.BROKEN
	if d.open or d.broken:
		_ajar[d.id] = d
	else:
		_ajar.erase(d.id)
	world.doors_changed()
	_broadcast(GameConst.CH_EVENTS, _door_message(d))


func _smash_door(d: SimWorld.Door, from: Vector3) -> void:
	d.side = 1.0 if (d.to_local * from).z > 0.0 else -1.0
	d.hold_until = tick + GameConst.DOOR_REPAIR_TICKS
	_set_door(d, Protocol.DoorState.BROKEN)


## The last host had this door in pieces, and it stays like that for a while.
func keep_smashed(d: SimWorld.Door, ticks: int) -> void:
	d.hold_until = tick + ticks
	_set_door(d, Protocol.DoorState.BROKEN)


## Bullets and bats wear down doors that aren't made of glass. The doors of the houses don't mind.
func _wear_door(d: SimWorld.Door, amount: float, cause: Breakable.Cause, from: Vector3) -> void:
	if d == null or d.broken or d.glass or d.keeps_out >= 0 or phase != Protocol.Phase.PLAYING:
		return
	var metal := d.style == MapDoor.Style.METAL
	d.wear += amount * Breakable.HARM[Breakable.Stuff.METAL if metal else Breakable.Stuff.WOOD][cause] / (Breakable.METAL_DOOR_HEALTH if metal else Breakable.DOOR_HEALTH)
	if d.wear >= 1.0:
		_smash_door(d, from)


## Whoever did it sees it at once; for everyone else it happens together with the shot.
func _break_door_glass(d: SimWorld.Door, from: Vector3, by: Player) -> void:
	world.set_door_glass(d, true)
	d.side = 1.0 if (d.to_local * from).z > 0.0 else -1.0
	for p: Player in players.values():
		if not p.is_bot:
			_send(p, GameConst.CH_EVENTS, _door_message(d, p == by))


func _door_message(d: SimWorld.Door, at_once := false) -> StreamPeerBuffer:
	var b := Wire.message(Protocol.S.DOOR)
	b.put_u16(d.id)
	b.put_u8((Protocol.DoorState.BROKEN if d.broken else (Protocol.DoorState.OPEN if d.open else Protocol.DoorState.CLOSED)) | (128 if d.side < 0.0 else 0) | (64 if d.glass_gone else 0) | (32 if at_once else 0))
	b.put_u32(tick)
	return b


# --- Windows -------------------------------------------------------------------------


## Shots on a window, or, with a negative number, on a glass door.
func _hit_glass(id: int, amount: float, spot: Vector3, dir: Vector3, by: Player) -> void:
	if id > 0:
		_hit_pane(world.get_pane(id), amount, spot, dir, by)
		return
	var door := world.get_door(-id)
	if door == null or door.glass_gone or door.broken:
		return
	door.glass_damage += amount
	if door.glass_damage > 0.995:
		_break_door_glass(door, spot - dir, by)


func _hit_pane(pane: SimWorld.Pane, amount: float, spot: Vector3, dir: Vector3, by: Player) -> void:
	if pane == null or pane.broken:
		return
	if pane.damage == 0.0:
		var q := pane.to_local * spot
		pane.spot = Vector2(q.x / (pane.width * 0.5), q.y / (pane.height * 0.5)).clampf(-1.0, 1.0)
	pane.damage += amount
	if pane.damage > 0.995:
		_break_pane(pane, spot - dir, by)
	else:
		_tell_pane(pane, 1.0, by)


## "from" is where the force came from, so the pieces fly the other way.
func _break_pane(pane: SimWorld.Pane, from: Vector3, by: Player) -> void:
	world.set_pane(pane, true)
	_tell_pane(pane, 1.0 if (pane.to_local * from).z > 0.0 else -1.0, by)


## The window of a camper that blew up.
func shatter(id: int, from: Vector3) -> void:
	var pane := world.get_pane(id)
	if pane != null and not pane.broken:
		_break_pane(pane, from, null)


## Whoever did it sees it at once; for everyone else it happens together with the shot.
func _tell_pane(pane: SimWorld.Pane, side: float, by: Player) -> void:
	for mine in 2:
		var b := Wire.message(Protocol.S.PANE)
		b.put_u32(tick)
		b.put_u8(1 if side < 0.0 else 0)
		b.put_u8(mine)
		_put_pane(b, pane)
		if mine == 1:
			if by != null and not by.is_bot:
				_send(by, GameConst.CH_EVENTS, b)
		else:
			for p: Player in players.values():
				if p != by and not p.is_bot:
					_send(p, GameConst.CH_EVENTS, b)


static func _put_pane(b: StreamPeerBuffer, pane: SimWorld.Pane) -> void:
	b.put_u16(pane.id)
	b.put_u8(255 if pane.broken else clampi(roundi(pane.damage * 254.0), 0, 254))
	b.put_8(roundi(pane.spot.x * 127.0))
	b.put_8(roundi(pane.spot.y * 127.0))


## Every window that isn't like new. An empty list means that all of them are.
func _panes_message() -> StreamPeerBuffer:
	var b := Wire.message(Protocol.S.PANES)
	var hurt := world.panes.filter(func(p: SimWorld.Pane) -> bool: return p.damage > 0.0)
	b.put_u16(hurt.size())
	for p: SimWorld.Pane in hurt:
		_put_pane(b, p)
	return b


# --- Health, deaths, spawning ----------------------------------------------------------


func _damage(o: Player, amount: int, by: Player, cause: Protocol.Kill, spot: Vector3, seq: int, push: Vector3, splash := false) -> void:
	if not o.alive or amount <= 0:
		return
	var flags := Protocol.HIT_SPLASH if splash else 0
	if cause == Protocol.Kill.FIRE:
		flags |= Protocol.HIT_FIRE
	if tick < o.protect_until and by != o:
		if by != null and not by.is_bot:
			_send_hit(by, o.id, 0, flags | Protocol.HIT_BLOCKED, spot, seq)
		return
	if phase != Protocol.Phase.PLAYING:
		return
	if o.state.charging and by != o:
		var armor := def_of(o).ability_armor
		if armor > 0.0:
			amount = maxi(1, roundi(amount * (1.0 - armor)))
			flags |= Protocol.HIT_ARMOR
	amount = mini(amount, o.health)
	o.health -= amount
	if by != null and by != o and o.decoy_of == 0:
		var owner: Player = by if by.decoy_of == 0 else players.get(by.decoy_of)
		if owner != null: # what a decoy does counts for whoever sent it out
			owner.damage += amount
		o.last_attacker = by.id if by.decoy_of == 0 else by.decoy_of
		o.last_attacker_tick = tick
		o.hurt_by[o.last_attacker] = tick
	var killed := o.health <= 0
	if by != null and by != o and not by.is_bot:
		if cause == Protocol.Kill.HEADSHOT:
			flags |= Protocol.HIT_HEAD
		if killed:
			flags |= Protocol.HIT_KILL
			if o.decoy_of != 0:
				flags |= Protocol.HIT_DECOY
		_send_hit(by, o.id, amount, flags, spot, seq)
	if o.decoy_of != 0:
		if killed:
			_end_decoy(o, by)
		return
	if not o.is_bot:
		var b := Wire.message(Protocol.S.HURT)
		b.put_u8(by.id if by != null else 0)
		b.put_u16(amount)
		b.put_u8(cause)
		var source := by.state.pos if by != null and cause != Protocol.Kill.FIRE else o.state.pos
		if cause == Protocol.Kill.VEHICLE: # it comes from the vehicle
			source = o.state.pos - Vector3(push.x, 0.0, push.z).normalized() * 3.0
		Wire.put_vec3(b, source)
		_send(o, GameConst.CH_EVENTS, b)
	elif by != null and by != o and cause != Protocol.Kill.FIRE and cause != Protocol.Kill.VEHICLE:
		o.brain.on_hurt(by)
	if killed:
		_kill(o, by, cause, push)


func _send_hit(by: Player, victim: int, amount: int, flags: int, spot: Vector3, seq: int) -> void:
	var b := Wire.message(Protocol.S.HIT)
	b.put_u8(victim)
	b.put_u16(amount)
	b.put_u8(flags)
	Wire.put_vec3(b, spot)
	b.put_u32(seq)
	_send(by, GameConst.CH_EVENTS, b)


func _kill(o: Player, by: Player, cause: Protocol.Kill, push: Vector3) -> void:
	if not o.alive:
		return
	_end_car(o)
	_note_wait(o, cause != Protocol.Kill.SWITCHED)
	o.alive = false
	o.health = 0
	o.burn_until = 0
	o.marked_until = 0
	o.dazed_until = 0
	o.respawn_tick = tick + GameConst.RESPAWN_TICKS
	_end_decoys_of(o)
	if by != null and by.team != o.team:
		bot_map.note_trouble(o.team, o.state.pos, 1.0, tick)
	kill_log.append(cause)
	if kill_log.size() > 32:
		kill_log.pop_front()
	var how := 0
	var from := by.state.pos if by != null else o.state.pos
	var with := GameConst.Slot.MAIN as int
	if by != null and cause in [Protocol.Kill.GUN, Protocol.Kill.PISTOL, Protocol.Kill.HEADSHOT, Protocol.Kill.HELLFIRE, Protocol.Kill.LAUNCHER, Protocol.Kill.MELEE]:
		var bd := def_of(by)
		with = by.state.slot
		if cause == Protocol.Kill.LAUNCHER: # they may hold something else by the time it lands
			with = GameConst.Slot.MAIN if bd.primary.kind == WeaponDef.Kind.LAUNCH else GameConst.Slot.SECOND
		if cause == Protocol.Kill.HEADSHOT: how |= Protocol.HOW_HEAD
		if with == GameConst.Slot.SECOND: how |= Protocol.HOW_PISTOL
		if with == GameConst.Slot.MELEE: how |= Protocol.HOW_MELEE
		if Loadout.bullets_explode(by.state, bd): how |= Protocol.HOW_HELLFIRE
		how |= ([bd.main_pick, bd.second_pick, bd.melee_pick][with] as int) << Protocol.HOW_GUN_SHIFT
	if by != null and by.decoy_of != 0:
		by = players.get(by.decoy_of) # a decoy's kills count for its owner
		how |= Protocol.HOW_DECOY
	# Falling or blowing yourself up while running from someone counts for them.
	if (by == null or by == o) and cause != Protocol.Kill.SWITCHED and cause != Protocol.Kill.VEHICLE and o.last_attacker != 0 and tick - o.last_attacker_tick < 300:
		by = players.get(o.last_attacker)
		if by != null:
			how |= Protocol.HOW_LATE
			from = by.state.pos
	if cause != Protocol.Kill.SWITCHED:
		o.deaths += 1
		homes.note_loss(o.team, o.state.pos)
	if by != null and by != o and by.team != o.team:
		by.kills += 1
		_hasten(by)
		scores[by.team] += 1
		_match_dirty = true
		_baton_due = true
		_baton_for_all = true
		_drop_heal(o.state.pos)
		_tell_helpers(o, by)
	o.last_attacker = 0
	var b := Wire.message(Protocol.S.DEATH)
	b.put_u8(o.id)
	b.put_u8(by.id if by != null else 0)
	b.put_u8(cause)
	b.put_u16(Gear.pack_def(by.class_index, def_of(by), with) if by != null else 0)
	Wire.put_vec3(b, o.state.pos)
	Wire.put_vel(b, o.state.vel + push)
	b.put_u8(how)
	b.put_u8(o.class_index)
	Wire.put_place(b, from)
	_broadcast(GameConst.CH_EVENTS, b)
	_roster_dirty = true


## Lets everyone know who had just hurt somebody that a teammate has finished now. This is what an assist
## is, for the note on the screen, the scoreboard and the pay.
func _tell_helpers(o: Player, by: Player) -> void:
	for id: int in o.hurt_by:
		var p: Player = players.get(id)
		if p != null and p != by and p.team == by.team and tick - int(o.hurt_by[id]) < GameConst.ASSIST_TICKS:
			p.assists += 1
			if not p.is_bot:
				var b := Wire.message(Protocol.S.ASSIST)
				b.put_u8(o.id)
				_send(p, GameConst.CH_EVENTS, b)


func _spawn(p: Player) -> void:
	if p.ready_at.size() < defs.size():
		_wait_anew(p)
	if p.alive:
		_note_wait(p, false)
	p.class_index = p.next_class
	if p.is_bot:
		p.gear = _bot_gear(p.class_index)
	p.kit = p.gear.outfit(defs[p.class_index], p.class_index)
	var d := p.kit
	var spots := homes.pick(p.team, p.home)
	if spots.is_empty():
		spots = [Transform3D(Basis.IDENTITY, Vector3(0, 1, 0))]
	# In that house, prefer a spot nobody is standing on, away from enemies.
	var best := spots[0]
	var best_score := -INF
	for t in spots:
		var score := _rng.randf() * 4.0
		for o: Player in players.values():
			if o.alive and o != p:
				var dist := o.state.pos.distance_to(t.origin)
				if dist < 1.2:
					score -= 100.0
				if o.team != p.team:
					score += minf(dist, 25.0)
		if score > best_score:
			best_score = score
			best = t
	_end_decoys_of(p)
	p.state.reset(best.origin, d, p.team)
	p.state.ability_cd = clampi(p.ready_at[p.class_index] - tick, 0, maxi(d.cooldown_ticks(), d.first_wait_ticks()))
	if p.is_bot:
		p.state.slides = false
	p.alive = true
	p.health = d.health
	p.spawn_count = p.spawn_count % 250 + 1
	p.spawn_tick = tick
	p.respawn_tick = 0
	p.protect_until = tick + GameConst.SPAWN_PROTECT_TICKS
	p.last_attacker = 0
	p.hurt_by.clear()
	p.burn_until = 0
	p.marked_until = 0
	p.dazed_until = 0
	var forward := -best.basis.z
	p.spawn_yaw = atan2(-forward.x, -forward.z)
	p.yaw_q = Wire.turn_q(p.spawn_yaw)
	p.pitch_q = 0
	if p.is_bot:
		p.brain.on_spawn(p.spawn_yaw)
	_roster_dirty = true


## Someone picked a class and pressed Deploy. The first time that puts them in the match.
func _deploy(p: Player, index: int, home := 0) -> void:
	var moved := home != 0 and home != p.home
	p.home = home if home <= map.get_homes(p.team).size() else 0
	index = p.gear.class_or_first(index)
	p.next_class = index
	p.choosing = false
	p.awake_at = tick
	if not p.deployed:
		p.deployed = true
		p.class_index = index
		p.kit = null
		_wait_anew(p)
		p.respawn_tick = tick + 1
		_roster_dirty = true
		_balance_bots()
		return
	if not p.alive or (not moved and index == p.class_index and p.gear.outfit(defs[index], index) == def_of(p)):
		return
	# Changing while still at home happens immediately, otherwise with the next respawn.
	if at_home(p) and phase == Protocol.Phase.PLAYING:
		_spawn(p)


func at_home(p: Player) -> bool:
	for t in map.get_spawns(p.team):
		if t.origin.distance_to(p.state.pos) < 6.5:
			return true
	return false


func _update_packs() -> void:
	for i in packs.size():
		var pack := packs[i]
		if pack.ready_at > 0:
			if tick >= pack.ready_at:
				pack.ready_at = 0
				pack.move()
				_broadcast(GameConst.CH_EVENTS, _pack_message(i))
			continue
		if (i + tick) % 3 != 0:
			continue
		for p: Player in players.values():
			if not p.alive or p.decoy_of != 0:
				continue
			var d := defs[p.class_index]
			if p.health >= d.health:
				continue
			var gap := p.state.pos - pack.pos
			if absf(gap.y) < 1.4 and gap.x * gap.x + gap.z * gap.z < 1.5:
				var amount := mini(ceili(d.health * 0.5), d.health - p.health)
				p.health += amount
				pack.ready_at = tick + GameConst.HEALTH_PACK_TICKS
				_broadcast(GameConst.CH_EVENTS, _pack_message(i))
				if not p.is_bot:
					var b := Wire.message(Protocol.S.HEAL)
					b.put_u16(amount)
					_send(p, GameConst.CH_EVENTS, b)
				break


## Everybody who gets killed leaves a little first aid kit on the floor.
func _drop_heal(from: Vector3) -> void:
	if not world.ray_floor(from + Vector3(0.0, 0.4, 0.0), from - Vector3(0.0, 9.0, 0.0)):
		return
	var d := Drop.new()
	d.id = _next_drop
	_next_drop = _next_drop % 60000 + 1
	d.pos = world.ray_pos
	d.pos.y = maxf(d.pos.y, world.water_at(d.pos) - 0.08) # it floats
	d.gone_at = tick + GameConst.DROP_TICKS
	drops.append(d)
	var b := Wire.message(Protocol.S.DROP)
	b.put_u16(d.id)
	b.put_u32(d.gone_at)
	Wire.put_place(b, d.pos)
	_broadcast(GameConst.CH_EVENTS, b)


## Whoever is hurt and walks over one gets it, from either team.
func _update_drops() -> void:
	for i in range(drops.size() - 1, -1, -1):
		var drop := drops[i]
		if tick >= drop.gone_at:
			drops.remove_at(i)
			continue
		for p: Player in players.values():
			if not p.alive or p.decoy_of != 0 or p.health >= defs[p.class_index].health:
				continue
			var gap := p.state.pos - drop.pos
			if absf(gap.y) < 1.4 and gap.x * gap.x + gap.z * gap.z < 1.2:
				var amount := mini(GameConst.DROP_HEAL, defs[p.class_index].health - p.health)
				p.health += amount
				drops.remove_at(i)
				var b := Wire.message(Protocol.S.DROP_TAKEN)
				b.put_u16(drop.id)
				_broadcast(GameConst.CH_EVENTS, b)
				if not p.is_bot:
					b = Wire.message(Protocol.S.HEAL)
					b.put_u16(amount)
					_send(p, GameConst.CH_EVENTS, b)
				break


func _pack_message(i: int) -> StreamPeerBuffer:
	var b := Wire.message(Protocol.S.PACK)
	b.put_u8(i)
	b.put_u8(1 if packs[i].ready_at == 0 else 0)
	Wire.put_place(b, packs[i].pos)
	return b


# --- Match -------------------------------------------------------------------------


func _new_match() -> void:
	ballot.clear()
	votes.clear()
	phase = Protocol.Phase.PLAYING
	match_no += 1
	match_began = tick
	scores = [0, 0]
	winner = -1
	phase_end_tick = tick + opts.time_limit_minutes * 60 * GameConst.TICK_RATE if opts.time_limit_minutes > 0 else 0
	for o: Player in players.values():
		if o.decoy_of != 0:
			_end_decoy(o, null)
	drops.clear()
	grenades.clear()
	mines.clear()
	blazes.clear()
	homes.forget()
	for d in world.doors:
		_set_door(d, Protocol.DoorState.CLOSED)
		if d.glass_damage > 0.0:
			world.set_door_glass(d, false)
			_broadcast(GameConst.CH_EVENTS, _door_message(d))
	for pane in world.panes:
		world.set_pane(pane, false)
	_broadcast(GameConst.CH_EVENTS, _panes_message())
	for d in world.doors:
		d.wear = 0.0
	wreck.reset()
	bot_map.forget()
	_broadcast(GameConst.CH_EVENTS, wreck.everything())
	car_fires.reset()
	_broadcast(GameConst.CH_EVENTS, car_fires.everything())
	for i in packs.size():
		packs[i].ready_at = 0
		packs[i].move()
		_broadcast(GameConst.CH_EVENTS, _pack_message(i))
	_seats = _seats.filter(func(s: Baton.Seat) -> bool: return not s.away) # a new match, a new score
	for p: Player in players.values():
		p.kills = 0
		p.deaths = 0
		p.assists = 0
		p.damage = 0
		p.played = 0
		var was_dead := not p.alive
		p.alive = false
		_wait_anew(p)
		if p.choosing and was_dead:
			p.respawn_tick = tick # as soon as they're done choosing
		elif p.deployed:
			_spawn(p)
	_match_dirty = true
	_roster_dirty = true


func _update_match() -> void:
	if gathering_until > 0:
		return # the clock waits
	if phase == Protocol.Phase.PLAYING:
		var over := phase_end_tick > 0 and tick >= phase_end_tick
		if opts.score_limit > 0 and maxi(scores[0], scores[1]) >= opts.score_limit:
			over = true
		if over:
			phase = Protocol.Phase.ENDED
			winner = -1 if scores[0] == scores[1] else (0 if scores[0] > scores[1] else 1)
			_over_at = tick
			_open_vote()
			phase_end_tick = tick + (GameConst.VOTE_TICKS if not ballot.is_empty() else GameConst.MATCH_END_TICKS)
			_match_dirty = true
			_roster_dirty = true # goes out first, so everybody has the final numbers when they hear that it's over
	elif tick >= phase_end_tick:
		_go_on()


# --- The vote on the next map --------------------------------------------------------------


func _open_vote() -> void:
	ballot.clear()
	votes.clear()
	if opts.places.size() < 2:
		return
	var list := range(opts.places.size())
	while list.size() > GameConst.VOTE_CHOICES:
		list.remove_at(_rng.randi() % list.size())
	for i: int in list:
		ballot.append(opts.places[i])
	_ballot_dirty = true


## Is there room for everybody who is here? Bots don't need any.
func fits(place: Place) -> bool:
	return human_count() <= place.team_size * 2


func _on_vote(p: Player, i: int) -> void:
	if phase != Protocol.Phase.ENDED or i >= ballot.size() or not fits(ballot[i]) or votes.get(p.id, -1) == i:
		return
	votes[p.id] = i
	_ballot_dirty = true
	if votes.size() >= human_count():
		# Nobody left to wait for. But they still get to see the result of the match.
		phase_end_tick = mini(phase_end_tick, maxi(tick + 3 * GameConst.TICK_RATE, _over_at + 8 * GameConst.TICK_RATE))
		_match_dirty = true


func _count_votes() -> Array[int]:
	var count: Array[int] = []
	count.resize(ballot.size())
	for id in votes:
		count[votes[id]] += 1
	return count


## The map with the most votes. If several have as many, or nobody voted, chance decides between those.
func _vote_result() -> Place:
	var count := _count_votes()
	var best: Array[Place] = []
	var most := 0
	for i in ballot.size():
		if not fits(ballot[i]) or count[i] < most:
			continue
		if count[i] > most:
			most = count[i]
			best.clear()
		best.append(ballot[i])
	return best[_rng.randi() % best.size()] if not best.is_empty() else null


func _ballot_message() -> StreamPeerBuffer:
	var b := Wire.message(Protocol.S.BALLOT)
	var count := _count_votes()
	b.put_u8(ballot.size())
	for i in ballot.size():
		Wire.put_text(b, MapList.of(ballot[i].path).id)
		b.put_u8(count[i])
		b.put_u8(mini(ballot[i].team_size * 2, 255))
		b.put_u8(int(fits(ballot[i])))
	return b


## The next match, on the map that won.
func _go_on() -> void:
	var next := _vote_result() if not ballot.is_empty() else null
	if next == null or next.path == opts.map_path:
		_new_match()
	else:
		_change_map(next)


## Everybody keeps their line to us, but starts over: they load the next map and say hello again. For the match it's as if
## it had moved to another host, so they find their seats the same way.
func _change_map(next: Place) -> void:
	ballot.clear()
	votes.clear()
	say("The next match is on %s." % MapList.of(next.path).title)
	_even_out(next.team_size)
	var t := _make_baton()
	t.wreck = PackedByteArray()
	t.hurt = PackedInt32Array()
	t.cars = PackedByteArray()
	t.phase = Protocol.Phase.PLAYING
	t.scores = [0, 0]
	t.winner = -1
	t.match_no = match_no + 1
	t.match_began = tick
	t.phase_end_tick = tick + opts.time_limit_minutes * 60 * GameConst.TICK_RATE if opts.time_limit_minutes > 0 else 0
	t.seats = t.seats.filter(func(s: Baton.Seat) -> bool: return s.is_bot or not s.away or players.has(s.id))
	for s in t.seats: # a new match, a new score
		s.kills = 0
		s.deaths = 0
		s.assists = 0
		s.damage = 0
		s.played = 0
		s.wait = 0
	opts.map_path = next.path
	opts.team_size = next.team_size
	opts.bot_fill = next.bot_fill
	opts.score_limit = next.score_limit
	_loading.clear()
	for p: Player in players.values():
		if p.peer != null and p.peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
			_loading[p.peer] = p.id
			_pending[p.peer] = 0
			for s in t.seats:
				if s.id == p.id:
					s.away = false
	for peer: ENetPacketPeer in _pending: # also those who were just about to come in
		_tell_place(peer)
		_set_patience(peer, true) # both sides stand still while they load
	_host.flush()
	for w in _side:
		(w.host as ENetConnection).flush()
	players.clear()
	_by_peer.clear()
	_old_prints.append(_map_print)
	_drop_map()
	_load_map()
	heirs = Heirs.new()
	_take_baton(t)
	for peer: ENetPacketPeer in _pending:
		_pending[peer] = Time.get_ticks_msec()
	gathering_until = Time.get_ticks_msec() + 14000 # a slow PC loads the map first. Who needs longer comes in later, to the same seat


## On a smaller map a team may have too many people. Then some go over to the other one, friends last.
func _even_out(team_size: int) -> void:
	for team in 2:
		var people: Array = players.values().filter(func(p: Player) -> bool: return not p.is_bot and p.team == team)
		people.sort_custom(func(a: Player, b: Player) -> bool: return (a.squad == 0) and (b.squad != 0))
		while people.size() > team_size:
			var p := people.pop_front() as Player
			p.team = 1 - team
			p.home = 0


func _drop_map() -> void:
	nav.cleanup()
	world.cleanup()
	_viewport.free()
	world = SimWorld.new()
	wreck = Wreckage.new()
	car_fires = CarFires.new()
	bot_map = BotMap.new()
	homes = HomePicker.new()
	packs.clear()
	drops.clear()
	grenades.clear()
	mines.clear()
	blazes.clear()
	sides = [[], []]
	_doors_by.clear()
	_ajar.clear()
	_noises.clear()
	_shots.clear()
	_shot_owners.clear()


func _match_message() -> StreamPeerBuffer:
	var b := Wire.message(Protocol.S.MATCH)
	b.put_u8(phase)
	b.put_u16(scores[0])
	b.put_u16(scores[1])
	b.put_u32(phase_end_tick)
	b.put_8(winner)
	b.put_u16(opts.score_limit)
	b.put_u16(match_no & 0xFFFF)
	b.put_u32(match_began)
	b.put_u8(clampi(missing(), 1, 200) if gathering_until > 0 else 0)
	return b


# --- Sending -------------------------------------------------------------------------


func _send(p: Player, channel: int, b: StreamPeerBuffer, reliable := true) -> void:
	if p.peer != null and p.peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
		p.peer.send(channel, b.data_array, ENetPacketPeer.FLAG_RELIABLE if reliable else 0)


func _broadcast(channel: int, b: StreamPeerBuffer) -> void:
	for p: Player in players.values():
		if not p.is_bot:
			_send(p, channel, b)


func _send_welcome(p: Player) -> void:
	var b := Wire.message(Protocol.S.WELCOME)
	b.put_u8(p.id)
	b.put_u32(tick)
	b.put_u8(1 if p.is_host else 0)
	Wire.put_text(b, opts.server_name)
	Wire.put_text(b, game_id)
	b.put_u8(1 if can_move() else 0)
	Wire.put_text(b, code)
	b.put_u8(gen & 255)
	b.put_u8(1 if p.deployed else 0)
	b.put_u8(p.next_class)
	b.put_u8(opts.bot_skill)
	var raw := ClassDef.pack_numbers(defs)
	b.put_u32(raw.size())
	b.put_data(raw)
	_send(p, GameConst.CH_CONTROL, b)
	_send(p, GameConst.CH_CONTROL, _match_message())
	if not ballot.is_empty():
		_send(p, GameConst.CH_CONTROL, _ballot_message())
	for i in packs.size():
		_send(p, GameConst.CH_EVENTS, _pack_message(i))
	for d in world.doors:
		if d.open or d.broken or d.glass_gone:
			_send(p, GameConst.CH_EVENTS, _door_message(d))
	_send(p, GameConst.CH_EVENTS, _panes_message())
	_send(p, GameConst.CH_EVENTS, wreck.everything())
	_send(p, GameConst.CH_EVENTS, car_fires.everything())
	for o: Player in players.values():
		if o.decoy_of != 0:
			_send(p, GameConst.CH_EVENTS, _decoy_message(o))
	for m in mines:
		_send(p, GameConst.CH_EVENTS, _mine_message(m))
	for z in blazes:
		_send(p, GameConst.CH_EVENTS, _blaze_message(z))
	if p.is_host:
		_send_host_info()


func _send_roster() -> void:
	var b := Wire.message(Protocol.S.ROSTER)
	var people: Array[Player] = []
	for p: Player in players.values():
		if p.decoy_of == 0:
			people.append(p)
	b.put_u8(people.size())
	for p in people:
		if p.peer != null:
			p.ping_ms = roundi(p.peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
		b.put_u8(p.id)
		b.put_u8((1 if p.is_bot else 0) | (2 if p.is_host else 0) | (4 if p.alive else 0) | (8 if p.deployed else 0))
		b.put_u8(p.team)
		b.put_u8(p.class_index)
		b.put_u8(p.look)
		b.put_u8(p.number)
		Sights.write(b, p.sights)
		Cosmetics.write(b, p.worn)
		b.put_u16(mini(p.kills, 65535))
		b.put_u16(mini(p.deaths, 65535))
		b.put_u16(mini(p.assists, 65535))
		b.put_u32(p.damage)
		b.put_u16(mini(p.ping_ms, 9999))
		Wire.put_text(b, p.name)
		if not p.is_bot:
			Wire.put_text(b, p.stat_code)
			b.put_u32(p.played)
			b.put_u8(0 if p.squad == 0 else 1 + p.squad % 250)
	_broadcast(GameConst.CH_CONTROL, b)


func _send_snapshots() -> void:
	# Everyone's public details are the same for all receivers, so pack them once.
	var parts: Dictionary[int, PackedByteArray] = {}
	for p: Player in players.values():
		var b := StreamPeerBuffer.new()
		b.put_u8(p.id)
		if not p.alive:
			b.put_u16(0)
		else:
			var s := p.state
			var d := def_of(p)
			var flags := s.shown_flags()
			if s.ability_t > 0 and d.ability_type == ClassDef.Ability.HELLFIRE: flags |= Protocol.F_HELLFIRE
			if tick < p.protect_until: flags |= Protocol.F_PROTECTED
			if tick < p.burn_until: flags |= Protocol.F_BURNING
			if tick < p.marked_until: flags |= Protocol.F_MARKED
			if tick < p.dazed_until: flags |= Protocol.F_DAZED
			flags |= s.crouch << Protocol.F_CROUCH_SHIFT
			b.put_u16(flags & 0xFFFF)
			b.put_u8(flags >> Protocol.F_MORE_SHIFT)
			b.put_u8(p.spawn_count)
			b.put_u16(Gear.pack_def(p.class_index, d))
			Wire.put_place(b, s.pos)
			Wire.put_vel(b, s.vel)
			b.put_u16(p.yaw_q if not s.charging else s.charge_yaw)
			b.put_8(clampi(roundi(p.pitch_q / 258.0), -127, 127))
			b.put_u8(clampi(ceili(100.0 * p.health / maxi(1, d.health)), 0, 255))
			if s.car_on:
				Wire.put_place(b, s.car_pos)
				b.put_u16(Wire.turn_q(s.car_yaw))
		parts[p.id] = b.data_array
	var now := Time.get_ticks_msec()
	for p: Player in players.values():
		if p.is_bot:
			continue
		var b := Wire.message(Protocol.S.SNAPSHOT)
		b.put_u32(tick)
		b.put_u32(p.last_seq)
		b.put_u16(p.echo_ms)
		b.put_u8(clampi(now - p.echo_at, 0, 255))
		b.put_u8(mini(p.cmds.size(), 255))
		b.put_u8((1 if p.alive else 0) | (2 if tick < p.protect_until else 0) | (4 if tick < p.burn_until else 0) | (8 if tick < p.marked_until else 0))
		b.put_u8(p.spawn_count)
		b.put_u16(Gear.pack_def(p.class_index, def_of(p)))
		b.put_u8(p.next_class)
		b.put_u16(maxi(p.health, 0))
		b.put_u16(Wire.turn_q(p.spawn_yaw))
		b.put_u32(p.respawn_tick)
		if p.alive:
			p.state.write(b)
		b.put_u8(players.size() - 1)
		for id: int in parts:
			if id != p.id:
				b.put_data(parts[id])
		var count_at := b.get_position()
		b.put_u8(0)
		var count := 0
		for i in _shots.size():
			if _shot_owners[i] != p.id:
				b.put_data(_shots[i])
				count += 1
		var raw := b.data_array
		raw[count_at] = count
		if p.peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
			# With a big crowd of decoys it can outgrow one packet. Split it, but never resend it.
			p.peer.send(GameConst.CH_SNAPSHOT, raw, ENetPacketPeer.FLAG_UNRELIABLE_FRAGMENT if raw.size() > 1300 else 0)
			stat_snapshot_most = maxi(stat_snapshot_most, raw.size())


# --- Letting friends in through the router ----------------------------------------------


func _on_router_finished() -> void:
	say(router.status_text())
	_send_host_info()


## The host's screen shows whether the game code can work right now.
func meeting_changed() -> void:
	_send_host_info()


func _send_host_info() -> void:
	for p: Player in players.values():
		if p.is_host:
			var b := Wire.message(Protocol.S.HOST_INFO)
			b.put_u8(router.state)
			b.put_u8(1 if router.mapping_varies else 0)
			b.put_u16(opts.port)
			Wire.put_text(b, join_address())
			Wire.put_text(b, code)
			b.put_u8(listing.reached() if listing != null else 0)
			_send(p, GameConst.CH_CONTROL, b)


## What a friend on the internet has to type. Empty if we couldn't find out.
func join_address() -> String:
	if router.state == RouterHelper.State.OPENED:
		var ip := router.gateway_ip if router.gateway_ip != "" else external_address.get_slice(":", 0)
		if external_address != "":
			ip = external_address.get_slice(":", 0)
		if ip != "":
			return "%s:%d" % [ip, opts.port]
	return external_address


## Tells our router to expect someone. "seconds" is how long to keep knocking.
func let_in(address: String, seconds: int) -> void:
	var parts := GameClient.split_address(address)
	var ip := String(parts[0])
	var port := int(parts[1])
	if not ip.is_valid_ip_address() or port <= 0 or port > 65535:
		return
	var until := Time.get_ticks_msec() + seconds * 1000
	for q in _punch:
		if q.ip == ip and q.port == port:
			q.until = until
			return
	say("Opening the way for %s." % address)
	_punch.append({"ip": ip, "port": port, "until": until})
	if _punch.size() > (48 if opts.resume else 12):
		_punch.pop_front()


## A friend with a strict router wants in, and we don't know through which number they'll come.
## Knock on a lot of them, until they're in.
func knock_for(address: String, seconds: int, wait := 0.0) -> void:
	var parts := GameClient.split_address(address)
	var now := Time.get_ticks_msec()
	for k in _knocks:
		if k.address == address:
			k.until = now + seconds * 1000
			return
	if not String(parts[0]).is_valid_ip_address() or ":" in String(parts[0]) or not _may_try(now):
		return
	say("%s has a strict router, knocking on many doors." % parts[0])
	_knocks.append({"address": address, "ip": parts[0], "from": now + int(wait * 1000.0), "until": now + seconds * 1000, "seen": int(parts[1]), "numbers": ManyDoors.guesses(int(parts[1])), "at": 0})


## The other way round: our router is the strict one, so open many doors for them.
func open_doors(address: String, seconds: int) -> void:
	var parts := GameClient.split_address(address)
	var now := Time.get_ticks_msec()
	for o in _openers:
		if o.address == address:
			o.until = now + seconds * 1000
			return
	if not String(parts[0]).is_valid_ip_address() or ":" in String(parts[0]) or not _may_try(now):
		return
	say("Our router is strict, opening many doors for %s." % parts[0])
	_openers.append({"address": address, "doors": ManyDoors.new(), "until": now + seconds * 1000})


## Somebody could ask for this over and over just to bother us or someone else.
func _may_try(now: int) -> bool:
	while not _tries.is_empty() and now - _tries[0] > 60000:
		_tries.pop_front()
	if _tries.size() >= (40 if opts.resume else 12):
		return false
	_tries.append(now)
	return true


func _stop_knocking(ip: String) -> void:
	for k in _knocks:
		if k.ip == ip.trim_prefix("::ffff:"):
			_knocks.erase(k) # only one: a second friend in the same house still needs theirs
			return


func _update_knocks() -> void:
	if _knocks.is_empty():
		return
	var now := Time.get_ticks_msec()
	var each := maxi(2, 6 / _knocks.size())
	for i in range(_knocks.size() - 1, -1, -1):
		var k := _knocks[i]
		if now > int(k.until):
			_knocks.remove_at(i)
		elif now >= int(k.from):
			var numbers: PackedInt32Array = k.numbers
			for n in each:
				_host.socket_send(k.ip, numbers[k.at], ManyDoors.knock())
				k.at = int(k.at) + 1
				if k.at >= numbers.size(): # no luck with these, so take others
					numbers = ManyDoors.guesses(k.seen)
					k.numbers = numbers
					k.at = 0


func _update_openers() -> void:
	var now := Time.get_ticks_msec()
	# Only the first three at a time: a program may not have too many doors open at once. If more
	# are waiting they take turns, because the first ones may have given up long ago.
	var others_wait := _openers.size() > 3
	for i in range(mini(_openers.size(), 3) - 1, -1, -1):
		var o := _openers[i]
		var doors: ManyDoors = o.doors
		if doors.count() == 0:
			var parts := GameClient.split_address(o.address)
			doors.open(parts[0], parts[1])
			o.turn = now + 5000
		var heard := doors.poll()
		if heard == 0 and now < int(o.until):
			if others_wait and now > int(o.turn):
				doors.close()
				_openers.remove_at(i)
				_openers.append(o)
			continue
		doors.close()
		_openers.remove_at(i)
		if heard == 0:
			continue
		# From now on this door belongs to the match, and we tell them which one it is.
		var way := ENetConnection.new()
		if way.create_host_bound("0.0.0.0", heard, 2, GameConst.CHANNELS) == OK:
			say("Found a door for %s." % doors.ip)
			_side.append({"host": way, "ip": doors.ip, "port": doors.port, "until": now + 40000})
	for i in range(_side.size() - 1, -1, -1):
		var w := _side[i]
		var way: ENetConnection = w.host
		if w.get("stays", false):
			continue
		var used := way.get_peers().any(func(p: ENetPacketPeer) -> bool: return p.is_active())
		if used:
			w.until = now + 3000
		elif now > int(w.until):
			way.destroy()
			_side.remove_at(i)
		elif tick % 12 == 0:
			way.socket_send(w.ip, w.port, ManyDoors.knock(ManyDoors.THIS_ONE))


func _update_punch() -> void:
	if tick % 15 == 0 and not _punch.is_empty():
		# Two bytes that the game ignores. Sending them makes our router expect a reply.
		var junk := PackedByteArray([0x0F, 0xFE])
		var now := Time.get_ticks_msec()
		for i in range(_punch.size() - 1, -1, -1):
			if now > int(_punch[i].until):
				_punch.remove_at(i)
			else:
				# Some routers give a repeat visitor the next port up, so knock on a few.
				var six := ":" in String(_punch[i].ip)
				for extra in (1 if six else 3):
					(_six_host if six and _six_host != null else _host).socket_send(_punch[i].ip, mini(int(_punch[i].port) + extra, 65535), junk)
	if tick % 600 == 0 and router != null:
		router.keep_alive(_host)


# --- When the host leaves -------------------------------------------------------------------
#
# The match runs on this PC, so it has to move to somebody else's. That goes like this:
#   1. All the time, everybody measures their connection to everybody else, and the server keeps
#      a list of who would be the best next host (Heirs). Everybody also gets the baton: all that
#      one has to know to go on with the match.
#   2. When the host leaves, the match keeps running here for a few more seconds. Meanwhile the
#      next host's PC starts a server, and everybody connects to it in the background.
#   3. Once they're ready, the final baton goes over and everybody switches at the same moment.
# If this server is suddenly gone instead, everybody has what they need to do the same on their
# own: see HostMove.


func can_move() -> bool:
	return not opts.local_only


## All real people here except the host.
func _guests() -> Array[Player]:
	var out: Array[Player] = []
	for p: Player in players.values():
		if not p.is_bot and not p.is_host:
			out.append(p)
	return out


func _host_left() -> void:
	if handing_over or _moved_at > 0:
		return
	if can_move() and not waiting_for_baton and not _guests().is_empty():
		hand_over()
	else:
		stop()


func hand_over() -> void:
	if handing_over or _host == null:
		return
	handing_over = true
	_hand_over_at = Time.get_ticks_msec()
	opts.quit_with_host = false
	opts.host_pid = 0
	_hide()
	_choose_heirs()
	_next_heir()


## Nobody finds this match anymore: the next host uses the same game code.
func _hide() -> void:
	if listing != null:
		listing.queue_free()
		listing = null
	if _lan != null:
		_lan.close()
		_lan = null


## While we had no internet, the others went on with the match on another host. The bots can stay,
## but whoever is still here should be with them.
func others_went_on() -> void:
	if handing_over or waiting_for_baton or _moved_at > 0 or listing == null:
		return
	say("The others went on without this host.")
	_hide()
	_broadcast(GameConst.CH_CONTROL, _move_message(Protocol.Move.ELSEWHERE))


func is_strict() -> bool:
	return router.mapping_varies and router.state != RouterHelper.State.OPENED


func has_empty_seats() -> bool:
	return not _seats.is_empty()


func _next_heir() -> void:
	_heir = 0
	_heir_ready_at = 0
	_movers_ready.clear()
	for id in heirs.order:
		if players.has(id) and id not in _heirs_tried and players[id].peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
			_heir = id
			break
	if _heir == 0 or _heirs_tried.size() >= 4:
		say("Nobody can take over.")
		_nobody_can = true
		stop("The host left, and nobody else could take over.")
		return
	_heirs_tried.append(_heir)
	_heir_at = Time.get_ticks_msec()
	say("%s takes over (reaches %s)." % [players[_heir].name, str(heirs.why.get(_heir, []))])
	for p in _guests():
		_send(p, GameConst.CH_CONTROL, _move_message(Protocol.Move.PREPARE, p.id == _heir))


func _update_hand_over() -> void:
	var now := Time.get_ticks_msec()
	var guests := _guests()
	if guests.is_empty():
		say("Everybody left.")
		stop("")
		return
	if not players.has(_heir) or (_heir_ready_at == 0 and now - _heir_at > 25000) or _movers_ready.get(_heir, 1) == 0 or now - players[_heir].last_input_at > 4000:
		_next_heir()
		return
	if _heir_ready_at == 0:
		if _movers_ready.has(_heir):
			_heir_ready_at = now
		return
	var waiting := guests.filter(func(p: Player) -> bool: return not _movers_ready.has(p.id)).size()
	if waiting > 0 and now - _heir_ready_at < 7000:
		return
	say("Everybody goes over to %s now%s." % [players[_heir].name, "" if waiting == 0 else " (%d not ready)" % waiting])
	for p in guests:
		_send(p, GameConst.CH_CONTROL, _move_message(Protocol.Move.NOW, p.id == _heir))
	_moved_at = now
	handing_over = false


func _move_message(step: Protocol.Move, with_baton := false) -> StreamPeerBuffer:
	var b := Wire.message(Protocol.S.MOVE)
	b.put_u8(step)
	b.put_u8(_heir)
	b.put_u8((gen + maxi(1, _heirs_tried.size())) & 255)
	if with_baton:
		b.put_data(_make_baton().to_bytes())
	return b


# --- The next host --------------------------------------------------------------------------


func _on_card(p: Player, b: StreamPeerBuffer) -> void:
	var i := heirs.info(p.id)
	i.card.read(b)
	if b.get_available_bytes() < 4:
		return
	i.speed = b.get_u16() / 100.0
	i.cores = b.get_u8()
	i.can_host = b.get_u8() == 1
	_cards_due = true


func _on_links(p: Player, b: StreamPeerBuffer) -> void:
	var i := heirs.info(p.id)
	for n in mini(b.get_u8(), GameConst.MAX_HUMANS):
		if b.get_available_bytes() < 4:
			return
		var who := b.get_u8()
		var ping := b.get_u16()
		var loss := b.get_u8()
		if players.has(who) and who != p.id:
			i.links[who] = [-1.0 if ping == 65535 else ping / 4.0, minf(loss, 100.0)]


## Tells everybody how to reach the others. Addresses at home only go to people in the same house.
func _send_cards() -> void:
	if not can_move():
		return
	for p: Player in players.values():
		if p.is_bot:
			continue
		var mine := heirs.info(p.id).card
		var list: Array[Neighbors.Card] = []
		for o: Player in players.values():
			if o != p and not o.is_bot and heirs.infos.has(o.id):
				var c := heirs.infos[o.id].card
				if c.seen != "" or c.six != "" or not c.home.is_empty():
					list.append(c)
		var b := Wire.message(Protocol.S.CARDS)
		b.put_data(_key)
		b.put_u8(list.size())
		for c in list:
			var same_house := c.seen == "" or mine.seen == "" or c.seen.get_slice(":", 0) == mine.seen.get_slice(":", 0)
			b.put_u8(c.id)
			c.put(b, same_house)
		_send(p, GameConst.CH_CONTROL, b)


func _choose_heirs() -> void:
	if not can_move() or waiting_for_baton or _moved_at > 0:
		return
	var pings: Dictionary[int, float] = {}
	var host_id := 0
	for p: Player in players.values():
		if p.is_host:
			host_id = p.id
		elif not p.is_bot:
			pings[p.id] = p.ping_ms
	var first: int = heirs.order[0] if not heirs.order.is_empty() else 0
	var other := heirs.work_out(pings)
	var now := Time.get_ticks_msec()
	if not heirs.order.is_empty() and heirs.order[0] != first:
		var id := heirs.order[0]
		say("Next in line: %s (reaches %.1f of %d, cost %d, speed %.1f, cores %d)." % [players[id].name, heirs.why[id][0], pings.size() - 1, heirs.why[id][1], heirs.info(id).speed, heirs.info(id).cores])
	if not other and now - _heirs_at < 6000:
		return
	_heirs_at = now
	var b := Wire.message(Protocol.S.HEIRS)
	var list := heirs.order.duplicate()
	if host_id != 0:
		list.append(host_id) # if only the server breaks down, even they can go on
	b.put_u8(list.size())
	for id: int in list:
		b.put_u8(id)
	_broadcast(GameConst.CH_CONTROL, b)


## Whoever is next in line always has the latest score. The host's own game gets it too.
## Everybody gets it, because several hosts in a row could vanish, but the next three in line get it
## more often.
func _pass_on_baton(all: bool) -> void:
	if not can_move() or waiting_for_baton or _moved_at > 0:
		return
	var raw := PackedByteArray()
	var list: Array[int] = heirs.order.slice(0, 3)
	for p: Player in players.values():
		if not p.is_bot and (all or p.is_host or p.id in list):
			if raw.is_empty():
				raw = _make_baton().to_bytes()
			var b := Wire.message(Protocol.S.BATON)
			b.put_data(raw)
			_send(p, GameConst.CH_CONTROL, b)


func _make_baton() -> Baton:
	var t := Baton.new()
	t.gen = gen
	t.server_name = opts.server_name
	t.map_path = opts.map_path
	t.team_size = opts.team_size
	t.bot_fill = opts.bot_fill
	t.bots = opts.bots
	t.bot_skill = opts.bot_skill
	t.score_limit = opts.score_limit
	t.time_limit_minutes = opts.time_limit_minutes
	t.open_to_all = opts.open_to_all
	t.listed = opts.listed
	t.code = code
	t.game_id = game_id
	t.places = Place.all_text(opts.places)
	t.tick = tick
	t.phase = phase
	t.phase_end_tick = phase_end_tick
	t.scores = scores.duplicate()
	t.winner = winner
	t.match_no = match_no
	t.match_began = match_began
	t.wreck = Wear.gone(world)
	t.hurt = Wear.hurt(world, tick)
	t.cars = car_fires.save()
	# Real people first, in case there isn't enough room for everybody.
	for humans: bool in [true, false]:
		for p: Player in players.values():
			if p.decoy_of == 0 and p.is_bot != humans:
				t.seats.append(_seat_of(p))
		if humans:
			t.seats.append_array(_seats)
	return t


func _seat_of(p: Player) -> Baton.Seat:
	var s := Baton.Seat.new()
	s.id = p.id
	s.name = p.name
	s.is_bot = p.is_bot
	# The host is leaving, or their PC is gone. And who has been silent for this long won't come either.
	s.away = p.is_host or (not p.is_bot and Time.get_ticks_msec() - p.last_input_at > 5000)
	s.deployed = p.deployed
	s.team = p.team
	s.class_index = p.next_class
	s.look = p.look
	s.home = p.home
	s.number = p.number
	s.kills = p.kills
	s.deaths = p.deaths
	s.assists = p.assists
	s.damage = p.damage
	s.played = p.played
	s.wait = _wait_of(p)
	s.proof = p.proof
	s.stat_code = p.stat_code
	s.since = Time.get_ticks_msec()
	return s


# --- We are the next host -------------------------------------------------------------------


func _is_from_host(b: StreamPeerBuffer) -> bool:
	return opts.host_token != "" and Wire.get_text(b) == opts.host_token


## Everybody who will come over from the old host. Opens our router for them.
func _on_guests(b: StreamPeerBuffer) -> void:
	for i in mini(b.get_u8(), GameConst.MAX_HUMANS):
		if b.get_available_bytes() < 5:
			return
		var c := Neighbors.Card.new()
		c.read(b)
		for spot: String in [c.seen, c.six]:
			if spot != "":
				let_in(spot, 90)
		if c.seen == "":
			continue
		if opts.strict:
			if not c.varies: # with two strict routers there's no way
				open_doors(c.seen, 60)
		elif c.strict:
			knock_for(c.seen, 60)


func _take_baton(t: Baton) -> void:
	if t == null:
		say("The baton is damaged.")
		return
	waiting_for_baton = false
	tick = maxi(t.tick, 1)
	match_no = t.match_no
	match_began = mini(t.match_began, tick)
	phase = t.phase as Protocol.Phase
	scores = t.scores.duplicate()
	winner = t.winner
	phase_end_tick = t.phase_end_tick
	wreck.take_over(t.wreck, t.hurt)
	car_fires.take_over(t.cars)
	_seats.clear()
	var highest := 0
	for s in t.seats:
		highest = maxi(highest, s.id)
		s.class_index = mini(s.class_index, defs.size() - 1)
		if not s.is_bot:
			s.since = Time.get_ticks_msec()
			_seats.append(s)
		elif s.id > 0 and not players.has(s.id):
			var p := _add_bot(s.id, s.team, s.class_index)
			p.name = s.name
			p.look = s.look
			p.number = s.number
			p.kills = s.kills
			p.deaths = s.deaths
			p.assists = s.assists
			p.damage = s.damage
			p.played = s.played
			p.ready_at[p.class_index] = tick + s.wait * GameConst.TICK_RATE
	_next_id = highest % 250 + 1
	gathering_until = Time.get_ticks_msec() + 8000
	_gather_told = missing()
	_match_dirty = true
	_roster_dirty = true
	say("Going on at %d : %d, expecting %d." % [scores[0], scores[1], missing()])
	for e in _early:
		var peer: ENetPacketPeer = e[0]
		if peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
			_on_message(peer, e[1])
	_early.clear()


## How many are still on their way.
func missing() -> int:
	var n := 0
	for s in _seats:
		n += int(not s.away)
	return n


## Nobody gets to run around while the others are still coming over: everybody starts together,
## and the clock waits.
func _update_gathering() -> void:
	if phase_end_tick > 0:
		phase_end_tick += 1
	var missing := missing()
	if missing != _gather_told:
		_gather_told = missing
		_match_dirty = true
	if missing > 0 and Time.get_ticks_msec() < gathering_until:
		return
	gathering_until = 0
	for s in _seats:
		s.away = true # they can still come, but nobody waits for them any longer
	say("Everybody is here." if missing == 0 else "Going on without %d." % missing)
	if phase == Protocol.Phase.ENDED:
		_new_match()
	else:
		for p: Player in players.values():
			if p.deployed and not p.alive:
				p.respawn_tick = tick + 1
	_balance_bots()
	_match_dirty = true
	_baton_due = true
	_baton_for_all = true
	_heirs_at = 0


## Somebody we know? A secret that only they have is proof enough to take over from their own
## connection that just broke. Without it (they started the game again) their PC's code will do,
## but only if nobody sits there.
func _find_seat(proof: String, stat_code: String, from: String) -> Baton.Seat:
	for p: Player in players.values():
		if p.is_bot or p.peer == null:
			continue
		# Their old connection may still be there, because they're back faster than we could notice.
		var crashed := stat_code != "" and p.stat_code == stat_code and not p.is_host and p.peer.get_remote_address() == from and Time.get_ticks_msec() - p.last_input_at > 1500
		if (proof != "" and p.proof == proof) or crashed:
			var old := p.peer
			_remove_player(p)
			old.peer_disconnect_now()
			break
	for s in _seats:
		if proof != "" and s.proof == proof:
			_seats.erase(s)
			return s
	for s in _seats:
		if stat_code != "" and s.stat_code == stat_code:
			_seats.erase(s)
			return s
	return null


func _sit_down(p: Player, s: Baton.Seat) -> void:
	if gathering_until > 0 and not s.away:
		p.team = s.team
	elif p.squad != 0 and _team_of_squad(p.squad) >= 0:
		pass # with their friends, see _team_for()
	elif p.team != s.team:
		# Back to the old team, unless that has filled up in the meantime.
		var count := [0, 0]
		for o: Player in players.values():
			if not o.is_bot:
				count[o.team] += 1
		if count[s.team] <= count[1 - s.team] + 1:
			p.team = s.team
	p.class_index = p.gear.class_or_first(s.class_index)
	p.next_class = p.class_index
	p.home = s.home if p.team == s.team and s.home <= map.get_homes(p.team).size() else 0
	p.deployed = s.deployed
	p.kills = s.kills
	p.deaths = s.deaths
	p.assists = s.assists
	p.damage = s.damage
	p.played = s.played
	p.awake_at = tick
	p.ready_at[p.class_index] = tick + maxi(s.wait - (Time.get_ticks_msec() - s.since) / 1000, 0) * GameConst.TICK_RATE
	if p.deployed and gathering_until == 0:
		p.respawn_tick = tick + 30
		_balance_bots.call_deferred()


## For a few minutes, whoever drops out can come back to their old score.
func _keep_seat(p: Player) -> void:
	var s := _seat_of(p)
	s.away = true
	var now := Time.get_ticks_msec()
	_seats = _seats.filter(func(o: Baton.Seat) -> bool: return not o.away or now - o.since < 900000)
	if _seats.size() >= 16:
		_seats.pop_front()
	_seats.append(s)
