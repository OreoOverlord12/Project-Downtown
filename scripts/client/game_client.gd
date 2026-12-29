class_name GameClient
extends Node3D
## One player's view of the match: talks to the server, moves you instantly without
## waiting for an answer, and shows everyone else.

signal joined
signal closed(reason: String)
signal need_code(code: String, varies: bool)
signal place_known(title: String) ## the host told us which map it is; loading it takes a moment
signal next_place(path: String) ## the match is over, and the next one is on this map. The host waits until we've loaded it
signal roster_changed
signal match_changed
signal ballot_changed
signal host_info_changed
signal spawned
signal died(killer: String, cause: int, killer_class: int)
signal decoy_popped
signal assisted(victim: String)
signal chat(who: String, team: int, team_only: bool, text: String)
signal no_grenade ## tried to throw one without having any
signal no_spot ## the claymore can't stand there
signal feed(killer: Entry, victim: Entry, cause: int, killer_class: int)
signal hit(amount: int, flags: int, spot: Vector3, early: bool)
signal hurt(amount: int, from: Vector3, cause: int)
signal healed(amount: int)
signal denied
signal kill_confirmed(victim: String)
signal moving(step: Protocol.Move, heir: int, gen: int) ## the match goes to another host
signal host_lost(only_us: bool) ## no goodbye, just silence
signal paid(report: Progress.Report) ## Tokenz for a match, see MatchTally

enum Status { IDLE, CONNECTING, GREETING, PLAYING, CLOSED }

class Entry:
	var id := 0
	var name := ""
	var team := 0
	var class_index := 0
	var look := 0
	var number := Protocol.NO_NUMBER ## on the shirt
	var sights := PackedByteArray() ## see Sights
	var worn := PackedByteArray() ## camos and skins, see Cosmetics
	var deployed := false ## false while they're still picking a class
	var is_bot := false
	var is_host := false
	var alive := false
	var kills := 0
	var deaths := 0
	var assists := 0
	var damage := 0
	var played := 0 ## seconds; only for real people
	var ping := 0
	var stat_code := "" ## see PlayerCode; only for the logbook
	var squad := 0 ## only good for comparing

## One of the maps in the vote.
class Choice:
	var map: MapList.Entry
	var votes := 0
	var seats := 0 ## real people who fit there
	var fits := true

class Shot:
	var tick := 0
	var shooter := 0
	var class_index := 0
	var gun: WeaponDef
	var eye := Vector3.ZERO
	var yaw := 0.0
	var pitch := 0.0
	var shot_id := 0
	var spread := 0.0

## What everything that swings sounds like: in the air, on somebody, and on something else.
const SWINGS := {"bat": ["bat_swing", "bat_hit", "bat_wall"], "fists": ["punch_swing", "punch_hit", "punch_wall"],
	"knuckles": ["punch_swing", "knuckles_hit", "knuckles_wall"], "sledge": ["sledge_swing", "sledge_hit", "sledge_wall"]}
const RING := 256
const MASK := RING - 1
const SIGNAL_CLEAR := 8.0 ## the RC car's picture is perfect up to here (meters from us)
const SIGNAL_GONE := 55.0 ## and gone from here on; the city is 116 m long
const QUICK_FOLLOW := 10 ## ticks: a quick melee stays out this long after it lands, then the gun comes back
const QUICK_GIVE_UP := 150 ## ticks: whatever got in the way of it, it's over by then
const PAD_MEANT := 0.25 ## a controller's stick pushed this far is somebody using it, not drift
const ASSIST_REACH := 80.0 ## meters
const ASSIST_SLOW := 0.47 ## how much slower the stick turns with the crosshair on somebody
const ASSIST_FOLLOW := 0.51 ## how much of their movement the view goes along with
const ASSIST_MOST := 1.6 ## radians a second it follows at the most
const TAP := 0.2 ## seconds: a controller's grenade button that is held longer than this isn't a tap

var status := Status.IDLE
var my_id := 0
var is_host := false
var server_name := ""
var defs: Array[ClassDef] = []
var world := SimWorld.new()
var map: GameMap
var clock := ViewClock.new()
var roster: Dictionary[int, Entry] = {}
var remotes: Dictionary[int, RemotePlayer] = {}
var effects: Effects
var camera := Camera3D.new()
var view_model := ViewModel.new()
var caller := Caller.new() ## while we're not in yet
var _ways: Array[String] = [] ## every address the game might be at (Quick Match)
var _way_port := 0
var got_in := false ## true once we were in a match
var _hiss: AudioStreamPlayer
var _late_shell := 0.0 ## pump and bolt guns throw out the empty shell a bit later
var doors: DoorViews
var panes: PaneViews
var props: PropViews
var water: WaterViews
var sounds: MapSounds ## of the surroundings
var grenades: GrenadeViews
var mines: MineViews
var fires: FireViews
var vehicle_views: VehicleViews
var voice := VoiceChat.new()
var map_path := "" ## empty = the host tells us

var phase := Protocol.Phase.PLAYING
var scores: Array[int] = [0, 0]
var phase_end_tick := 0
var winner := -1
var score_limit := 0
var game_id := "" ## the same for everybody in this game
var bot_skill := 1
var match_no := 0
var match_began := 0
var ballot: Array[Choice] = [] ## the maps to vote on, after a match
var _patient := false
var my_vote := -1
var squad := 0 ## the same number for all friends in it, see Squad
var party := 1 ## how many of them are coming in with us
var match_waiting := 0 ## after a move: how many aren't here yet; nobody starts before then

# If the host leaves, somebody else goes on with the match: see HostMove
static var _secret := "" ## see Baton.proof_of()
var can_move := false
var game_code := ""
var gen := 0 ## how many times this match has moved
var neighbors: Neighbors
var hurry := false ## there will be a second try
var heirs: Array[int] = [] ## who would be the next host, best first
var baton := PackedByteArray() ## only if we're one of the first
var _quiet := 0 ## ticks since the last word from the host
var _cut := false ## the connection to the host is gone
var _told_lost := false
var _links_at := 0

## The page of the logbook that is being written during this match.
var mode := "" ## how we got here: quick, host, join or practice
var log: MatchLog
var _log_saved_at := 0
var _map_check := 0
var _numbers := ""
var _own_numbers := false ## the host changed something about the classes or guns
var _log_due := 0 ## when to save a match that just ended
var tally: MatchTally ## what we did in this match, for the pay

var host_state := 0
var host_varies := false
var host_port := 0
var host_code := "" ## what friends type to join
var host_reached := 0 ## how many meeting points know about this game

# Me
var state := PlayerState.new()
var alive := false
var deployed := false ## in the match; before that we only watch while picking a class
var is_protected := false
var health := 0
var class_index := 0
var next_class := 0
var kit: ClassDef ## our class with the guns we have in this life
var is_burning := false
var spawn_pick := 0 ## the spawn we have picked, see SpawnHome. 0: the game picks the safest one
var _spawn_team := -1 ## the team that was for
var _spawn_homes: Array[Array] = []
var _radar := 0.0 ## meters
var squad_marks: Dictionary[int, SquadMark] = {} ## player -> the spot they last pointed at
var is_marked := false ## a ping grenade found us: the other team sees where we are
var dazed := 0.0 ## seconds left of a concussion grenade
var _dazed_in := 0.0 ## it takes a moment to come on
var mine_fits := true ## the claymore in our hands can stand where we aim
var spawn_count := -1
var respawn_tick := 0
var _choosing := false ## the class screen is open, and the server knows
var yaw := 0.0
var pitch := 0.0
var seq := 0
var tick_offset := 0
var controls_on := true
var typing := false ## writing a message: the keys don't move us meanwhile
var warming_up := false
var input_override: Callable ## used by automatic tests

# Connection numbers for the F3 display and for testing
var ping_ms := 0.0
var loss_percent := 0.0
var server_queue := 0
var last_snapshot_at := 0.0
var stat_corrections := 0
var stat_correction_size := 0.0
var stat_last_fix := ""
var stat_replayed := 0
var stat_early_hits := 0
var stat_confirmed_hits := 0
var stat_snapshots := 0
var stat_missed := 0

var _host: ENetConnection
var _peer: ENetPacketPeer
var _address := ""
var _port := 0
var _local_port := 0
var _is_local := false
var _token := ""
var _player_name := ""
var _want_class := 0
var _attempt_at := 0
var _began_at := 0
var _asked_code := false
var _code := ""
var _code_varies := false
var _helper: RouterHelper

var _cmds: Array[PlayerCmd] = []
var _states: Array[PlayerState] = []
var _ev := SimEvents.new()
var _scratch := SimEvents.new()
var _server_state := PlayerState.new()
var _last_snapshot := -1
var _ack := 0
var _prev_pos := Vector3.ZERO
var _smooth := Vector3.ZERO ## hides small corrections
var _step_smooth := 0.0 ## hides stair bumps
var _decoys: Dictionary[int, int] = {} ## copies on the map, and whose they are
var _my_car: CarView
var _my_body: CharacterModel ## only casts our shadow; seen for real from the RC car
var _my_body_key := []
var _my_pose := CharacterModel.Pose.new()
var _shade: GroundShade
var _my_car_before := Vector3.ZERO
var _my_car_yaw_before := 0.0
var _driving := false
var _body_look := Vector2.ZERO ## where we looked before driving the car
var _booms := {} ## our own explosions that we already showed
var _bangs: Array[Array] = [] ## what other people's bullets and rounds blew up, until their moment comes
var infrared := false ## the picture is infrared in this frame, everywhere or only in "glass"
var glass := PackedVector2Array()
var _lean := 0.0 ## how far the view tips over while sliding
var _turn_left := 0.0 ## how much further the view can turn right now, while Bob is charging
var _slammed := {} ## people our charge already hit on this screen
var _packs: Array[Node3D] = []
var _drops: Dictionary[int, Node3D] = {} ## little first aid kits on the floor
var _drop_ends: Dictionary[int, int] = {}
var _shots: Array[Shot] = []
var _early := {} ## shots where we already showed a hit marker
var _kick := Vector2.ZERO ## where recoil has pushed the aim
var _kick_goal := Vector2.ZERO ## where it is being pushed to; settles when we stop shooting
var _burst := 0 ## shots since we last let go
var _since_shot := 9.0
var _punch := Vector2.ZERO ## view jolts that don't change the aim
var _shake := 0.0
var _fov := 95.0
var _eye := GameConst.EYE_HEIGHT
var _aim_on := false
var _sprint_on := false
var _crouch_on := false
var _want := GameConst.Slot.MAIN as int ## what we want in our hands
var _held := false ## a grenade was in our hands
# Quick melee: take it out, hit once, and go back to what was in the hands. It only presses the same
# buttons a player would, so the host sees nothing new.
var _quick_back := -1 ## the slot to go back to, or -1 while there's no quick melee going on
var _quick_hit := false ## the click for it has been made
var _quick_ticks := 0 ## since it began
var _quick_after := 0 ## since it landed
var _put_away := false ## pressed the key of the gun that comes back after a claymore
var _nade_key := -1.0 ## controller: for how long the grenade button is down, in seconds, or -1
var _stick_hold := 0.0
var _look_speed := Vector2.ZERO
var _step_distance := 0.0
var _stroke_was := 0.0 ## see ViewModel.stroke
var _afloat := 0.0 ## 1 while swimming: the picture goes up and down a bit
var _dry := 0 ## ticks since we last swam
var _death_pos := Vector3.ZERO
var _killer := 0
var _loss_window := 0
var _loss_missed := 0
var aim_target: RemotePlayer
var _pad_aim := false ## what aimed last was a controller's stick, so aim assist may help
var _assist_id := -1 ## who aim assist was on in the last frame, and in which direction they were
var _assist_at := Vector2.ZERO
var _assist_near := 0.0 ## how close the crosshair is to them, 0 to 1


func _ready() -> void:
	for i in RING:
		_cmds.append(PlayerCmd.new())
		_states.append(PlayerState.new())
	defs = ClassDef.load_all()
	kit = MyGear.outfit(defs, 0)
	effects = Effects.new()
	add_child(effects)
	add_child(camera)
	camera.near = 0.04
	camera.far = 420.0
	camera.add_child(view_model)
	view_model.case_out.connect(effects.casing)
	view_model.visible = false
	camera.make_current()
	voice.client = self
	add_child(voice)
	Settings.changed.connect(_on_settings)


func _exit_tree() -> void:
	Sfx.muffle(0.0)
	_disconnect()
	world.cleanup()


# --- Connecting -----------------------------------------------------------------------


## Splits "1.2.3.4:5678" into its parts.
static func split_address(text: String) -> Array:
	text = text.strip_edges().trim_prefix("udp://").trim_suffix("/")
	if text.begins_with("["): # [2001:db8::1]:24777
		var after := text.get_slice("]", 1).trim_prefix(":")
		return [text.get_slice("]", 0).trim_prefix("["), int(after) if after.is_valid_int() else GameConst.DEFAULT_PORT]
	if text.count(":") == 1:
		var port := text.get_slice(":", 1).strip_edges()
		return [text.get_slice(":", 0).strip_edges(), int(port) if port.is_valid_int() else 0]
	return [text, GameConst.DEFAULT_PORT]


static func is_local_address(ip: String) -> bool:
	return ip == "localhost" or RouterHelper._is_private(ip)


## Joins a game that Quick Match or a game code found. Tries every way in at the same time.
func join_found(addresses: Array[String], from_port: int, from_six: int, player_name: String, wanted_class: int) -> void:
	_ways = addresses
	_way_port = from_port
	caller.six_port = from_six
	var first := split_address(addresses[0])
	join(first[0], first[1], player_name, wanted_class)


func join(address: String, port: int, player_name: String, wanted_class: int, token := "") -> void:
	_address = address
	_port = port
	_player_name = player_name
	_want_class = wanted_class
	_token = token
	_is_local = is_local_address(address)
	status = Status.CONNECTING
	_began_at = Time.get_ticks_msec()
	if map_path != "":
		_build_view()
	if _ways.is_empty():
		_ways = [address if ":" not in address else "[%s]" % address]
		_ways[0] += ":%d" % port
	if _way_port > 0:
		_local_port = _way_port
	elif not _is_local:
		# Find out how the host's router will see us, in case it needs to let us in.
		_local_port = randi_range(31000, 59000)
		_helper = RouterHelper.new()
		add_child(_helper)
		_code = await _helper.find_external_address(_local_port, _stun_override(), 1.6)
		_code_varies = _helper.mapping_varies
		if status != Status.CONNECTING:
			return
		_began_at = Time.get_ticks_msec()
		if _code != "" and _code.get_slice(":", 0) == address:
			# That's our own address: the host is in this house, and most routers don't let you
			# in from the inside. Find the way over the home network instead.
			NetLog.add("That address is this home's own, so I'm looking on the home network")
			var lan := LanFinder.new()
			lan.found.connect(func(g: Dictionary) -> void:
				if int(g.port) == port and status == Status.CONNECTING:
					caller.add_way("%s:%d" % [g.ip, g.port]))
			add_child(lan)
	NetLog.add("Trying to join %s" % ", ".join(_ways))
	caller.local_port = _local_port
	caller.begin(_ways)


## Goes on with a match that has moved to another host, over a line that is open already.
## "token" and "p_baton" are only for the one whose PC is the new host.
func adopt(line: Caller, player_name: String, wanted_class: int, token := "", p_baton := PackedByteArray()) -> void:
	_player_name = player_name
	_want_class = wanted_class
	_token = token
	_address = line.address
	_is_local = is_local_address(_address)
	status = Status.CONNECTING
	_began_at = Time.get_ticks_msec()
	_build_view()
	_host = line.host
	_peer = line.peer
	line.host = null
	line.peer = null
	if token != "" and not p_baton.is_empty():
		var b := Wire.message(Protocol.C.BATON)
		Wire.put_text(b, token)
		b.put_data(p_baton)
		_send(GameConst.CH_CONTROL, b)
	elif not _clear_mail():
		return
	_greet()


## The next match is on another map. What is still on its way was about the old one, and would open doors and
## break windows here. The host says nothing new before we say hello.
func _clear_mail() -> bool:
	_patient = true
	for i in 6:
		while true:
			var event := _host.service(0)
			var type: int = event[0]
			if type == ENetConnection.EVENT_DISCONNECT:
				_close.call_deferred("The host closed the connection.")
				return false
			if type != ENetConnection.EVENT_RECEIVE:
				break
			var data := _peer.get_packet()
			if data.size() > 0 and data[0] == Protocol.S.BYE:
				_on_message.call_deferred(data)
				return false
		OS.delay_msec(4)
	return true


## What broke on our screen after the host wrote its last note for whoever goes on.
func add_what_we_saw(t: Baton) -> void:
	if props != null and t.match_no == match_no & 0xFFFF and phase == Protocol.Phase.PLAYING:
		Wear.add_seen(t, world, props.stage_of)


## The map and everything in it.
func _build_view() -> void:
	map = (load(map_path) as PackedScene).instantiate() as GameMap
	add_child(map)
	map.load_look()
	map.match_brightness()
	_show_sides()
	world.setup(get_world_3d())
	map.add_doors(world)
	map.add_windows(world)
	map.add_props(world)
	effects.world = world
	doors = DoorViews.new()
	add_child(doors)
	doors.setup(map, world, effects)
	panes = PaneViews.new()
	add_child(panes)
	panes.setup(map, world, effects)
	props = PropViews.new()
	add_child(props)
	props.setup(map, world, effects)
	grenades = GrenadeViews.new()
	add_child(grenades)
	grenades.setup(world, effects)
	sounds = MapSounds.new()
	add_child(sounds)
	sounds.setup(map, world)
	water = WaterViews.new()
	add_child(water)
	water.setup(effects, world)
	grenades.water = water
	props.water = water
	props.grenades = grenades
	grenades.burst_here.connect(_on_burst_here)
	mines = MineViews.new()
	add_child(mines)
	mines.setup(world)
	fires = FireViews.new()
	add_child(fires)
	fires.setup(effects)
	vehicle_views = VehicleViews.new()
	add_child(vehicle_views)
	vehicle_views.setup(map, effects)
	props.broke.connect(_let_go)
	_make_packs()
	if DisplayServer.get_name() != "headless":
		_shade = GroundShade.new()
		add_child(_shade)
		_shade.setup(world)
	_on_settings()
	camera.look_at_from_position(map.view_from, map.view_to)


## Lets automatic tests use their own address server.
func _stun_override() -> Array[String]:
	var out: Array[String] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--stun="):
			out.assign(Array(a.trim_prefix("--stun=").split(",", false)))
	return out


func _connect_step() -> void:
	var now := Time.get_ticks_msec()
	if status == Status.CONNECTING:
		if not caller.is_calling():
			return # still finding out our own address
		if caller.step():
			_host = caller.host
			_peer = caller.peer
			_address = caller.address
			caller.host = null
			if map != null:
				_greet()
			else: # wait for the host to say which map it is, see _on_place()
				status = Status.GREETING
				_attempt_at = Time.get_ticks_msec()
			return
		if caller.is_hopeless():
			_close("Couldn't connect to this match.")
			return
		if not _is_local and _way_port == 0 and not _asked_code and now - _began_at > 5000:
			_asked_code = true
			need_code.emit(_code, _code_varies)
		var limit := 45000 if _is_local else 300000
		if _way_port > 0:
			limit = (18000 if hurry else 32000) if caller.tried_doors else 13000
		if now - _began_at > limit:
			NetLog.add("Nobody answered")
			_close("Nobody answered. Is the match still running?")
	elif status == Status.GREETING and now - _attempt_at > (45000 if _patient else 12000): # the host may still be loading the next map
		NetLog.add("The host stopped answering")
		_close("The host doesn't respond.")


func _disconnect() -> void:
	caller.close()
	if _host != null:
		if _peer != null and _peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
			# Let the last messages out before hanging up.
			_peer.peer_disconnect_later()
			for i in 8:
				_host.service(8)
				if _peer.get_state() != ENetPacketPeer.STATE_CONNECTED and _peer.get_state() != ENetPacketPeer.STATE_DISCONNECT_LATER:
					break
			if _peer.is_active():
				_peer.peer_disconnect_now()
				_host.flush()
		_host.destroy()
	_host = null
	_peer = null


func _close(reason: String) -> void:
	if status == Status.CLOSED:
		return
	status = Status.CLOSED
	_close_log()
	_close_tally(MatchTally.End.CUT_OFF)
	_disconnect()
	closed.emit(reason)


func leave() -> void:
	status = Status.CLOSED
	_close_log()
	_close_tally(MatchTally.End.LEFT)
	_disconnect()


func _close_log() -> void:
	_save_log()
	log = null


## The first word from the host. If we've only just learned which map it is, load that before saying hello.
func _on_place(b: StreamPeerBuffer) -> void:
	if map != null and got_in or status == Status.GREETING and map != null:
		var next := Wire.get_text(b)
		if next != map_path and MapList.has(next):
			next_place.emit(next)
		return
	if map != null or status != Status.GREETING:
		return
	var path := Wire.get_text(b)
	if not MapList.has(path):
		_close("This match is on a map that you don't have. Restart the game on both PCs to update.")
		return
	map_path = path
	place_known.emit(MapList.of(path).title)
	for i in 2: # so that it's on the screen before everything stands still for a moment
		await get_tree().process_frame
	if status != Status.GREETING or map != null:
		return
	_build_view()
	_greet()


## Gives away the line to the host, for the one who goes on with the next map. After this, nothing here talks to them anymore.
func hand_line() -> Caller:
	var line := Caller.new()
	line.host = _host
	line.peer = _peer
	line.address = _address
	_host = null
	_peer = null
	return line


## Tells the host who we are.
func _greet() -> void:
	_peer.throttle_configure(5000, 32, 0)
	_peer.set_timeout(32, 12000, 45000)
	status = Status.GREETING
	_attempt_at = Time.get_ticks_msec()
	var b := Wire.message(Protocol.C.HELLO)
	b.put_u16(GameConst.NET_VERSION)
	_map_check = map.fingerprint()
	b.put_u32(_map_check)
	Wire.put_text(b, _player_name)
	Wire.put_text(b, _token)
	b.put_u8(_want_class)
	b.put_u8(int(Settings.num("look")))
	b.put_u8(wanted_number())
	Sights.write(b, MySights.all())
	Cosmetics.write(b, MyCosmetics.all())
	MyGear.all(defs).write(b)
	Wire.put_text(b, PlayerCode.mine())
	Wire.put_text(b, secret())
	b.put_u32(squad)
	b.put_u8(party)
	_send(GameConst.CH_CONTROL, b)


## Made up when the game starts. It gets us our own seat back after the match has moved, or
## after our connection broke.
static func secret() -> String:
	if _secret == "":
		_secret = Crypto.new().generate_random_bytes(16).hex_encode()
	return _secret


func _poll() -> void:
	while _host != null:
		var event := _host.service(0)
		var type: int = event[0]
		if type == ENetConnection.EVENT_NONE or type == ENetConnection.EVENT_ERROR:
			break
		if event[1] != _peer:
			continue
		if type == ENetConnection.EVENT_DISCONNECT:
			if status == Status.PLAYING and can_move:
				_cut = true # maybe the host is gone, or it's just us: _watch_host() finds out
				return
			elif status == Status.PLAYING:
				_close("Connection to the host lost.")
			else:
				_close("The host closed the connection.")
			return
		elif type == ENetConnection.EVENT_RECEIVE:
			var data := _peer.get_packet()
			if data.size() > 0:
				_on_message(data)


func _send(channel: int, b: StreamPeerBuffer, reliable := true) -> void:
	if _peer != null and _peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
		_peer.send(channel, b.data_array, ENetPacketPeer.FLAG_RELIABLE if reliable else 0)


## Puts one of everything in front of the camera for a moment, behind the loading screen.
## Graphics drivers prepare things the first time they're drawn, and this gets that out of
## the way so the first shot or explosion of the match doesn't stutter.
func warm_up() -> void:
	if DisplayServer.get_name() == "headless":
		return
	warming_up = true
	var shelf := Node3D.new()
	camera.add_child(shelf)
	var before := camera.transform
	camera.look_at_from_position(map.view_from, map.view_to)
	shelf.position = Vector3(0, -0.8, -7)
	var x := -4.5
	for team in 2:
		for i in defs.size():
			var m := CharacterModel.create(i, defs[i], team, i, i * 7)
			shelf.add_child(m)
			m.position = Vector3(x, -0.6, 0)
			m.set_glow(0.5)
			x += 1.0
	for i in defs.size():
		var hand := ViewModel.new()
		camera.add_child(hand)
		var mine := MyGear.outfit(defs, i)
		hand.set_weapon(i, mine, mine.primary, my_team(), my_look(), MySights.of(mine.primary.model), MyCosmetics.all())
		hand.fire(1.0, 0.5)
		hand.update(0.001, state, mine.primary, Vector2.ZERO)
		hand.position.x = -0.3 + i * 0.15
		hand.reparent(shelf)
	for in_hand: bool in [true, false]:
		var rag := ViewModel.burning_rag(in_hand)
		shelf.add_child(rag)
		rag.position = Vector3(0, 0.5, 0)
	var stand := Node3D.new()
	shelf.add_child(stand)
	Things.add(stand, "claymore", Things.material(Color.BLUE))
	Things.add(stand, "claymore", MineViews._see_through(Color(1, 1, 1, 0.4)))
	Things.add(stand, "claymore_light", MineViews._glowing(Color(1, 1, 1, 0.9)))
	var car := CarView.create(0)
	shelf.add_child(car)
	var tag := RemotePlayer.new()
	shelf.add_child(tag)
	tag.setup(0, defs)
	tag.visible = true
	tag.set_info("Name", 0, true)
	props.warm_up(shelf.global_position + Vector3(1.5, 1.0, 0))
	var calm := 0
	var began := Time.get_ticks_msec()
	for frame in 90:
		effects.show_everything(shelf.global_position + Vector3(0, 1.0, 0), Vector3(0, 0, 2))
		var t := Time.get_ticks_msec()
		await get_tree().process_frame
		calm = calm + 1 if Time.get_ticks_msec() - t < 60 else 0
		if (frame > 8 and calm >= 4) or Time.get_ticks_msec() - began > 6000:
			break
	effects.clear()
	shelf.queue_free()
	camera.transform = before
	warming_up = false


# --- Requests to the server --------------------------------------------------------------


## Picks a class and goes in. During a match it takes effect at home, or with the next respawn.
func deploy(index: int) -> void:
	index = Progress.class_or_first(defs, index)
	send_look() # with the guns that go with it
	next_class = index
	deployed = true
	var b := Wire.message(Protocol.C.DEPLOY)
	b.put_u8(index)
	b.put_u8(spawn_pick)
	_send(GameConst.CH_CONTROL, b)


## A house where a team starts, as people see it on the map.
class SpawnHome:
	var which := 0 ## the number the server knows it by, from 1
	var at := Vector3.ZERO
	var letter := ""
	var title := ""


## Whoever changes the team starts with a spawn that the server picks.
func check_spawn_pick() -> void:
	if _spawn_team != my_team():
		_spawn_team = my_team()
		spawn_pick = 0


## From north to south, so A is always at the top of the map.
func spawns_of(team: int) -> Array[SpawnHome]:
	if _spawn_homes.is_empty() and map != null:
		for t in 2:
			var list: Array[SpawnHome] = []
			var homes := map.get_homes(t)
			for i in homes.size():
				var h := SpawnHome.new()
				h.which = i + 1
				for spot: Transform3D in homes[i]:
					h.at += spot.origin / homes[i].size()
				list.append(h)
			list.sort_custom(func(a: SpawnHome, b: SpawnHome) -> bool: return a.at.z < b.at.z)
			for i in list.size():
				list[i].letter = String.chr(65 + i)
				list[i].title = "%s - %s" % [list[i].letter, ["North", "Middle", "South"][i]] if list.size() == 3 else list[i].letter
			_spawn_homes.append(list)
	return _spawn_homes[team] if team < _spawn_homes.size() else [] as Array[SpawnHome]


## The spawn radar: an enemy this close to where we start shows on our maps, so nobody can lie in wait there.
func near_our_spawn(at: Vector3) -> bool:
	if _radar == 0.0:
		var plan := MapPlan.of(map_path)
		_radar = plan.area.size.x * GameConst.SPAWN_RADAR if plan != null else -1.0
	for h in spawns_of(my_team()):
		if Vector2(h.at.x - at.x, h.at.z - at.z).length() < _radar:
			return true
	return false


## The server waits with our respawn for as long as the class screen is open.
func say_choosing(on: bool) -> void:
	if on == _choosing or status != Status.PLAYING:
		return
	_choosing = on
	var b := Wire.message(Protocol.C.CHOOSING)
	b.put_u8(1 if on else 0)
	_send(GameConst.CH_CONTROL, b)


func choose_team(team: int) -> void:
	var b := Wire.message(Protocol.C.CHOOSE_TEAM)
	b.put_u8(team)
	_send(GameConst.CH_CONTROL, b)


func ask_respawn() -> void:
	_send(GameConst.CH_CONTROL, Wire.message(Protocol.C.RESPAWN))


func let_in(address: String) -> void:
	var b := Wire.message(Protocol.C.LET_IN)
	Wire.put_text(b, address)
	_send(GameConst.CH_CONTROL, b)


func restart_match() -> void:
	_send(GameConst.CH_CONTROL, Wire.message(Protocol.C.RESTART))


func close_server() -> void:
	_send(GameConst.CH_CONTROL, Wire.message(Protocol.C.CLOSE_SERVER))
	if _host != null:
		_host.flush()


# --- Messages from the server ---------------------------------------------------------------


func _on_message(data: PackedByteArray) -> void:
	var b := Wire.reader(data)
	match b.get_u8():
		Protocol.S.WELCOME: _on_welcome(b)
		Protocol.S.PLACE: _on_place(b)
		Protocol.S.BALLOT: _on_ballot(b)
		Protocol.S.MARK: _on_squad_mark(b)
		Protocol.S.REJECT: _close(Wire.get_text(b))
		Protocol.S.BYE: _close(Wire.get_text(b))
		Protocol.S.ROSTER: _on_roster(b)
		Protocol.S.MATCH: _on_match(b)
		Protocol.S.SNAPSHOT: _on_snapshot(b)
		Protocol.S.DEATH: _on_death(b)
		Protocol.S.HIT: _on_hit(b)
		Protocol.S.HURT: _on_hurt(b)
		Protocol.S.HEAL:
			healed.emit(b.get_u16())
			Sfx.play("heal")
		Protocol.S.BLAST: _on_blast(b)
		Protocol.S.DOOR: _on_door(b)
		Protocol.S.DECOY: _on_decoy(b)
		Protocol.S.DECOY_END: _on_decoy_end(b)
		Protocol.S.SLAM: _on_slam(b)
		Protocol.S.PACK: _on_pack(b)
		Protocol.S.PANE: panes.on_hit(b)
		Protocol.S.PANES: panes.on_all(b)
		Protocol.S.PROP: props.on_hit(b)
		Protocol.S.PROPS: props.on_all(b)
		Protocol.S.GRENADE: _on_grenade(b)
		Protocol.S.MINE: _on_mine(b)
		Protocol.S.MINE_NEWS:
			var id := b.get_u16()
			if b.get_u8() == 1:
				mines.click(id)
			else:
				mines.gone(id)
		Protocol.S.FIRE: fires.on_fire(b)
		Protocol.S.VEHICLES: vehicle_views.on_message(b)
		Protocol.S.DAZE:
			dazed = maxf(dazed, clampf(b.get_u16() * GameConst.DT, 0.0, 12.0))
			_shake = 1.0
		Protocol.S.ASSIST: _on_assist(b.get_u8())
		Protocol.S.CHAT: _on_chat(b)
		Protocol.S.VOICE:
			var who := b.get_u8()
			var number := b.get_u16()
			voice.hear(who, number, data.slice(4))
		Protocol.S.DROP: _on_drop(b)
		Protocol.S.DROP_TAKEN: _on_drop_taken(b.get_u16())
		Protocol.S.SPECIAL:
			var who := b.get_u8()
			if log != null:
				log.special(who, b.get_u8())
		Protocol.S.CARDS: _on_cards(b)
		Protocol.S.HEIRS:
			heirs.clear()
			for i in b.get_u8():
				heirs.append(b.get_u8())
		Protocol.S.BATON:
			baton = data.slice(1)
		Protocol.S.MOVE:
			var step := b.get_u8()
			var heir := b.get_u8()
			var next_gen := b.get_u8()
			if b.get_available_bytes() > 0:
				baton = data.slice(4)
			if step < Protocol.Move.size() and status == Status.PLAYING:
				moving.emit(step as Protocol.Move, heir, next_gen)
		Protocol.S.HOST_INFO:
			host_state = b.get_u8()
			host_varies = b.get_u8() == 1
			host_port = b.get_u16()
			Wire.get_text(b) # an address, only shown up to 0.9.94
			host_code = Wire.get_text(b)
			host_reached = b.get_u8()
			host_info_changed.emit()


func _on_welcome(b: StreamPeerBuffer) -> void:
	NetLog.add("In the match")
	my_id = b.get_u8()
	b.get_u32()
	is_host = b.get_u8() == 1
	server_name = Wire.get_text(b)
	game_id = Wire.get_text(b)
	can_move = b.get_u8() == 1
	game_code = Wire.get_text(b)
	gen = b.get_u8()
	deployed = b.get_u8() == 1
	next_class = mini(b.get_u8(), defs.size() - 1)
	bot_skill = b.get_u8()
	var size := b.get_u32()
	var usual := ClassDef.numbers_code(defs)
	if size <= b.get_available_bytes():
		ClassDef.apply_numbers(defs, b.get_data(size)[1])
	_numbers = ClassDef.numbers_code(defs)
	_own_numbers = _numbers != usual
	status = Status.PLAYING
	got_in = true
	last_snapshot_at = ViewClock.now()
	_quiet = 0
	if can_move and neighbors == null:
		neighbors = Neighbors.new()
		neighbors.me.id = my_id
		add_child(neighbors)
		neighbors.changed.connect(_send_card)
		neighbors.start(_stun_override())
	joined.emit()


func _on_roster(b: StreamPeerBuffer) -> void:
	var seen := {}
	for i in b.get_u8():
		var e := Entry.new()
		e.id = b.get_u8()
		var flags := b.get_u8()
		e.is_bot = (flags & 1) != 0
		e.is_host = (flags & 2) != 0
		e.alive = (flags & 4) != 0
		e.deployed = (flags & 8) != 0
		e.team = b.get_u8() & 1
		e.class_index = mini(b.get_u8(), defs.size() - 1)
		e.look = b.get_u8() % GameConst.LOOKS
		e.number = b.get_u8()
		e.sights = Sights.read(b)
		e.worn = Cosmetics.read(b)
		e.kills = b.get_u16()
		e.deaths = b.get_u16()
		e.assists = b.get_u16()
		e.damage = b.get_u32()
		e.ping = b.get_u16()
		e.name = Wire.get_text(b)
		if not e.is_bot:
			e.stat_code = PlayerCode.clean(Wire.get_text(b))
			e.played = b.get_u32()
			e.squad = b.get_u8()
		roster[e.id] = e
		seen[e.id] = true
	for id: int in roster.keys():
		if not seen.has(id):
			roster.erase(id)
			if remotes.has(id) and not _decoys.has(id):
				remotes[id].queue_free()
				remotes.erase(id)
	_log_people()
	_count_mine()
	_take_side()
	for e: Entry in roster.values():
		if e.id != my_id:
			_remote(e.id).set_look(e.look, e.number, e.sights, e.worn)
			_remote(e.id).set_info(e.name, e.team, e.team == my_team())
			_remote(e.id).set_mate(is_mate(e))
	if alive:
		_show_gun()
	roster_changed.emit()


## Puts the right gun with the right sight into our own hands, or the grenade.
func _show_gun(slot := state.slot) -> void:
	if alive:
		var g := kit.weapon(slot)
		view_model.set_weapon(class_index, kit, g, my_team(), my_look(), MySights.of(g.model), MyCosmetics.all())
		if state.holding:
			view_model.set_thing(kit.grenade.model)
		elif view_model.swims:
			view_model.set_thing("fists")


## Our own team is always the blue one on this screen, and the others are red.
func _take_side() -> void:
	if not roster.has(my_id) or my_team() == GameConst.my_side:
		return
	GameConst.my_side = my_team()
	for r: RemotePlayer in remotes.values():
		r.recolor()
	view_model.forget()
	_my_body_key = []
	if _my_car != null:
		_my_car.queue_free()
		_my_car = null
	_show_sides()
	match_changed.emit()


func _show_sides() -> void:
	if map == null:
		return
	for n in map.get_children():
		if n is MapLook:
			(n as MapLook).swap_houses(GameConst.my_side != GameConst.TEAM_BLUE)


func _remote(id: int) -> RemotePlayer:
	if not remotes.has(id):
		var r := RemotePlayer.new()
		r.case_out.connect(_case_out)
		r.world = world
		add_child(r)
		r.setup(id, defs)
		if roster.has(id):
			r.team = roster[id].team
			r.look = roster[id].look
			r.number = roster[id].number
			r.sights = roster[id].sights
			r.worn = roster[id].worn
			r.set_info(roster[id].name, roster[id].team, roster[id].team == my_team())
		elif _decoys.has(id) and roster.has(_decoys[id]):
			var owner := roster[_decoys[id]]
			r.team = owner.team
			r.look = owner.look
			r.number = owner.number
			r.sights = owner.sights
			r.worn = owner.worn
			r.set_info(owner.name + "'s decoy" if owner.team == my_team() else owner.name, owner.team, owner.team == my_team(), true)
		remotes[id] = r
	return remotes[id]


## Somebody from our own squad.
class SquadMark:
	var at := Vector3.ZERO
	var until := 0.0 ## see ViewClock

	func strength() -> float:
		return clampf(until - ViewClock.now(), 0.0, 1.0)


## Shows the squad the spot we're looking at.
func mark_for_squad() -> void:
	var from := camera.global_position
	if not world.ray_sight(from, from - camera.global_basis.z * 400.0, seq + tick_offset):
		return # the sky
	_send_mark(world.ray_pos)


## The same with a click on the big map: on the ground there, or on the roof.
func mark_on_map(at: Vector3) -> void:
	var ground := world.ray_floor(Vector3(at.x, 30.0, at.z), Vector3(at.x, -4.0, at.z))
	_send_mark(world.ray_pos if ground else at)


func _send_mark(at: Vector3) -> void:
	var b := Wire.message(Protocol.C.MARK)
	Wire.put_place(b, at)
	_send(GameConst.CH_CONTROL, b)


func _on_squad_mark(b: StreamPeerBuffer) -> void:
	var m := SquadMark.new()
	var id := b.get_u8()
	m.at = Wire.get_place(b)
	m.until = ViewClock.now() + GameConst.MARK_SECONDS
	squad_marks[id] = m
	Sfx.play("pickup", -9.0, 1.5)


func is_mate(e: Entry) -> bool:
	return e.squad != 0 and e.id != my_id and roster.has(my_id) and roster[my_id].squad == e.squad


func my_look() -> int:
	return roster[my_id].look if roster.has(my_id) else 0


func my_number() -> int:
	return roster[my_id].number if roster.has(my_id) else Protocol.NO_NUMBER


## The shirt number from the settings.
static func wanted_number() -> int:
	return clampi(int(Settings.num("number")), 0, 99)


## Tells everyone about our face, skin color, shirt number and what is on our guns. The host also
## learns which guns we want from our next life on.
func send_look() -> void:
	var b := Wire.message(Protocol.C.LOOK)
	b.put_u8(int(Settings.num("look")))
	b.put_u8(wanted_number())
	Sights.write(b, MySights.all())
	Cosmetics.write(b, MyCosmetics.all())
	MyGear.all(defs).write(b)
	_send(GameConst.CH_CONTROL, b)
	_show_gun() # our own gun changes right away


func my_team() -> int:
	return roster[my_id].team if roster.has(my_id) else 0


func _on_match(b: StreamPeerBuffer) -> void:
	var before := phase
	phase = b.get_u8() as Protocol.Phase
	scores = [b.get_u16(), b.get_u16()]
	phase_end_tick = b.get_u32()
	winner = b.get_8()
	score_limit = b.get_u16()
	var number := b.get_u16()
	if number != match_no:
		for id: int in _drops.keys():
			_drop_gone(id)
		grenades.forget()
		mines.forget()
		fires.forget()
		effects.clear_all_marks()
	match_no = number
	match_began = b.get_u32()
	match_waiting = b.get_u8()
	if phase == Protocol.Phase.PLAYING and not ballot.is_empty():
		ballot.clear()
		my_vote = -1
		ballot_changed.emit()
	_log_match()
	_tally_match()
	if phase == Protocol.Phase.ENDED and before == Protocol.Phase.PLAYING:
		Sfx.play("win" if winner == my_team() else "lose")
	match_changed.emit()


func _on_ballot(b: StreamPeerBuffer) -> void:
	ballot.clear()
	for i in b.get_u8():
		var c := Choice.new()
		c.map = MapList.of(Wire.get_text(b))
		c.votes = b.get_u8()
		c.seats = b.get_u8()
		c.fits = b.get_u8() == 1
		ballot.append(c)
	if my_vote >= ballot.size() or (my_vote >= 0 and not ballot[my_vote].fits):
		my_vote = -1
	ballot_changed.emit()


## There's something to choose from.
func can_vote() -> bool:
	return status == Status.PLAYING and phase == Protocol.Phase.ENDED and ballot.size() > 1


func vote(i: int) -> void:
	if not can_vote() or i < 0 or i >= ballot.size() or not ballot[i].fits or i == my_vote:
		return
	my_vote = i
	var b := Wire.message(Protocol.C.VOTE)
	b.put_u8(i)
	_send(GameConst.CH_CONTROL, b)
	ballot_changed.emit()


# --- What the match pays -------------------------------------------------------------------


## Every match gets a tally of its own. The host sends the final numbers right before it says that the
## match is over, so that's the moment to be paid.
func _tally_match() -> void:
	var key := "%s-%d" % [game_id, match_no]
	if tally != null and tally.key != key:
		_close_tally(MatchTally.End.CUT_OFF) # the host started again in the middle of it
	if tally == null:
		tally = MatchTally.new(key, score_limit == 0 and phase_end_tick == 0)
	if phase == Protocol.Phase.ENDED and tally.report == null and roster.has(my_id):
		_count_mine()
		if roster[my_id].played > 0 or tally.total().played > 0.0:
			paid.emit(tally.settle(MatchTally.End.OVER, winner))


func _count_mine() -> void:
	if tally == null or tally.report != null or not roster.has(my_id):
		return
	var e := roster[my_id]
	tally.saw(e.kills, e.assists, e.damage, e.played, e.team, defs[e.class_index].body)
	if tally.block_is_full():
		paid.emit(Progress.settle(tally.key, tally.total(), tally.shares()))


func _close_tally(how: MatchTally.End) -> void:
	if tally != null and tally.report == null and tally.total().played > 0.0:
		tally.settle(how)
	tally = null


# --- The logbook -------------------------------------------------------------------------


## Every match gets its own page. It starts when we come in or when the next match begins.
func _log_match() -> void:
	if log != null and log.match_no != match_no:
		_save_log(match_began) # over, or the host started again in the middle of it
		log = null
	if log == null and phase == Protocol.Phase.PLAYING:
		log = MatchLog.new()
		log.key = "%s-%d" % [game_id, match_no]
		log.match_no = match_no
		log.map_path = map_path
		log.map_check = _map_check
		log.plan = MapPlan.of(map_path)
		log.began = match_began
		log.goal = score_limit
		log.mode = mode
		log.bot_skill = bot_skill
		log.numbers = _numbers
		log.own_numbers = _own_numbers
		for d in defs:
			log.class_names.append(d.display_name)
		_log_saved_at = Time.get_ticks_msec()
		_log_people()
	elif log != null and phase == Protocol.Phase.ENDED and not log.over:
		log.finish(winner)
		_log_due = Time.get_ticks_msec() + 1500


func _log_people() -> void:
	if log == null:
		return
	for e: Entry in roster.values():
		log.player(e.id, e.stat_code, e.is_bot, e.team)
	log.only(roster.keys())


func _save_log(until := 0x7FFFFFFF) -> void:
	_log_due = 0
	_log_saved_at = Time.get_ticks_msec()
	if log != null and log.seconds() >= LogBook.SHORTEST:
		LogBook.save(log, until)


## The match clock as this screen shows it.
func seconds_left() -> int:
	if phase_end_tick == 0 or _last_snapshot < 0:
		return -1
	return maxi(0, ceili((phase_end_tick - _last_snapshot) * GameConst.DT))


func respawn_seconds() -> float:
	return maxf(0.0, (respawn_tick - _last_snapshot) * GameConst.DT)


func _on_snapshot(b: StreamPeerBuffer) -> void:
	var tick := b.get_u32()
	if tick <= _last_snapshot or status != Status.PLAYING:
		return
	_count_loss(tick)
	_quiet = 0
	_last_snapshot = tick
	last_snapshot_at = ViewClock.now()
	stat_snapshots += 1
	clock.on_snapshot(tick)

	var ack := b.get_u32()
	var echo := b.get_u16()
	var held := b.get_u8()
	server_queue = b.get_u8()
	if ack > 0:
		var rtt := float(((Time.get_ticks_msec() & 0xFFFF) - echo) & 0xFFFF) - held
		if rtt >= 0.0 and rtt < 5000.0:
			ping_ms = rtt if ping_ms == 0.0 else lerpf(ping_ms, rtt, 0.1)
	var flags := b.get_u8()
	var now_alive := (flags & 1) != 0
	is_protected = (flags & 2) != 0
	is_burning = (flags & 4) != 0
	is_marked = (flags & 8) != 0
	var spawns := b.get_u8()
	var code := b.get_u16()
	var cls := mini(Gear.class_of(code), defs.size() - 1)
	next_class = mini(b.get_u8(), defs.size() - 1)
	health = b.get_u16()
	var spawn_yaw := b.get_u16() * TAU / 65536.0
	respawn_tick = b.get_u32()
	if now_alive:
		_server_state.read(b)
	_ack = ack
	tick_offset = tick - ack
	var fresh := now_alive and (not alive or spawns != spawn_count)
	if fresh:
		spawn_count = spawns
		class_index = cls
		kit = Gear.unpack(code, defs)
	if log != null:
		if now_alive:
			log.saw(tick, my_id, spawns, cls, _server_state.pos, _server_state.on_ground, Gear.guns_of(code))
		else:
			log.saw_dead(tick, my_id)
	if now_alive:
		_reconcile(ack, fresh)
	if fresh:
		_on_spawn(spawn_yaw)
	elif not now_alive and alive:
		_on_my_death(0, 0, 0)

	for i in b.get_u8():
		var id := b.get_u8()
		var f := b.get_u16()
		if f != 0:
			f |= b.get_u8() << Protocol.F_MORE_SHIFT
		if not (f & Protocol.F_ALIVE):
			if log != null:
				log.saw_dead(tick, id)
			if remotes.has(id):
				remotes[id].push_dead()
			continue
		var smp := RemotePlayer.Sample.new()
		var r_spawn := b.get_u8()
		var r_class := b.get_u16()
		smp.tick = tick
		smp.flags = f
		smp.crouch = GameConst.crouch_amount((f >> Protocol.F_CROUCH_SHIFT) & Protocol.F_CROUCH_BITS)
		smp.pos = Wire.get_place(b)
		smp.vel = Wire.get_vel(b)
		smp.yaw = b.get_u16() * TAU / 65536.0
		smp.pitch = b.get_8() * (PI * 0.5) / 127.0
		var hp := b.get_u8()
		if f & Protocol.F_CAR:
			smp.car = Wire.get_place(b)
			smp.car_yaw = b.get_u16() * TAU / 65536.0
		if Gear.class_of(r_class) < defs.size() and (roster.has(id) or _decoys.has(id)):
			_remote(id).push(smp, r_spawn, r_class, hp)
			if log != null:
				log.saw(tick, id, r_spawn, Gear.class_of(r_class), smp.pos, (f & Protocol.F_GROUND) != 0, Gear.guns_of(r_class))

	for i in b.get_u8():
		var shot := Shot.new()
		shot.tick = tick
		shot.shooter = b.get_u8()
		var which := b.get_u16()
		shot.class_index = Gear.class_of(which)
		shot.gun = Gear.unpack(which, defs).weapon(Gear.slot_of(which))
		shot.eye = Wire.get_place(b)
		shot.yaw = b.get_u16() * TAU / 65536.0
		shot.pitch = b.get_16() * (PI * 0.5) / 32767.0
		shot.shot_id = b.get_u32()
		shot.spread = b.get_u8() / 10.0
		if shot.class_index < defs.size():
			_shots.append(shot)


func _count_loss(tick: int) -> void:
	if _last_snapshot < 0:
		return
	var missed := (tick - _last_snapshot) / GameConst.SNAPSHOT_EVERY - 1
	_loss_window += missed + 1
	_loss_missed += missed
	stat_missed += missed
	if _loss_window >= 150:
		loss_percent = 100.0 * _loss_missed / _loss_window
		_loss_window = 0
		_loss_missed = 0


# --- Prediction --------------------------------------------------------------------------


## Compares what the server says happened with what we guessed, and replays our newer
## inputs on top of the server's answer if the guess was off.
func _reconcile(ack: int, force: bool) -> void:
	var known := ack > 0 and seq - ack < RING - 2 and _cmds[ack & MASK].seq == ack
	if not force and known and _states[ack & MASK].matches(_server_state):
		return
	var before := state.pos
	if not force:
		stat_corrections += 1
		if known:
			stat_last_fix = _states[ack & MASK].difference(_server_state)
			stat_correction_size = maxf(stat_correction_size, _states[ack & MASK].pos.distance_to(_server_state.pos))
	state.copy_from(_server_state)
	if known:
		_states[ack & MASK].copy_from(_server_state)
	var d := kit
	var from := maxi(ack + 1, seq - RING + 2)
	for s in range(from, seq + 1):
		var i := s & MASK
		if _cmds[i].seq != s:
			continue
		Sim.step(state, _cmds[i], d, world, s + tick_offset, _scratch)
		_states[i].copy_from(state)
		stat_replayed += 1
	if force:
		_smooth = Vector3.ZERO
		_step_smooth = 0.0
		_prev_pos = state.pos
		return
	var shift := state.pos - before
	_prev_pos += shift
	_smooth -= shift
	if _smooth.length() > 2.5:
		_smooth = Vector3.ZERO


func _physics_process(_dt: float) -> void:
	_poll()
	if status == Status.CONNECTING or status == Status.GREETING:
		_connect_step()
		return
	if status == Status.PLAYING:
		_watch_host()
	if status != Status.PLAYING or _last_snapshot < 0:
		return
	seq += 1
	var i := seq & MASK
	var c := _cmds[i]
	_fill_cmd(c)
	_prev_pos = state.pos
	_my_car_before = state.car_pos
	_my_car_yaw_before = state.car_yaw
	var d := kit
	var tick := seq + tick_offset
	if alive:
		var was_grounded := state.on_ground
		var y := state.pos.y
		Sim.step(state, c, d, world, tick, _ev)
		if was_grounded and state.on_ground and absf(state.pos.y - y) > 0.12:
			_step_smooth = clampf(_step_smooth + y - state.pos.y, -0.6, 0.6)
			_prev_pos.y += state.pos.y - y
		_react(c, d)
	grenades.step_mine(tick) # they keep flying when we die
	_states[i].copy_from(state)
	_send_input()


func _fill_cmd(c: PlayerCmd) -> void:
	c.seq = seq
	c.move_x = 0
	c.move_y = 0
	c.buttons = 0
	c.set_view_tick(view_now())
	if input_override.is_valid():
		input_override.call(self, c)
	elif controls_on and not typing:
		var move := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
		c.move_x = clampi(roundi(move.x * 127.0), -127, 127)
		c.move_y = clampi(roundi(move.y * 127.0), -127, 127)
		for pair: Array in [["jump", PlayerCmd.JUMP], ["fire", PlayerCmd.FIRE], ["ability", PlayerCmd.ABILITY], ["reload", PlayerCmd.RELOAD]]:
			# "just pressed" catches clicks shorter than one tick.
			if Input.is_action_pressed(pair[0]) or Input.is_action_just_pressed(pair[0]):
				c.buttons |= pair[1]
		_held_buttons(c, move)
		_grenade_button(c)
		_quick_step(c)
		if _put_away and state.holding and not state.picked:
			c.buttons |= PlayerCmd.GRENADE
	_put_away = false
	if state.used_up and _want == GameConst.Slot.GRENADE: # that one is gone, so the next one takes another press
		_want = state.slot
	c.buttons |= PlayerCmd.slot(_want)
	var aim := _aim_angles()
	c.set_look(aim.x, aim.y)


func _quick_melee() -> void:
	if _quick_back >= 0 or state.car_on or state.charging:
		return
	if state.melee_cd > kit.melee.draw_ticks(): # the last swing isn't over yet
		return
	_quick_back = state.slot
	_quick_hit = false
	_quick_ticks = 0
	_quick_after = 0
	_want = GameConst.Slot.MELEE


func _quick_step(c: PlayerCmd) -> void:
	if _quick_back < 0:
		return
	_quick_ticks += 1
	var out := state.slot == GameConst.Slot.MELEE and not state.holding and state.throw_t == 0
	if _quick_hit and out and state.melee_cd == 0 and _quick_after == 0:
		_quick_hit = false # it didn't take, so click again
	if not _quick_hit:
		if out and state.draw_t <= 1 and state.melee_cd <= 1:
			c.buttons |= PlayerCmd.FIRE
			_quick_hit = true
	elif state.swing_t == 0:
		_quick_after += 1
	if _quick_after >= QUICK_FOLLOW or _quick_ticks >= QUICK_GIVE_UP:
		# Somebody who had the melee weapon out already keeps it.
		_want = _quick_back
		_quick_back = -1


## On the keyboard that key is the quick throw, and there's another one that takes the grenade out. A controller has
## no button left for that: a tap is the quick throw, and holding it takes the grenade out and pulls it back.
func _grenade_button(c: PlayerCmd) -> void:
	var down := Input.is_action_pressed("grenade")
	var hit := Input.is_action_just_pressed("grenade")
	if not InputSetup.using_pad or kit.grenade.kind == GrenadeDef.Kind.CLAYMORE: # that one has nothing to pull back
		_nade_key = -1.0
		if down or hit:
			c.buttons |= PlayerCmd.GRENADE
		return
	if hit:
		_nade_key = 0.0 if not state.holding else TAP # it's in the hand already
	if _nade_key < 0.0:
		return
	if down:
		if _nade_key < TAP and _nade_key + GameConst.DT >= TAP:
			_want = GameConst.Slot.GRENADE
		_nade_key = minf(_nade_key + GameConst.DT, TAP)
		if _nade_key >= TAP and state.holding:
			c.buttons |= PlayerCmd.FIRE
	else:
		if _nade_key < TAP:
			c.buttons |= PlayerCmd.GRENADE
		_nade_key = -1.0


func _send_input() -> void:
	var b := Wire.message(Protocol.C.INPUT)
	b.put_u32(seq)
	b.put_u16(Time.get_ticks_msec() & 0xFFFF)
	var n := mini(GameConst.CMD_REDUNDANCY, seq)
	b.put_u8(n)
	for k in n:
		_cmds[(seq - n + 1 + k) & MASK].write(b)
	_send(GameConst.CH_INPUT, b, false)
	if _host != null:
		_host.flush()


## Sprint, crouch and aim can each work by holding or by pressing once.
func _held_buttons(c: PlayerCmd, move: Vector2) -> void:
	var sprint_hit := Input.is_action_just_pressed("sprint")
	var device := "pad_" if InputSetup.using_pad else ""
	if Settings.flag(device + "crouch_toggle"):
		if Input.is_action_just_pressed("crouch"):
			_crouch_on = not _crouch_on
			_sprint_on = false
		elif sprint_hit or Input.is_action_just_pressed("jump"):
			_crouch_on = false
	else:
		_crouch_on = Input.is_action_pressed("crouch")
	if Settings.flag(device + "sprint_toggle"):
		if sprint_hit:
			_sprint_on = not _sprint_on
		if move.y < 0.3 or Input.is_action_just_pressed("aim"):
			_sprint_on = false
	else:
		_sprint_on = Input.is_action_pressed("sprint")
	if Settings.flag(device + "aim_toggle"):
		if Input.is_action_just_pressed("aim"):
			_aim_on = not _aim_on
		if state.reload_t > 0 or state.draw_t > 0 or state.car_on or sprint_hit:
			_aim_on = false
	else:
		_aim_on = Input.is_action_pressed("aim") or Input.is_action_just_pressed("aim")
	if _crouch_on:
		c.buttons |= PlayerCmd.CROUCH
	if _sprint_on:
		c.buttons |= PlayerCmd.SPRINT
	if _aim_on:
		c.buttons |= PlayerCmd.AIM


## Where the shots go: the way we look, plus recoil.
func _aim_angles() -> Vector2:
	return Vector2(wrapf(yaw + _kick.x, -PI, PI), clampf(pitch + _kick.y, -1.55, 1.55))


## Picking up or putting down the RC car's controller changes what we look at.
func _switch_view() -> void:
	_driving = state.car_on
	_stop_kick()
	_aim_on = false
	if _driving:
		_body_look = Vector2(yaw, pitch)
		pitch = -0.22
		if _my_car == null:
			_my_car = CarView.create(my_team())
			add_child(_my_car)
		_my_car.visible = true
		_my_car.place(state.car_pos, state.car_yaw)
		_my_car_before = state.car_pos
		_my_car_yaw_before = state.car_yaw
	else:
		yaw = _body_look.x
		pitch = _body_look.y
		if _my_car != null:
			_my_car.visible = false
			_my_car.silence()


## Bob's charge on our own screen: feel the hit right away.
func _predict_slams(d: ClassDef, c: PlayerCmd) -> void:
	var ahead := Movement.charge_ahead(state)
	for r: RemotePlayer in remotes.values():
		if r.team == my_team() or not r.shown or _slammed.has(r.id):
			continue
		var gap := r.pos_at(c.view_tick()) - state.pos
		if absf(gap.y) > 1.5:
			continue
		gap.y = 0.0
		if gap.length() < d.body_radius + r.kit.body_radius + 0.4 and (gap.length() < 0.3 or gap.normalized().dot(ahead) > -0.1):
			_slammed[r.id] = true
			_show_slam(r.shown_pos + Vector3(0, 1.1, 0), true)


func _show_slam(spot: Vector3, mine: bool) -> void:
	effects.slam(spot)
	Sfx.play_at("slam", spot, 3.0, 1.0, 0.06)
	if mine:
		_shake = minf(_shake + 0.5, 1.0)


# --- Cars, doors and decoys ------------------------------------------------------------------

## The server will tell us about this one too, a moment later.
func _showed_boom() -> void:
	_booms[seq] = true
	if _booms.size() > 20:
		_booms.erase(_booms.keys()[0])


func _show_explosion(pos: Vector3, radius: float) -> void:
	if pos.y < world.water_at(pos) - 0.2:
		water.burst(pos, radius)
	else:
		effects.explosion(pos, radius)
		Sfx.play_at("explosion", pos, 5.0, 1.0, 0.08)
	var gap := camera.global_position.distance_to(pos)
	if gap < radius * 4.0:
		_shake = minf(_shake + 0.55 * (1.0 - gap / (radius * 4.0)), 1.0)


func _on_blast(b: StreamPeerBuffer) -> void:
	var owner := b.get_u8()
	var shot := b.get_u32()
	var kind := b.get_u8()
	var at := b.get_u32()
	var pos := Wire.get_vec3(b)
	var radius := b.get_float()
	if kind == Protocol.Bang.CAR_BROKE and water.is_wet(pos):
		if owner != my_id: # we saw it already
			water.splash(Vector3(pos.x, world.water_at(pos), pos.z), 0.45)
		return
	if kind == Protocol.Bang.CAR_BROKE:
		effects.fizzle(pos)
		Sfx.play_at("car_break", pos, 0.0, 1.0, 0.08)
		return
	if kind in [Protocol.Bang.CAR, Protocol.Bang.HELLFIRE]:
		# Our own: we already showed it, unless somebody else set it off.
		if owner == my_id and shot != 0 and _booms.has(shot):
			return
	elif kind == Protocol.Bang.CLAYMORE:
		mines.gone(shot)
	elif kind != Protocol.Bang.VEHICLE and grenades.blew_up(shot, pos): # (our own unconfirmed throws have 0 too)
		return
	# Bullets and rounds of others show a moment later, so what they do has to wait for them.
	var waits := (owner != my_id and kind in [Protocol.Bang.HELLFIRE, Protocol.Bang.SHELL, Protocol.Bang.BOTTLE]) or kind == Protocol.Bang.VEHICLE
	if waits and not (alive and pos.distance_to(state.pos) < radius + 0.5):
		_bangs.append([at, pos, radius, kind, owner])
	else:
		_show_bang(kind, pos, radius, owner)


func _show_bang(kind: int, pos: Vector3, radius: float, owner: int) -> void:
	match kind:
		Protocol.Bang.CONCUSSION:
			effects.concussion(pos, radius)
			Sfx.play_at("concussion", pos, 6.0, 1.0, 0.05)
			_shake = minf(_shake + 0.5 * clampf(1.6 - camera.global_position.distance_to(pos) / radius, 0.0, 1.0), 1.0)
		Protocol.Bang.PING:
			var color := GameConst.team_color(roster[owner].team) if roster.has(owner) else Color.WHITE
			effects.ping(pos, radius, color)
			if pos.y > 3.0 and world.ray_floor(Vector3(pos.x, 1.5, pos.z), Vector3(pos.x, -4.0, pos.z)): # from a roof it finds those below as well
				effects.ping(world.ray_pos + Vector3(0.0, 0.1, 0.0), radius, color)
			Sfx.play_at("ping", pos, 4.0, 1.0, 0.0)
		Protocol.Bang.BOTTLE when pos.y < world.water_at(pos) + 0.03: # out before it could burn
			water.splash(Vector3(pos.x, world.water_at(pos), pos.z), 0.35)
			Sfx.play_at("bottle", pos, -4.0, 1.0, 0.06)
		Protocol.Bang.BOTTLE:
			effects.bottle(pos)
			Sfx.play_at("bottle", pos, 2.0, 1.0, 0.06)
		Protocol.Bang.VEHICLE:
			effects.vehicle_explosion(pos, radius)
			Sfx.play_at("car_boom", pos, 9.0, 1.0, 0.04)
			var gap := camera.global_position.distance_to(pos)
			if gap < radius * 5.0:
				_shake = minf(_shake + 0.9 * (1.0 - gap / (radius * 5.0)), 1.0)
		_:
			_show_explosion(pos, radius)


## One of our own rounds, bottles or impact grenades hit something. The server says so too, a moment later.
func _on_burst_here(g: Grenade) -> void:
	var bang := Protocol.Bang.BOTTLE
	if g.kind == GrenadeDef.Kind.SHELL:
		bang = Protocol.Bang.SHELL
	elif g.kind == GrenadeDef.Kind.IMPACT:
		bang = Protocol.Bang.GRENADE
	_show_bang(bang, g.pos, g.def.radius, my_id)


func say_chat(text: String, team_only: bool) -> void:
	text = Wire.clean_text(text, Protocol.CHAT_LENGTH)
	if text == "":
		return
	var b := Wire.message(Protocol.C.CHAT)
	b.put_u8(1 if team_only else 0)
	Wire.put_text(b, text)
	_send(GameConst.CH_CONTROL, b)


func send_voice(number: int, data: PackedByteArray) -> void:
	var b := Wire.message(Protocol.C.VOICE)
	b.put_u16(number)
	b.put_data(data)
	_send(GameConst.CH_VOICE, b, false)


func want_voices(on: bool) -> void:
	var b := Wire.message(Protocol.C.VOICES)
	b.put_u8(1 if on else 0)
	_send(GameConst.CH_CONTROL, b)


func _on_chat(b: StreamPeerBuffer) -> void:
	var from := b.get_u8()
	var team_only := b.get_u8() == 1
	var text := Wire.clean_text(Wire.get_text(b), Protocol.CHAT_LENGTH)
	if roster.has(from) and text != "" and not voice.is_muted(from):
		chat.emit(roster[from].name, roster[from].team, team_only, text)


## A teammate finished somebody we had just hurt.
func _on_assist(victim: int) -> void:
	if roster.has(victim):
		Sfx.play("kill", -13.0, 1.25)
		assisted.emit(roster[victim].name)


func _on_grenade(b: StreamPeerBuffer) -> void:
	var g := Grenade.new()
	g.id = b.get_u16()
	g.owner = b.get_u8()
	var kind := b.get_u8()
	g.seq = b.get_u32()
	g.thrown_at = b.get_u32()
	g.fuse = b.get_u16()
	g.pos = Wire.get_vec3(b)
	g.before = g.pos
	g.vel = Wire.get_vec3(b).limit_length(80.0)
	if not roster.has(g.owner):
		return
	var fuse := g.fuse
	g.set_def(_thrown_def(kind))
	g.fuse = fuse
	g.team = roster[g.owner].team
	grenades.on_thrown(g, my_id, GameConst.team_color(g.team))
	if g.owner != my_id and remotes.has(g.owner) and kind != GrenadeDef.Kind.SHELL:
		remotes[g.owner].throw((g.thrown_at - view_now()) * GameConst.DT, g.def.model)


## The numbers of something that somebody threw or shot.
func _thrown_def(kind: int) -> GrenadeDef:
	for d in defs:
		if d.ability_throws != null and d.ability_throws.kind == kind:
			return d.ability_throws
		for w: WeaponDef in d.primaries + d.secondaries:
			if w.shell != null and w.shell.kind == kind:
				return w.shell
		for n in d.grenades:
			if n.kind == kind:
				return n
	return defs[0].grenades[0]


## Somebody put down a claymore.
func _on_mine(b: StreamPeerBuffer) -> void:
	var id := b.get_u16()
	var owner := b.get_u8()
	var team := b.get_u8() & 1
	var since := b.get_u32()
	var ticks := b.get_u16()
	var at := Wire.get_vec3(b)
	var q := Quaternion(b.get_float(), b.get_float(), b.get_float(), b.get_float())
	if q.is_finite() and absf(q.length() - 1.0) < 0.01:
		mines.on_placed(id, Transform3D(Basis(q.normalized()), at), team, since, ticks, _thrown_def(GrenadeDef.Kind.CLAYMORE).reach, owner == my_id)


func _on_door(b: StreamPeerBuffer) -> void:
	var id := b.get_u16()
	var what := b.get_u8()
	var tick := b.get_u32()
	doors.on_message(id, what & 31, -1.0 if (what & 128) else 1.0, tick, (what & 64) != 0, (what & 32) != 0)


func _on_decoy(b: StreamPeerBuffer) -> void:
	var id := b.get_u8()
	var owner := b.get_u8()
	_decoys[id] = owner
	if remotes.has(id):
		remotes[id].queue_free()
		remotes.erase(id)


func _on_decoy_end(b: StreamPeerBuffer) -> void:
	var id := b.get_u8()
	var pos := Wire.get_vec3(b)
	_decoys.erase(id)
	if remotes.has(id):
		var r := remotes[id]
		var at := r.shown_pos if r.shown else pos
		effects.shimmer(at, 1.7)
		Sfx.play_at("decoy_pop", at, 0.0)
		r.queue_free()
		remotes.erase(id)


func _on_slam(b: StreamPeerBuffer) -> void:
	var by := b.get_u8()
	var victim := b.get_u8()
	var spot := Wire.get_vec3(b)
	if by == my_id and _slammed.has(victim):
		return
	_show_slam(spot, by == my_id or victim == my_id)


## True while James looks through his scope or red dot during Hellfire, which shows body heat.
func infrared_on() -> bool:
	if not alive or state.ability_t <= 0 or kit.ability_type != ClassDef.Ability.HELLFIRE:
		return false
	return scoped() or not _infrared_glass().is_empty()


## The moment of the match that is on screen. Never far ahead of the host's last word: if the host's
## PC freezes for a while, everything waits here too, instead of being over already.
func view_now() -> float:
	return minf(clock.view_tick(), _last_snapshot + 12.0) if clock.ready else 0.0


## The part of the screen that is infrared with a red dot sight: only what is behind its glass.
## Empty with a scope, where everything is.
func _infrared_glass() -> PackedVector2Array:
	var g := kit.weapon(state.slot)
	if scoped() or not g.scope or state.car_on or state.aim_amount(g) < 0.55:
		return PackedVector2Array()
	return view_model.glass_on_screen()


## True while the full-screen scope picture should be up.
func scoped() -> bool:
	if not alive or state.car_on:
		return false
	var g := kit.weapon(state.slot)
	return g.scope and Sights.kind(g.model, MySights.of(g.model)) == Sights.Kind.SCOPE and state.aim_amount(g) > 0.9


## Horizontal field of view while aiming this gun. A gun set to 66 zooms the same amount
## no matter what field of view the player likes.
static func aim_view(g: WeaponDef, sight := MySights.of(g.model)) -> float:
	var zoom := tan(deg_to_rad(95.0) * 0.5) / tan(deg_to_rad(Sights.view(g, sight)) * 0.5)
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(Settings.num("fov")) * 0.5) / zoom))


## How badly the RC car's picture is disturbed: 0 near us, 1 when there is nothing left but snow.
## Steering always works.
func signal_lost() -> float:
	if not alive or not state.car_on:
		return 0.0
	return clampf((state.car_pos.distance_to(state.pos) - SIGNAL_CLEAR) / (SIGNAL_GONE - SIGNAL_CLEAR), 0.0, 1.0)


## The view from just behind the little car.
func _chase_car(_dt: float, jolt: Vector3) -> void:
	var at := _my_car.position + Vector3(0, 0.38, 0)
	var basis := Basis(Vector3.UP, yaw + jolt.y) * Basis(Vector3.RIGHT, clampf(pitch, -1.2, 0.35) + jolt.x)
	var spot := at + basis * Vector3(0, 0.28, 1.45)
	if world.ray_world(at, spot + (spot - at).normalized() * 0.15):
		spot = at + (world.ray_pos - at) * 0.86
	camera.position = spot
	camera.basis = basis


## Sounds, flashes and effects for what we just did, without waiting for the server.
func _react(c: PlayerCmd, d: ClassDef) -> void:
	var ev := _ev
	var g := d.weapon(state.slot)
	if ev.jumped:
		Sfx.play("jump", -12.0, 1.0, 0.05)
	if ev.landed > 6.0:
		view_model.land(ev.landed)
		Sfx.play("land", clampf(-16.0 + ev.landed, -12.0, -2.0), 1.0, 0.05)
	if ev.bounced > 0.0:
		view_model.land(ev.bounced)
		Sfx.play("boing", -3.0, clampf(1.25 - ev.bounced * 0.035, 0.8, 1.2), 0.04)
	if ev.switched:
		view_model.raise(g.draw_time)
		_aim_on = false
		if state.holding == _held:
			Sfx.play("switch", -10.0, 1.0, 0.03)
	if ev.reload_started:
		if g.model == "revolver":
			Sfx.play("cylinder_open", -6.0, 1.0, 0.03)
		elif g.one_at_a_time:
			Sfx.play("switch", -14.0, 1.1, 0.03)
		else:
			view_model.reload(g.reload_time)
			if WeaponModel.FOLDS.has(g.model):
				Sfx.play("break_open", -6.0, 1.0, 0.03)
			else:
				Sfx.play("reload", -7.0, 1.9 / maxf(g.reload_time, 0.3) if g.reload_time < 1.7 else 1.0)
	if state.reload_t > 0 and not g.one_at_a_time and WeaponModel.FOLDS.has(g.model):
		if WeaponModel.goes_in(state.reload_t, g.whole_ticks(state.loaded()), g.magazine - state.loaded()):
			Sfx.play("shell_in", -5.0, 0.85, 0.04)
	if ev.shell_in:
		Sfx.play("shell_in", -6.0, 1.0 if g.model != "revolver" else 1.4, 0.05)
	if ev.pumped:
		view_model.pump(g.close_ticks(true) * GameConst.DT)
		Sfx.play("pump", -5.0, 1.0, 0.03)
	if ev.reload_finished and g.model == "revolver":
		Sfx.play("cylinder_close", -5.0, 1.0, 0.03)
	elif ev.reload_finished and not g.one_at_a_time:
		if WeaponModel.FOLDS.has(g.model):
			Sfx.play("break_close", -5.0, 1.0, 0.03)
		else:
			Sfx.play("reload_done", -7.0)
	if ev.refilled:
		Sfx.play("shell_in", -5.0, 0.9)
	if ev.dry_fire:
		Sfx.play("dry", -10.0)
	if ev.ability_denied:
		denied.emit()
		Sfx.play("denied", -10.0)
	if ev.no_grenade:
		no_grenade.emit()
		Sfx.play("denied", -10.0)
	if ev.no_spot:
		no_spot.emit()
		Sfx.play("denied", -10.0)
	if ev.grenade_back:
		Sfx.play("grenade_back", -14.0)
	if state.holding != _held:
		_held = state.holding
		_aim_on = false
		_show_gun()
		view_model.raise(0.25 if _held else g.draw_time)
		Sfx.play("switch", -10.0, 1.15 if _held else 1.0, 0.03)
	elif ev.switched:
		_show_gun()
	if ev.mine_placed:
		mines.place_mine(ev.mine_at, my_team(), seq + tick_offset, d.grenade.fuse_ticks(), d.grenade.reach)
		view_model.raise(Loadout.PLACE_TICKS * GameConst.DT + 0.1)
		Sfx.play("mine_place", -4.0, 1.0, 0.04)
	if ev.pull_started:
		Sfx.play("grenade_pin", -11.0, 1.0, 0.04)
	if ev.throw_started and Loadout.from_hand(state):
		view_model.toss()
		if _my_body != null:
			_my_body.throw((Loadout.HAND_TICKS - Loadout.HAND_LEAVES) * GameConst.DT, d.grenade.model)
	elif ev.throw_started:
		var what := d.ability_throws if state.throws_special else d.grenade
		view_model.throw(Loadout.THROW_TICKS * GameConst.DT, what.model)
		Sfx.play("grenade_pin" if not state.throws_special else "ignite", -9.0 if not state.throws_special else -4.0, 1.0, 0.04)
		if _my_body != null:
			_my_body.throw((Loadout.THROW_TICKS - Loadout.THROW_LEAVES) * GameConst.DT, what.model)
	if ev.thrown:
		_throw_mine(c, d.ability_throws if state.throws_special else d.grenade, c.aim_dir())
		var hard := 1.0 if not Loadout.from_hand(state) else lerpf(0.0, 1.2, state.pulled())
		Sfx.play("throw", lerpf(-15.0, -7.0, hard), lerpf(0.85, 1.0, hard), 0.06)
	if ev.fired and g.kind == WeaponDef.Kind.SWING:
		view_model.fire(0.0, g.fire_interval)
		if _my_body != null:
			_my_body.fire()
		Sfx.play(_swing_sound(g, 0), -5.0, 1.0, 0.06)
	elif ev.fired:
		# The aim climbs a little with every shot, and wanders sideways in a long burst: first
		# one way, then back the other way. A gun keeps its habits, so you can learn them.
		var steady := lerpf(1.0, 0.72, GameConst.crouch_amount(state.crouch))
		_kick_goal.y += deg_to_rad(g.kick_up) * steady * randf_range(0.88, 1.12)
		_kick_goal.x += deg_to_rad(g.kick_side) * steady * (sin(_burst * 0.55 + 0.4) * 0.85 + randf_range(-0.4, 0.4))
		_burst += 1
		_since_shot = 0.0
		view_model.fire(g.kick_up, g.fire_interval)
		if view_model.visible and g.model not in WeaponModel.NO_SHELLS:
			if view_model.weapon.pump != null or view_model.weapon.bolt != null:
				_late_shell = minf(g.fire_interval * 0.4, 0.4)
			else:
				effects.shell(view_model.shell_position(), camera.global_basis.x, view_model.weapon.kind() == "shotgun")
		effects.flash(state.eye() - camera.global_basis.z * 0.7, Color(1.0, 0.78, 0.45), 1.3, 5.0, 0.05)
		Sfx.play("shot_" + g.model, -5.0, 1.0, 0.03)
		sounds.startle(camera.global_position)
		if g.kind == WeaponDef.Kind.LAUNCH:
			_throw_mine(c, g.shell, Ballistics.directions(c.yaw(), c.pitch(), Ballistics.shot_seed(my_id, seq), ev.spread, 1)[0])
		else:
			_draw_bullets(my_id, my_team(), state.eye(), c.yaw(), c.pitch(), Ballistics.shot_seed(my_id, seq), ev.spread, g, _my_muzzle(), c.view_tick())
	if ev.struck:
		_swing_here(c, g)
	if ev.slid:
		Sfx.play("slide", -12.0, 1.0, 0.08)
	if ev.charge_started:
		_slammed.clear()
		_shake = minf(_shake + 0.35, 1.0)
		Sfx.play("charge", -3.0)
	if state.charging:
		_predict_slams(d, c)
	if ev.charge_crashed:
		_shake = 1.0
		Sfx.play("crash", -2.0)
	if ev.decoy:
		effects.shimmer(state.pos, d.body_height)
		Sfx.play("decoy", -4.0)
	if ev.hellfire:
		Sfx.play("infrared", -8.0)
		Sfx.play("hellfire", -3.0)
	if ev.car_started:
		Sfx.play("car_down", -4.0)
	if ev.car_drowned:
		water.splash(Vector3(ev.car_at.x, world.water_at(ev.car_at), ev.car_at.z), 0.45)
	var swims := Movement.swims(state, world)
	_dry = 0 if swims else _dry + 1
	if swims != view_model.swims and (swims or _dry > 8):
		view_model.swims = swims
		_aim_on = false
		_show_gun()
		view_model.raise(0.35 if swims else maxf(state.draw_t * GameConst.DT, 0.2))
	if ev.car_bump > 2.5:
		Sfx.play_at("car_bump", state.car_pos, clampf(-20.0 + ev.car_bump * 2.0, -16.0, -2.0), 1.0, 0.15)
	if ev.car_boom:
		_showed_boom()
		_show_explosion(RcCar.middle(state.car_pos), d.ability_range)
	if state.car_on != _driving:
		_switch_view()


## Our own grenade or round flies on this screen without waiting for the server.
func _throw_mine(c: PlayerCmd, d: GrenadeDef, way: Vector3) -> void:
	var n := Grenade.throw(state, c, d, world, c.view_tick(), way)
	n.owner = my_id
	n.team = my_team()
	n.seq = seq
	grenades.throw_mine(n, GameConst.team_color(my_team()))


## What it sounds like to swing something (0), to hit somebody with it (1), and to hit something else (2).
static func _swing_sound(g: WeaponDef, what: int) -> String:
	return (SWINGS.get(g.model, SWINGS.bat) as Array)[what]


## A swing or a punch on our own screen: what it hits makes a sound right away.
func _swing_here(c: PlayerCmd, g: WeaponDef) -> void:
	var eye := state.eye()
	var look := Basis(Vector3.UP, c.yaw()) * Basis(Vector3.RIGHT, c.pitch())
	var view := c.view_tick()
	for turn: float in [0.0, 0.12, -0.12, 0.28, -0.28, 0.45, -0.45]:
		if absf(turn) > g.swing_width:
			continue
		for up: float in [0.0, -0.18]:
			var dir := look * (Basis(Vector3.UP, turn) * Vector3(0.0, sin(up), -cos(up)))
			for r: RemotePlayer in remotes.values():
				if r.team == my_team() or r.class_index < 0 or not r.has_position(view):
					continue
				var t := Ballistics.ray_player(eye, dir, r.pos_at(view), r.kit, r.crouch_at(view))
				if t < g.max_range and not world.ray(eye, eye + dir * maxf(t - 0.02, 0.01), view):
					effects.body_hit(eye + dir * t, dir, r.team)
					Sfx.play(_swing_sound(g, 1), -2.0, 1.0, 0.06)
					_shake = minf(_shake + clampf(g.damage * 0.006, 0.12, 0.5), 1.0)
					if not (r.shown_flags & Protocol.F_PROTECTED) and phase == Protocol.Phase.PLAYING:
						_early[seq] = true
						hit.emit(0, 0, Vector3.ZERO, true)
					return
	var ahead := look * Vector3.FORWARD
	if world.ray_through(eye, eye + ahead * g.max_range, view, [], true):
		var surface: int = MapSolids.Surface.GLASS as int if world.ray_pane != 0 else (Breakable.SURFACE[world.get_prop(world.ray_prop).def.stuff] if world.ray_prop != 0 else map.surface_at(world.ray_body, world.ray_part))
		var spot := world.ray_pos
		if world.ray_prop != 0 and world.get_prop(world.ray_prop).def.sheer:
			_hit_wires(spot, true)
			return
		effects.impact(spot, world.ray_normal, surface, false, true)
		if g.damage >= 80.0:
			_shake = minf(_shake + 0.35, 1.0)
		if world.ray_pane == 0:
			var own := surface != MapSolids.Surface.WOOD or g.model == "sledge"
			Sfx.play_at(_swing_sound(g, 2) if own else "hit_wood", spot, -4.0, 1.0, 0.1)


func _my_muzzle() -> Vector3:
	if view_model.visible:
		return view_model.muzzle_position()
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	return state.eye() + basis * Vector3(0.0, -0.06, -0.6)


func _draw_bullets(shooter: int, shooter_team: int, eye: Vector3, p_yaw: float, p_pitch: float, shot_id: int, spread: float, g: WeaponDef, muzzle: Vector3, view: float) -> void:
	var dirs := Ballistics.directions(p_yaw, p_pitch, shot_id, spread, g.pellets, g.pattern)
	var got_one := false
	var to_head := {} ## how many hit whom, and how many of those in the head
	var to_body := {}
	var many := g.pellets > 6
	var ricochet := false
	var glass := false
	var fire := false ## James's Hellfire
	if shooter == my_id:
		fire = Loadout.bullets_explode(state, kit)
		if Loadout.bullets_bend(state, kit):
			dirs[0] = _bend(eye, dirs[0], g, view)
	elif remotes.has(shooter):
		fire = g.scope and (remotes[shooter].shown_flags & Protocol.F_HELLFIRE) != 0
	var walks := func(o: SimWorld.Door) -> bool: return shooter == my_id and doors.is_open(o.id)
	world.viewer = -1 if shooter == my_id else 0
	for n in dirs.size():
		var dir := dirs[n]
		Piercing.trace(world, eye, dir, g.max_range, 0.0 if fire else g.pierce, view, walks)
		var solid := Piercing.stopped
		var stop := world.ray_pos
		var normal := world.ray_normal
		var door := world.ray_door
		var pane := world.ray_pane
		if door != 0 and world.get_door(door).glass:
			pane = -door
		var prop := world.ray_prop if solid else 0
		var key := pane if pane > 0 else (props.mark_key(prop) if prop != 0 else 0)
		var surface: int = MapSolids.Surface.GLASS as int if pane != 0 else ((Breakable.SURFACE[world.get_prop(prop).def.stuff] if prop != 0 else map.surface_at(world.ray_body, world.ray_part)) if solid else 0)
		var reach := eye.distance_to(stop)
		var who: RemotePlayer = null
		var car_spot := Vector3.INF
		var head := false
		for r: RemotePlayer in remotes.values():
			if r.id == shooter or r.team == shooter_team or r.class_index < 0 or not r.has_position(view):
				continue
			var t := Ballistics.ray_player(eye, dir, r.pos_at(view), r.kit, r.crouch_at(view))
			if t < reach:
				reach = t
				who = r
				head = Ballistics.hit_head
			if r.car_shown():
				t = Ballistics.ray_sphere(eye, dir, RcCar.middle(r.car_pos()), GameServer.CAR_HIT_RADIUS)
				if t < reach:
					reach = t
					who = null
					car_spot = eye + dir * t
		if shooter != my_id and shooter_team != my_team() and alive:
			reach = minf(reach, Ballistics.ray_player(eye, dir, state.pos, kit, GameConst.crouch_amount(state.crouch)))
		var end := eye + dir * reach
		for h in Piercing.holes: # what it went through on the way
			if h.at < reach and (not many or n % 3 == 0):
				_show_hole(h, dir, not many)
		if not many or n % 4 == 0:
			effects.tracer(muzzle, end, g.scope, many, fire)
		var plop := world.into_water(eye, end + Vector3(0.0, 0.12, 0.0)) # it hits the water first, and that's what everybody sees
		var wet := plop != Vector3.INF
		if wet and (not many or n % 3 == 0):
			water.plop(plop, -9.0 if not many else -14.0, 0.14 if not g.scope else 0.24)
		if fire and shooter == my_id and (solid or who != null or car_spot != Vector3.INF):
			_showed_boom()
			_show_explosion(end - dir * 0.08, kit.ability_range)
		if car_spot != Vector3.INF:
			effects.impact(car_spot, -dir, MapSolids.Surface.METAL, not many)
		elif who != null:
			if not many or n % 3 == 0:
				effects.body_hit(end, dir, who.team)
			if not (who.shown_flags & Protocol.F_PROTECTED):
				got_one = true
				to_body[who.id] = int(to_body.get(who.id, 0)) + 1
				if head and g.headshot_multiplier > 1.0:
					to_head[who.id] = int(to_head.get(who.id, 0)) + 1
		elif wet:
			pass
		elif solid and prop != 0 and world.get_prop(prop).def.sheer and end.is_equal_approx(stop):
			_hit_wires(end, not many or n % 5 == 0)
		elif solid and end.is_equal_approx(stop):
			effects.impact(end, normal, surface, not many or n % 5 == 0, door != 0, key)
			if pane != 0:
				if not glass:
					glass = true
					Sfx.play_at("glass_hit", stop, -4.0, 1.0, 0.12)
			elif not ricochet and (many or g.scope or randf() < 0.3):
				ricochet = true
				Sfx.play_at("hit_wood" if surface == MapSolids.Surface.WOOD else ("hit_metal" if prop != 0 and surface == MapSolids.Surface.METAL else "ricochet"), stop, -12.0, 1.0, 0.2)
	world.viewer = 0
	if shooter == my_id and got_one and phase == Protocol.Phase.PLAYING:
		# Don't make far-away players wait for the round trip to know they hit.
		var got_head := false
		for id: int in to_head:
			got_head = got_head or Ballistics.is_headshot(to_head[id] * g.headshot_multiplier, to_body[id] - to_head[id] + to_head[id] * g.headshot_multiplier)
		stat_early_hits += 1
		_early[seq] = true
		if _early.size() > 60:
			_early.erase(_early.keys()[0])
		hit.emit(0, Protocol.HIT_HEAD if got_head else 0, Vector3.ZERO, true)
		if Settings.flag("hit_sound"):
			Sfx.play("hit_head" if got_head else "hit", -6.0, 1.0, 0.02)


## A bullet went through something: a hole in front, and bits flying out at the back.
func _show_hole(h: Piercing.Hole, dir: Vector3, full: bool) -> void:
	var glass_there := h.pane != 0 or (h.door != 0 and world.get_door(h.door).glass)
	var surface := MapSolids.Surface.GLASS as int
	if h.prop != 0:
		if world.get_prop(h.prop).def.sheer:
			_hit_wires(h.pos, full)
			return
		surface = Breakable.SURFACE[world.get_prop(h.prop).def.stuff]
	elif not glass_there:
		surface = MapSolids.Surface.METAL if world.get_door(h.door).style == MapDoor.Style.METAL else MapSolids.Surface.WOOD
	effects.impact(h.pos, h.normal, surface, full, h.door != 0, h.pane if h.pane != 0 else (props.mark_key(h.prop) if h.prop != 0 else 0))
	if glass_there:
		Sfx.play_at("glass_hit", h.pos, -4.0, 1.0, 0.12)
	else:
		effects.exit_hole(h.out, dir, surface, full)
		if full:
			Sfx.play_at("hit_wood" if surface != MapSolids.Surface.METAL else "hit_metal", h.pos, -11.0, 1.0, 0.15)


## Chain-link gets no bullet holes, there's nothing there to put them on.
func _hit_wires(at: Vector3, full: bool) -> void:
	effects.sparks(at, 3 if full else 1)
	if full:
		Sfx.play_at("chain_hit", at, -9.0, 1.15, 0.12)


## Where our Hellfire bullet really goes. The server works it out the same way.
func _bend(eye: Vector3, dir: Vector3, g: WeaponDef, view: float) -> Vector3:
	var solid := func(a: Vector3, b: Vector3) -> bool:
		return world.ray(a, b, view) and (world.ray_door == 0 or not doors.is_open(world.ray_door) or world.ray_past_doors(a, b))
	var reach := eye.distance_to(world.ray_pos) if solid.call(eye, eye + dir * g.max_range) else g.max_range
	var feet := PackedVector3Array()
	var sizes: Array[ClassDef] = []
	var downs := PackedFloat32Array()
	for r: RemotePlayer in remotes.values():
		if r.team != my_team() and r.class_index >= 0 and not _decoys.has(r.id) and r.has_position(view):
			feet.append(r.pos_at(view))
			sizes.append(r.kit)
			downs.append(r.crouch_at(view))
	var d := kit
	return Ballistics.bend(eye, dir, reach, feet, sizes, downs, d.homing_body, d.homing_head, solid)


func _on_hit(b: StreamPeerBuffer) -> void:
	var victim := b.get_u8()
	var amount := b.get_u16()
	var flags := b.get_u8()
	var spot := Wire.get_vec3(b)
	var shot := b.get_u32()
	var early := _early.has(shot)
	if victim != 0 and not (flags & Protocol.HIT_SPLASH):
		stat_confirmed_hits += 1
	hit.emit(amount, flags, _number_spot(victim, spot), false)
	if flags & Protocol.HIT_DECOY:
		Sfx.play("decoy_pop", -5.0)
		decoy_popped.emit()
	elif flags & Protocol.HIT_CAR:
		if Settings.flag("hit_sound"):
			Sfx.play("hit_wall", -6.0, 1.0, 0.02)
	elif (flags & Protocol.HIT_ARMOR) and not (flags & Protocol.HIT_KILL):
		Sfx.play("blocked", -13.0, 1.25, 0.04)
	elif flags & Protocol.HIT_KILL:
		Sfx.play("kill", -3.0)
		if roster.has(victim):
			kill_confirmed.emit(roster[victim].name)
	elif flags & Protocol.HIT_BLOCKED:
		Sfx.play("blocked", -8.0)
	elif flags & Protocol.HIT_FIRE:
		if Settings.flag("hit_sound"):
			Sfx.play("hit", -17.0, 0.8, 0.05)
	elif not early and Settings.flag("hit_sound"):
		Sfx.play("hit_head" if flags & Protocol.HIT_HEAD else "hit", -6.0, 1.0, 0.02)


## Where the damage number of a hit goes: above the head of whoever got hit, so it never
## covers them.
func _number_spot(victim: int, spot: Vector3) -> Vector3:
	if remotes.has(victim):
		var r := remotes[victim]
		if r.class_index >= 0 and Vector2(r.shown_pos.x - spot.x, r.shown_pos.z - spot.z).length() < 3.0:
			spot.y = maxf(spot.y, r.shown_pos.y + r.kit.height(r.shown_crouch))
			return spot + Vector3(0, 0.3, 0)
	return spot + Vector3(0, 0.6, 0)


func _on_hurt(b: StreamPeerBuffer) -> void:
	b.get_u8()
	var amount := b.get_u16()
	var cause := b.get_u8()
	var from := Wire.get_vec3(b)
	hurt.emit(amount, from, cause)
	if cause == Protocol.Kill.FIRE:
		Sfx.play("sizzle", -8.0, 1.0, 0.1)
		return
	_shake = minf(_shake + amount / 160.0, 1.0)
	_punch.x -= deg_to_rad(minf(amount * 0.04, 2.0))
	Sfx.play("hurt", clampf(-14.0 + amount * 0.12, -12.0, -3.0), 1.0, 0.08)


# --- Living and dying -----------------------------------------------------------------------


func _on_spawn(spawn_yaw: float) -> void:
	alive = true
	_killer = 0
	yaw = spawn_yaw
	pitch = 0.0
	_stop_kick()
	_punch = Vector2.ZERO
	_shake = 0.0
	_aim_on = false
	_sprint_on = false
	_crouch_on = false
	_want = GameConst.Slot.MAIN
	_put_away = false
	_held = false
	_quick_back = -1
	_nade_key = -1.0
	_driving = false
	dazed = 0.0
	if _my_car != null:
		_my_car.visible = false
		_my_car.silence()
	view_model.swims = false
	_afloat = 0.0
	_show_gun(0)
	view_model.raise(0.35)
	Sfx.play("spawn", -8.0)
	spawned.emit()


func _on_my_death(killer: int, cause: int, killer_class: int) -> void:
	if not alive:
		return
	alive = false
	dazed = 0.0
	if _driving:
		yaw = _body_look.x
		pitch = _body_look.y
	_driving = false
	if _my_car != null:
		_my_car.visible = false
		_my_car.silence()
	_death_pos = state.pos
	_killer = killer
	var killer_name := roster[killer].name if roster.has(killer) and killer != my_id else ""
	_leave_my_body()
	Sfx.play("death", -4.0)
	died.emit(killer_name, cause, killer_class)


## Our own body: it casts our shadow on the ground, gun and all. The body itself only shows
## while we look back at it from the RC car.
func _show_my_body(dt: float, f: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var there := alive and (Settings.num("shadows") > 0.0 or _driving)
	if _my_body != null:
		_my_body.visible = there
	if not there:
		return
	var key := [class_index, kit, my_team(), my_look(), my_number(), MySights.all(), MyCosmetics.all()]
	if _my_body == null or key != _my_body_key:
		if _my_body != null:
			_my_body.queue_free()
		_my_body_key = key
		_my_body = CharacterModel.create(class_index, kit, my_team(), my_look(), my_number(), MySights.all(), MyCosmetics.all())
		_my_body.set_shadow_only(true)
		add_child(_my_body)
	_my_body.position = _prev_pos.lerp(state.pos, f) + _smooth + Vector3(0, _step_smooth, 0)
	var facing := _body_look if _driving else Vector2(yaw, pitch)
	_my_body.rotation.y = facing.x
	_my_pose.vel = state.vel.rotated(Vector3.UP, -facing.x)
	_my_pose.on_ground = state.on_ground
	_my_pose.swims = view_model.swims
	_my_pose.pitch = facing.y
	_my_pose.crouch = GameConst.crouch_amount(state.crouch)
	_my_pose.flags = state.shown_flags()
	_my_body.animate(dt, _my_pose, 0.0)
	_my_body.set_shadow_only(not _driving or camera.global_position.distance_to(_my_body.position + Vector3(0, 1.0, 0)) < 1.7)


## The soft dark patches under everybody's feet.
func _draw_shade() -> void:
	if _shade == null:
		return
	_shade.visible = Settings.num("shadows") > 0.0
	if not _shade.visible:
		return
	_shade.begin(camera.global_position)
	if _my_body != null and _my_body.visible:
		_shade.person(my_id, _my_body.position, state.on_ground, _my_body.sole(0), _my_body.sole(1))
	if _driving and _my_car != null:
		_shade.thing(_my_car.global_position, 1.5, 0.95, 0.0 if state.car_ground else 1.6)
	for r: RemotePlayer in remotes.values():
		if not r.shown or r.model == null:
			continue
		_shade.person(r.id, r.shown_pos, (r.shown_flags & Protocol.F_GROUND) != 0, r.model.sole(0), r.model.sole(1))
		if r.car_shown():
			_shade.thing(r.car_pos(), 1.5, 0.95, 0.6)
	for pack in _packs:
		if pack.visible:
			_shade.thing(pack.global_position - Vector3(0, pack.position.y, 0), 1.4, 0.85)
	for spin: Node3D in _drops.values():
		_shade.thing((spin.get_parent() as Node3D).global_position, 0.95, 0.8)
	for at in grenades.places():
		_shade.thing(at - Vector3(0, Grenade.RADIUS, 0), 0.45, 0.9, 2.5)
	for b in effects.fallen():
		_shade.thing(b.middle(), 1.9, 0.95 * b.still_there(), 0.9)
	_shade.finish()


## Nobody sees their own body until it falls, so make one in the pose we were in.
func _leave_my_body() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var body := CharacterModel.create(class_index, kit, my_team(), my_look(), my_number(), MySights.all(), MyCosmetics.all())
	add_child(body)
	body.position = state.pos
	body.rotation.y = yaw
	var pose := CharacterModel.Pose.new()
	pose.vel = state.vel.rotated(Vector3.UP, -yaw)
	pose.on_ground = state.on_ground
	pose.pitch = pitch
	pose.crouch = GameConst.crouch_amount(state.crouch)
	pose.flags = state.shown_flags() & (Protocol.F_ALIVE | Protocol.F_GROUND | Protocol.F_PISTOL | Protocol.F_MELEE | Protocol.F_HOLDING)
	for i in 8:
		body.animate(0.03, pose, 0.0)
	effects.fall_down(body, state.vel, state.vel * 0.3 + Vector3(randf_range(-1, 1), 0.4, randf_range(-1, 1)))
	body.queue_free()


func _on_death(b: StreamPeerBuffer) -> void:
	var victim := b.get_u8()
	var killer := b.get_u8()
	var cause := b.get_u8()
	var killer_class := b.get_u16()
	var pos := Wire.get_vec3(b)
	var push := Wire.get_vel(b)
	var how := b.get_u8()
	var victim_class := b.get_u8()
	if log != null:
		log.death(victim, victim_class, killer, Gear.class_of(killer_class), cause, how, Wire.get_place(b), pos)
		if victim == my_id and Time.get_ticks_msec() - _log_saved_at > 60000:
			_save_log() # now and then while we wait for the respawn, in case the game gets cut off
	if victim == my_id:
		if alive:
			_on_my_death(killer, cause, killer_class)
		else:
			_killer = killer
			died.emit(roster[killer].name if roster.has(killer) and killer != my_id else "", cause, killer_class)
	elif remotes.has(victim):
		var r := remotes[victim]
		if r.class_index >= 0 and cause != Protocol.Kill.SWITCHED:
			var at := r.shown_pos if r.shown else pos
			if r.shown:
				effects.fall_down(r.model, r.shown_vel * 0.8, push * 0.6)
			Sfx.play_at("death", at, 0.0)
		r.push_dead()
	if roster.has(victim) and cause != Protocol.Kill.SWITCHED:
		feed.emit(roster.get(killer), roster[victim], cause, killer_class)


# --- Health packs ----------------------------------------------------------------------------------


func _make_packs() -> void:
	for spots in map.get_health_places():
		_packs.append(_first_aid(spots[0]))
		_packs[-1].visible = false # until the server says in which room


## A first aid kit with a green ring around it. Returns the part that turns.
func _first_aid(at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	var spin := Node3D.new()
	spin.position = Vector3(0, 0.12, 0)
	n.add_child(spin)
	Things.add(spin, "first_aid", Things.material(Color.WHITE))
	var ring := MeshInstance3D.new()
	var disc := PlaneMesh.new()
	disc.size = Vector2(1.5, 1.5)
	ring.mesh = disc
	var glow := ShaderMaterial.new()
	glow.shader = load("res://shaders/ring.gdshader")
	ring.material_override = glow
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = Vector3(0, -0.10, 0)
	spin.add_child(ring)
	return spin


## Somebody got killed and left a little one behind.
func _on_drop(b: StreamPeerBuffer) -> void:
	var id := b.get_u16()
	_drop_gone(id)
	_drop_ends[id] = b.get_u32()
	var spin := _first_aid(Wire.get_place(b))
	(spin.get_parent() as Node3D).scale = Vector3.ONE * 0.01
	_drops[id] = spin


## Something broke: first aid kits and fires on top of it end up on the floor.
func _let_go(p: SimWorld.Prop) -> void:
	for spin: Node3D in _drops.values():
		var n := spin.get_parent() as Node3D
		var at := world.sunk(p, n.position)
		spin.position.y += (n.position.y - at.y) / maxf(n.scale.y, 0.1)
		n.position = at
	fires.let_go(p, world)


func _on_drop_taken(id: int) -> void:
	if _drops.has(id):
		var at := _drops[id].global_position
		effects.sparkle(at - Vector3(0, 0.05, 0), Color(0.35, 0.95, 0.5), 6)
		Sfx.play_at("pickup", at, -7.0, 1.25)
		_drop_gone(id)


func _drop_gone(id: int) -> void:
	if _drops.has(id):
		_drops[id].get_parent().queue_free()
		_drops.erase(id)
		_drop_ends.erase(id)


## They pop up, turn, and blink during their last second.
func _show_drops(dt: float, view: float) -> void:
	for id: int in _drops.keys():
		var left := (_drop_ends[id] - view) * GameConst.DT
		if left <= 0.0:
			_drop_gone(id)
			continue
		var spin := _drops[id]
		var n := spin.get_parent() as Node3D
		n.scale = Vector3.ONE * move_toward(n.scale.x, 0.6, dt * 3.5)
		spin.rotation.y += dt * 1.6
		spin.position.y = move_toward(spin.position.y, 0.12, dt * 7.0)
		n.visible = left > 1.2 or fmod(left, 0.24) > 0.09


func _on_pack(b: StreamPeerBuffer) -> void:
	var i := b.get_u8()
	var there := b.get_u8() == 1
	var at := Wire.get_place(b)
	if i >= _packs.size():
		return
	var spin := _packs[i]
	if spin.visible and not there:
		effects.sparkle(spin.global_position - Vector3(0, 0.1, 0), Color(0.35, 0.95, 0.5))
		Sfx.play_at("pickup", spin.global_position, -4.0)
	(spin.get_parent() as Node3D).position = at
	spin.visible = there


# --- Drawing each frame ---------------------------------------------------------------------------------


func _process(dt: float) -> void:
	_poll()
	if status != Status.PLAYING:
		return
	var turn := deg_to_rad(kit.ability_turn)
	_turn_left = turn * dt + minf(_turn_left, turn * 0.02)
	_look(dt)
	var view := view_now()
	infrared = infrared_on()
	glass = _infrared_glass() if infrared else PackedVector2Array()
	for r: RemotePlayer in remotes.values():
		r.show_at(view, dt, camera.global_position)
		if r.model != null:
			r.model.set_heat(infrared and r.team != my_team() and not _decoys.has(r.id), glass) # copies are cold
		if r.stepped:
			r.stepped = false
			var loud := -5.0 if r.class_index != 1 else -1.0
			if r.shown_crouch > 0.5:
				loud -= 10.0
			elif r.shown_flags & (Protocol.F_SPRINT | Protocol.F_CHARGE):
				loud += 3.0
			if r.shown_pos.distance_squared_to(camera.global_position) < 2500.0:
				Sfx.play_at(_step_name(r.shown_pos, r.swims()), r.shown_pos, loud, 1.0 if r.class_index != 1 else 0.78, 0.08)
				if r.shown_flags & Protocol.F_CHARGE:
					Sfx.play_at("stomp", r.shown_pos, 2.0, 1.0, 0.08)
		if r.slid:
			r.slid = false
			Sfx.play_at("slide", r.shown_pos, -3.0, 1.0, 0.08)
		if r.went_up:
			r.went_up = false
			if world.bounces_at(r.shown_pos, 0.5):
				Sfx.play_at("boing", r.shown_pos, 1.0, clampf(1.25 - r.shown_vel.y * 0.035, 0.8, 1.2), 0.04)
		if r.shown:
			water.follow(r.id, r.shown_pos, r.shown_vel, dt)
		if r.take_spawn_effect() and r.decoy_of_someone == false:
			effects.sparkle(r.shown_pos, GameConst.team_color(r.team).lightened(0.3), 6)
	while not _shots.is_empty() and _shots[0].tick <= view:
		_play_shot(_shots.pop_front(), view)
	while not _bangs.is_empty() and float(_bangs[0][0]) <= view:
		var bang: Array = _bangs.pop_front()
		_show_bang(bang[3], bang[1], bang[2], bang[4])
	var f := Engine.get_physics_interpolation_fraction()
	if _driving and _my_car != null:
		_my_car.place(_my_car_before.lerp(state.car_pos, f), lerp_angle(_my_car_yaw_before, state.car_yaw, f))
		_my_car.run(dt, state.car_vel, state.car_ground, true)
		_my_car.set_hurry(state.ability_t * GameConst.DT)
	doors.update(dt, view, state if alive else null)
	panes.update(view)
	props.update(view, dt)
	for pack in _packs:
		pack.rotation.y += dt * 0.9
		pack.position.y = 0.13 + sin(ViewClock.now() * 2.2 + pack.global_position.x) * 0.03
	_show_drops(dt, view)
	grenades.update(dt, view, f)
	mines.update(dt, view, seq + tick_offset)
	fires.update(dt, view)
	if alive:
		water.follow(-1, _prev_pos.lerp(state.pos, f), state.vel, dt)
	water.update(dt)
	vehicle_views.update(dt, view)
	_show_outline(f)
	_feel_dazed(dt)
	if _late_shell > 0.0:
		_late_shell -= dt
		if _late_shell <= 0.0 and alive and view_model.visible:
			effects.shell(view_model.shell_position(), camera.global_basis.x, kit.primary.model == "shotgun")
	_update_camera(dt, f)
	_show_my_body(dt, f)
	_draw_shade()
	if _log_due > 0 and Time.get_ticks_msec() > _log_due:
		_save_log()
	_find_aim_target(view)
	sounds.update(camera.global_position, dt)
	_hear_static(dt)


## Where the claymore in our hands would go.
func _show_outline(f: float) -> void:
	if not alive or not state.holding or kit.grenade.kind != GrenadeDef.Kind.CLAYMORE:
		mines.show_ghost(false)
		return
	var eye := _prev_pos.lerp(state.pos, f) + Vector3(0, GameConst.eye_height(state.crouch), 0)
	var aim := _aim_angles()
	mine_fits = Claymore.find_from(eye, aim.x, PlayerCmd.dir_from_angles(aim.x, aim.y), world, seq + tick_offset)
	mines.show_ghost(true, Claymore.at, mine_fits)


## A white picture and ringing ears after a concussion grenade. The picture is up to HudCanvas.
func _feel_dazed(dt: float) -> void:
	dazed = maxf(dazed - dt, 0.0)
	_dazed_in = move_toward(_dazed_in, 1.0 if dazed > 0.0 else 0.0, dt / 0.06)
	Sfx.muffle(daze_strength())


## 1 = can hardly see or hear anything, 0 = fine again.
func daze_strength() -> float:
	return smoothstep(0.0, 1.6, dazed) * _dazed_in if alive else 0.0


## How white the picture is, 0..1. That goes away first, and the blur after it.
func daze_white() -> float:
	return smoothstep(0.35, 2.2, dazed) * _dazed_in if alive else 0.0


## Is the picture taken below the surface? After a jump off a bridge it is, for a moment. 0..1
func under_water() -> float:
	return smoothstep(0.0, 0.10, world.water_at(camera.global_position) - camera.global_position.y)


## Footsteps sound like whatever is underfoot, and a stroke while swimming like water.
func _step_name(at: Vector3, swims := false) -> String:
	if swims:
		return "swim%d" % randi_range(1, 3)
	if world.water_at(at) - at.y > 0.10:
		return "wade%d" % randi_range(1, 3)
	if world.ray_floor(at + Vector3(0, 0.3, 0), at - Vector3(0, 0.5, 0)):
		match map.surface_at(world.ray_body, world.ray_part):
			MapSolids.Surface.WOOD: return "step_wood%d" % randi_range(1, 3)
			MapSolids.Surface.CARPET, MapSolids.Surface.GRASS, MapSolids.Surface.DIRT, MapSolids.Surface.SOFT: return "step_soft%d" % randi_range(1, 3)
	return "step%d" % randi_range(1, 4)


## Hiss from the RC car's radio, louder the further away it is.
func _hear_static(dt: float) -> void:
	var lost := signal_lost()
	if _hiss == null:
		if lost <= 0.0:
			return
		_hiss = AudioStreamPlayer.new()
		_hiss.bus = Sfx.world_bus()
		_hiss.stream = Sfx.looping("static")
		_hiss.volume_db = -50.0
		add_child(_hiss)
	if lost > 0.0 and not _hiss.playing and _hiss.stream != null:
		_hiss.play()
	var want := lerpf(-34.0, -13.0, lost) + linear_to_db(maxf(Settings.num("effects_volume"), 0.0001)) if lost > 0.0 else -60.0
	_hiss.volume_db = move_toward(_hiss.volume_db, want, dt * 90.0)
	if _hiss.playing and lost <= 0.0 and _hiss.volume_db <= -55.0:
		_hiss.stop()


## Somebody else empties their gun.
func _case_out(at: Vector3, vel: Vector3, gun: String) -> void:
	if camera.global_position.distance_squared_to(at) < 400.0:
		effects.casing(at, vel, gun)


func _play_shot(s: Shot, view: float) -> void:
	var g := s.gun
	var from := s.eye
	var team := 0
	if remotes.has(s.shooter):
		var r := remotes[s.shooter]
		team = r.team
		if r.model != null:
			r.model.fire()
		if r.shown:
			from = r.muzzle()
	elif roster.has(s.shooter):
		team = roster[s.shooter].team
	if g.kind == WeaponDef.Kind.SWING:
		Sfx.play_at(_swing_sound(g, 0), from, 0.0, 1.0, 0.06)
		return
	Sfx.play_at("shot_" + g.model, from, 2.0, 1.0, 0.04)
	sounds.startle(from)
	var dir := PlayerCmd.dir_from_angles(s.yaw, s.pitch)
	effects.muzzle_flash(from, dir, g.pellets > 1 or g.scope)
	if g.kind == WeaponDef.Kind.LAUNCH:
		return
	if camera.global_position.distance_squared_to(from) < 400.0 and g.model not in WeaponModel.NO_SHELLS:
		effects.shell(from - dir * 0.5, Vector3(-dir.z, 0, dir.x), g.pellets > 1)
	_draw_bullets(s.shooter, team, s.eye, s.yaw, s.pitch, s.shot_id, s.spread, g, from, view)


func _unhandled_input(event: InputEvent) -> void:
	if not controls_on or not alive:
		return
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			# Same scale as Counter-Strike and Team Fortress 2: 0.022 degrees per mouse step.
			var speed := deg_to_rad(0.022) * Settings.num("mouse_sensitivity") * _zoom_factor()
			var move: Vector2 = (event as InputEventMouseMotion).screen_relative
			if _pad_stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y) < PAD_MEANT:
				_pad_aim = false
			elif _assist_near > 0.0:
				# The stick is held out while the "mouse" moves: something on this computer turns the stick into
				# mouse movement. It's still a controller that aims.
				speed *= 1.0 - ASSIST_SLOW * _assist_near
			_turn(-move.x * speed, -move.y * speed * (-1.0 if Settings.flag("invert_y") else 1.0))
	elif event.is_action_pressed("weapon_1"):
		_take_out(GameConst.Slot.MAIN)
	elif event.is_action_pressed("weapon_2"):
		_take_out(GameConst.Slot.SECOND)
	elif event.is_action_pressed("weapon_3"):
		_take_out(GameConst.Slot.MELEE)
	elif event.is_action_pressed("weapon_4"):
		_take_out(GameConst.Slot.GRENADE)
	elif event.is_action_pressed("squad_mark"):
		mark_for_squad()
	elif event.is_action_pressed("quick_melee"):
		_quick_melee()
	elif event.is_action_pressed("swap_gun"):
		if _quick_back >= 0: # count on from the gun, not from the melee weapon that's only out for a moment
			_want = _quick_back
		var back := event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_UP
		if state.holding or _want == GameConst.Slot.GRENADE: # first back to what was in the hands before
			_take_out(state.slot)
		elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
			_take_out(next_on_pad(_want))
		else:
			_take_out(posmod(_want + (-1 if back else 1), GameConst.Slot.GRENADE))


## A controller only goes back and forth between the two guns. For the melee weapon it has quick melee.
static func next_on_pad(slot: int) -> int:
	return GameConst.Slot.SECOND if slot == GameConst.Slot.MAIN else GameConst.Slot.MAIN


## What the player wants in their hands from now on. If a claymore came out with the other key, the gun behind it is
## wanted all along, and only asking for it puts the claymore away.
func _take_out(slot: int) -> void:
	_quick_back = -1 # asking for something else ends a quick melee
	_put_away = slot == _want
	_want = slot


## Aiming down the sights slows the view by exactly as much as it zooms in, times the
## player's own setting.
func _zoom_factor() -> float:
	if state.car_on:
		return 0.8
	var g := kit.weapon(state.slot)
	var up := state.aim_amount(g)
	if up <= 0.0:
		return 1.0
	var zoom := tan(deg_to_rad(Settings.num("fov")) * 0.5) / tan(deg_to_rad(aim_view(g)) * 0.5)
	return lerpf(1.0, Settings.num("aim_sensitivity") / zoom, up)


func _turn(by_yaw: float, by_pitch: float) -> void:
	if alive and state.charging and kit.ability_turn > 0.0:
		# The view can't turn any faster than Bob himself does.
		by_yaw = clampf(by_yaw, -_turn_left, _turn_left)
		_turn_left -= absf(by_yaw)
	yaw = wrapf(yaw + by_yaw, -PI, PI)
	pitch = clampf(pitch + by_pitch, -1.54, 1.54)
	# Pulling down against the recoil uses it up, instead of ending below the target.
	if by_pitch < 0.0 and _kick_goal.y > 0.0:
		var used := minf(_kick_goal.y, -by_pitch)
		_kick_goal.y -= used
		_kick.y -= used
		pitch += used
	_look_speed += Vector2(-by_yaw, by_pitch)


## While we keep shooting the aim stays up, so holding the trigger means pulling down. Let go
## and it settles back.
func _settle_kick(dt: float) -> void:
	_since_shot += dt
	var g := kit.weapon(state.slot)
	var shooting := _since_shot < minf(g.fire_interval, 0.2) + 0.07
	if not shooting:
		_burst = 0
	_kick_goal *= exp(-(1.1 if shooting else 8.0) * dt)
	_kick += (_kick_goal - _kick) * (1.0 - exp(-38.0 * dt))


func _stop_kick() -> void:
	_kick = Vector2.ZERO
	_kick_goal = Vector2.ZERO
	_burst = 0


## How far any controller's stick is pushed. Raw, whatever the buttons are set to.
static func _pad_stick(x: JoyAxis, y: JoyAxis) -> float:
	var most := 0.0
	for pad in Input.get_connected_joypads():
		most = maxf(most, Vector2(Input.get_joy_axis(pad, x), Input.get_joy_axis(pad, y)).length())
	return most


## Aim assist, for controllers only. It looks for the enemy closest to the crosshair and gives back how close
## that is, 0 to 1. While a stick is in use, the view goes along with a part of their movement.
func _help_aim(dt: float, pushed: bool) -> float:
	var best: RemotePlayer
	var best_near := 0.0
	var best_at := Vector2.ZERO
	if _pad_aim and Settings.flag("aim_assist") and not state.car_on and daze_strength() <= 0.5:
		var eye := camera.global_position
		var aim := _aim_angles()
		var view := view_now()
		var zoom := clampf(_zoom_factor(), 0.25, 1.0)
		for r: RemotePlayer in remotes.values():
			if not r.shown or r.class_index < 0 or r.team == my_team():
				continue
			var tall := r.kit.height(r.shown_crouch)
			var to := r.shown_pos + Vector3(0, tall * 0.55, 0) - eye
			var away := to.length()
			if away < 0.8 or away > ASSIST_REACH:
				continue
			var at := Vector2(atan2(-to.x, -to.z), asin(clampf(to.y / away, -1.0, 1.0)))
			# How far the crosshair is outside their body, as an angle.
			var out := Vector2(maxf(absf(wrapf(at.x - aim.x, -PI, PI)) - atan((r.kit.body_radius + 0.1) / away), 0.0),
				maxf(absf(at.y - aim.y) - atan((tall * 0.5) / away), 0.0)).length()
			var edge := clampf(atan(1.0 / away), deg_to_rad(1.8), deg_to_rad(9.0)) * lerpf(1.0, zoom, 0.5)
			var near := 1.0 - clampf(out / edge, 0.0, 1.0)
			if near > best_near and not world.ray(eye, eye + to, view):
				best_near = near
				best = r
				best_at = at
	if best == null:
		_assist_id = -1
		return 0.0
	if best.id == _assist_id and pushed and not state.charging:
		var moved := Vector2(wrapf(best_at.x - _assist_at.x, -PI, PI), best_at.y - _assist_at.y).limit_length(ASSIST_MOST * dt)
		var part := ASSIST_FOLLOW * sqrt(best_near)
		_turn(moved.x * part, moved.y * part)
	_assist_id = best.id
	_assist_at = best_at
	return best_near


func _look(dt: float) -> void:
	_assist_near = 0.0
	if not controls_on or not alive:
		_assist_id = -1
		return
	var stick := Input.get_vector("look_left", "look_right", "look_down", "look_up", clampf(Settings.num("stick_deadzone"), 0.02, 0.6))
	var size := stick.length()
	var walking := _pad_stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y) >= PAD_MEANT
	if walking or size > 0.0 or _pad_stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y) >= PAD_MEANT:
		if size > 0.25 or walking:
			_pad_aim = true
	_assist_near = _help_aim(dt, size > 0.0 or walking)
	if size <= 0.0:
		_stick_hold = 0.0
		return
	# Gentle near the middle for aiming, fast at the edge for turning around.
	var curve := pow(size, 1.9) / size
	_stick_hold = _stick_hold + dt if size > 0.96 else 0.0
	var boost := 1.0 + clampf((_stick_hold - 0.2) * 1.5, 0.0, 0.6)
	var speed := curve * boost * _zoom_factor() * dt
	# Slower on an enemy. Pushed all the way means turning around, so less so then.
	speed *= 1.0 - ASSIST_SLOW * _assist_near * (1.0 - 0.6 * smoothstep(0.9, 1.0, size))
	_turn(-stick.x * Settings.num("stick_sensitivity_x") * speed, stick.y * Settings.num("stick_sensitivity_y") * speed * (-1.0 if Settings.flag("stick_invert_y") else 1.0))


static func vertical_fov(horizontal: float) -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(horizontal) * 0.5) * 9.0 / 16.0))


func _update_camera(dt: float, f: float) -> void:
	if warming_up:
		return
	_smooth *= exp(-11.0 * dt)
	_step_smooth *= exp(-13.0 * dt)
	_punch *= exp(-13.0 * dt)
	_settle_kick(dt)
	_shake = move_toward(_shake, 0.0, dt * 1.8)
	var g := kit.weapon(state.slot)
	var up := smoothstep(0.0, 1.0, state.aim_amount(g)) if alive else 0.0
	var want := Settings.num("fov")
	if alive and state.car_on:
		want = 88.0
	elif up > 0.0:
		want = lerpf(want, aim_view(g), up)
	elif alive and state.charging:
		want += 12.0
	elif alive and state.slide_t > 0:
		want += 5.0
	elif alive and state.sprinting:
		want += 3.0
	_fov = lerpf(_fov, want, 1.0 - exp(-(30.0 if up > 0.0 else 12.0) * dt))
	camera.fov = vertical_fov(_fov)
	if alive:
		var jolt := Vector3.ZERO
		if Settings.flag("camera_shake") and _shake > 0.0:
			var t := ViewClock.now() * 34.0
			jolt = Vector3(sin(t * 1.1), sin(t * 1.7 + 1.0), sin(t * 1.3 + 2.0)) * _shake * _shake * 0.035
		if state.car_on and _my_car != null:
			_chase_car(dt, jolt)
			view_model.visible = false
			_look_speed = Vector2.ZERO
			return
		_lean = lerpf(_lean, 0.045 * (1.0 - up) if state.slide_t > 0 and Settings.flag("camera_shake") else 0.0, 1.0 - exp(-9.0 * dt))
		_eye = lerpf(_eye, GameConst.eye_height(state.crouch), 1.0 - exp(-28.0 * dt))
		_afloat = lerpf(_afloat, 1.0 if view_model.swims else 0.0, 1.0 - exp(-5.0 * dt))
		var float_up := sin(ViewClock.now() * 1.7) * 0.022 + sin(view_model.stroke * TAU) * 0.018
		var roll := sin(ViewClock.now() * 1.1 + 0.7) * 0.010 if Settings.flag("camera_shake") else 0.0
		camera.position = _prev_pos.lerp(state.pos, f) + _smooth + Vector3(0, _eye + _step_smooth + float_up * _afloat, 0)
		var aim := _aim_angles()
		camera.basis = Basis(Vector3.UP, aim.x + _punch.y + jolt.y) * Basis(Vector3.RIGHT, aim.y + _punch.x + jolt.x) * Basis(Vector3.BACK, jolt.z + _lean + roll * _afloat)
		view_model.visible = not scoped()
		view_model.update(dt, state, g, _look_speed / maxf(dt, 0.001) * 0.05)
		var speed := Vector2(state.vel.x, state.vel.z).length()
		if view_model.swims:
			_step_distance = 0.0
			if view_model.stroke < _stroke_was:
				Sfx.play(_step_name(state.pos, true), -15.0 if speed > 0.8 else -21.0, 1.0, 0.08)
			_stroke_was = view_model.stroke
		elif state.on_ground and speed > (2.0 if world.water_at(state.pos) < state.pos.y else 1.0):
			_step_distance += speed * dt
			if state.slide_t > 0:
				_step_distance = 0.0
			elif _step_distance > 2.1 + speed * 0.09:
				_step_distance = 0.0
				if state.charging:
					_shake = maxf(_shake, 0.42)
					_step_smooth -= 0.035
					Sfx.play("stomp", -9.0, 1.0, 0.08)
				var loud := -17.0 if class_index != 1 else -12.0
				if state.crouch > 0:
					loud -= 9.0
				elif state.sprinting or state.charging:
					loud += 4.0
				Sfx.play(_step_name(state.pos), loud, 1.0 if class_index != 1 else 0.78, 0.08)
	elif spawn_count >= 0:
		view_model.visible = false
		var look_at := _death_pos + Vector3(0, 0.6, 0)
		var toward := Vector3(sin(yaw), 0, cos(yaw))
		if remotes.has(_killer) and remotes[_killer].shown:
			var gap := remotes[_killer].shown_pos - _death_pos
			gap.y = 0.0
			if gap.length() > 0.5:
				toward = -gap.normalized()
			look_at = remotes[_killer].shown_pos + Vector3(0, 1.2, 0)
		var from := _death_pos + Vector3(0, 1.4, 0)
		var spot := from + toward * 3.2 + Vector3(0, 1.3, 0)
		if world.ray(from, spot, _last_snapshot):
			spot = from + (world.ray_pos - from) * 0.85
		camera.position = camera.position.lerp(spot, 1.0 - exp(-6.0 * dt))
		if camera.position.distance_to(look_at) > 0.3:
			var face := Basis.looking_at(look_at - camera.position, Vector3.UP)
			camera.basis = camera.basis.orthonormalized().slerp(face, 1.0 - exp(-7.0 * dt))
	_look_speed = Vector2.ZERO


func _find_aim_target(view: float) -> void:
	aim_target = null
	if not alive or state.car_on or daze_strength() > 0.5:
		return
	var eye := camera.global_position
	var aim := _aim_angles()
	var dir := PlayerCmd.dir_from_angles(aim.x, aim.y)
	var best := INF
	for r: RemotePlayer in remotes.values():
		if not r.shown or r.class_index < 0 or r.team == my_team():
			continue
		var d := r.kit
		var tall := d.height(r.shown_crouch)
		var to := r.shown_pos + Vector3(0, tall * 0.55, 0) - eye
		var along := to.dot(dir)
		if along < 1.0 or along > 80.0 or along > best:
			continue
		var off := to - dir * along
		if Vector2(off.x, off.z).length() < d.body_radius + 0.25 and absf(off.y) < tall * 0.55 + 0.15:
			if not world.ray(eye, eye + to, view):
				best = along
				aim_target = r


func _on_settings() -> void:
	effects.amount = [0.45, 0.75, 1.0][clampi(int(Settings.num("quality")), 0, 2)]


## Seconds since the server last said anything.
func silence() -> float:
	return ViewClock.now() - last_snapshot_at if status == Status.PLAYING else 0.0


# --- If the host leaves ------------------------------------------------------------------------


## Real people in the match besides us.
func company() -> int:
	var n := 0
	for e: Entry in roster.values():
		n += int(not e.is_bot and e.id != my_id)
	return n


## Tells the host how the others can reach us.
func _send_card() -> void:
	var b := Wire.message(Protocol.C.CARD)
	neighbors.me.put(b)
	b.put_u16(clampi(roundi(neighbors.speed * 100.0), 0, 65535))
	b.put_u8(clampi(OS.get_processor_count(), 1, 255))
	b.put_u8(1)
	_send(GameConst.CH_CONTROL, b)


func _on_cards(b: StreamPeerBuffer) -> void:
	if neighbors == null or b.get_available_bytes() < 9:
		return
	var key: PackedByteArray = b.get_data(8)[1]
	var cards: Array[Neighbors.Card] = []
	for i in mini(b.get_u8(), GameConst.MAX_HUMANS):
		if b.get_available_bytes() < 6:
			break
		var c := Neighbors.Card.new()
		c.id = b.get_u8()
		c.read(b)
		cards.append(c)
	neighbors.meet(cards, key, gen)


## The other half of a move: we're connected to the next host. Or we can't be the next host.
func say_ready(good := true) -> void:
	var b := Wire.message(Protocol.C.MOVE_READY)
	b.put_u8(1 if good else 0)
	_send(GameConst.CH_CONTROL, b)


## Is the host still there? Counts in ticks, so that a moment in which our own game froze
## doesn't look like silence.
func _watch_host() -> void:
	_quiet += 1
	if neighbors == null:
		return
	var quiet := _quiet * GameConst.DT
	neighbors.note_silence(quiet)
	var now := Time.get_ticks_msec()
	if now - _links_at > 3000:
		_links_at = now
		var list := neighbors.results()
		if not list.is_empty():
			var b := Wire.message(Protocol.C.LINKS)
			b.put_u8(mini(list.size(), GameConst.MAX_HUMANS))
			for l in list.slice(0, GameConst.MAX_HUMANS):
				b.put_u8(l[0])
				b.put_u16(65535 if l[1] < 0.0 else clampi(roundi(l[1] * 4.0), 0, 65000))
				b.put_u8(clampi(roundi(l[2]), 0, 100))
			_send(GameConst.CH_CONTROL, b)
	if quiet < 2.5 or _told_lost:
		return
	match neighbors.ask_about_host():
		Neighbors.Host.GONE: # the others have lost it too
			if quiet > 3.2:
				_tell_lost(false)
		Neighbors.Host.FINE: # then it's only our connection
			if quiet > (4.0 if _cut else 9.0):
				_tell_lost(true)
		Neighbors.Host.UNKNOWN: # nobody answers us
			if quiet > (8.0 if neighbors.has_company(_host_id()) else 6.0):
				_tell_lost(false)


func _host_id() -> int:
	for e: Entry in roster.values():
		if e.is_host:
			return e.id
	return 0


func _tell_lost(only_us: bool) -> void:
	_told_lost = true
	NetLog.add("The host is quiet. %s" % ("The others still hear it, so it's my connection" if only_us else "Somebody else has to take over"))
	host_lost.emit(only_us)


func quiet_seconds() -> float:
	return _quiet * GameConst.DT


func is_cut() -> bool:
	return _cut


## The old connection works again after all.
func found_again() -> void:
	_told_lost = false


## The host's own game knows right away when its server has stopped.
func server_died() -> void:
	if can_move and not _told_lost and status == Status.PLAYING:
		_tell_lost(false)


## Who could go on with the match now, best first.
func heirs_left() -> Array[int]:
	var out: Array[int] = []
	for id in heirs:
		if roster.has(id) and not (id != my_id and roster[id].is_host) and not (neighbors != null and neighbors.has_lost(id)):
			out.append(id)
	if my_id not in out:
		out.append(my_id)
	return out
