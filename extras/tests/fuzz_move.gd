extends Node
# godot --headless --path . --script extras/tests/boot.gd -- --node=res://extras/tests/fuzz_move.gd
# Garbage for everything that has to do with a move: the match state, players' cards, notes from the
# meeting points, and the little packets between the players. Nothing may break or stop.
var rng := RandomNumberGenerator.new(); var bad := 0
func check(what: String, is_so: bool, more := "") -> void:
	if not is_so: bad += 1
	print("%s %s %s" % ["ok " if is_so else "BAD", what, more])
func noise(n: int) -> PackedByteArray:
	var d := PackedByteArray(); d.resize(n)
	for i in n: d[i] = rng.randi() & 255
	return d
func damage(d: PackedByteArray) -> PackedByteArray:
	d = d.duplicate()
	if rng.randf() < 0.3: d = d.slice(0, rng.randi_range(1, d.size()))
	if rng.randf() < 0.1: d.append_array(noise(rng.randi_range(1, 60)))
	for j in rng.randi_range(1, 8): d[rng.randi_range(0, d.size() - 1)] = [0, 255, rng.randi() & 255][rng.randi() % 3]
	return d
func _ready() -> void: go.call_deferred()
func go() -> void:
	rng.seed = 11
	# --- The match state
	var sv := GameServer.new(); add_child(sv); var o := GameServer.Options.new(); o.port = 24811; o.use_internet = false; o.resume = true; o.host_token = "abc"; o.gen = 1; o.code = "AB2CD"; o.game_id = "0123456789abcdef"; sv.start(o); sv.set_physics_process(false)
	for i in 200:
		if sv.running: break
		await get_tree().create_timer(0.02).timeout
	check("a server that waits for the match state", sv.running and sv.waiting_for_baton)
	var t := Baton.new(); t.server_name = "Test"; t.map_path = GameConst.CITY; t.code = "AB2CD"; t.game_id = o.game_id; t.tick = 9000; t.phase_end_tick = 30000; t.scores = [12, 9]; t.gen = 0
	for i in 12:
		var s := Baton.Seat.new(); s.id = i + 1; s.name = "Somebody %d" % i; s.is_bot = i > 4; s.team = i & 1; s.kills = i; s.proof = Baton.proof_of(str(i)); s.stat_code = PlayerCode.fresh() if i < 5 else ""; s.class_index = i % 4; t.seats.append(s)
	var raw := t.to_bytes(); var again := Baton.from_bytes(raw); check("the state survives the trip", again != null and again.to_bytes() == raw and again.seats.size() == 12 and again.scores == [12, 9], "%d bytes" % raw.size())
	var taken := 0; var began := Time.get_ticks_msec()
	for i in 500:
		var x := Baton.from_bytes(damage(raw) if i % 5 else noise(rng.randi_range(0, 3000)))
		if x == null: continue
		taken += 1; sv._seats.clear(); sv.waiting_for_baton = true; sv._take_baton(x)
		for k in 3: sv._physics_process(1.0 / 60)
		for p in sv.players.values().duplicate(): sv._remove_player(p)
	check("damaged states", sv.running, "%d of 500 looked possible, %d ms" % [taken, Time.get_ticks_msec() - began])
	var too := Baton.new(); too.map_path = "x".repeat(400); too.server_name = "y".repeat(400)
	for i in 200:
		var s := Baton.Seat.new(); s.id = i & 255; s.name = "W".repeat(60); s.proof = "z".repeat(60); s.stat_code = "q".repeat(60); too.seats.append(s)
	check("never too long for one message", too.to_bytes().size() < 3900, "%d bytes" % too.to_bytes().size())
	# --- Players' cards, and how good their connections are
	var p := GameServer.Player.new(); p.id = 77; sv.players[77] = p
	for i in 3000:
		var b := Wire.reader(noise(rng.randi_range(0, 120))); if i & 1: sv._on_card(p, b)
		else: sv._on_links(p, b)
	var c := sv.heirs.info(77).card; check("garbage cards", c.home.size() <= 3, "seen '%s' six '%s'" % [c.seen, c.six])
	var pg: Dictionary[int, float] = {77: 20.0, 78: 30.0}; sv.heirs.work_out(pg); check("still finds an order", sv.heirs.order.size() == 2)
	for i in 1500: sv._on_guests(Wire.reader(noise(rng.randi_range(1, 200))))
	check("garbage guest lists", sv._punch.size() <= 48 and sv._knocks.size() <= 45 and sv._openers.size() <= 45, "%d %d %d" % [sv._punch.size(), sv._knocks.size(), sv._openers.size()])
	sv.players.erase(77); for i in 30: sv._physics_process(1.0 / 60)
	check("server still runs", sv.running)
	# --- Notes from strangers
	var l := OpenListing.new(); l.server = sv; l.code = "AB2CD"; l.game_id = o.game_id; l._me = "0123456789abcdef"
	var board := RelayPoint.new()
	var odd: Array = [null, true, -1, 1e300, "x", "9".repeat(40), [], {}, [1, 2], {"a": 1}, "5.5.5.5:5555", "[::1]:99999", "", NAN]
	for i in 6000:
		var d := {}
		for k: String in ["t", "from", "game", "gen", "people", "strict", "version", "map", "address", "six", "varies", "local", "ok", "why", "seats", "soon"]:
			if rng.randf() < 0.7: d[k] = odd[rng.randi() % odd.size()]
		if i % 3 == 0: d["game"] = o.game_id; d["from"] = "ffffffffffffffff"; sv.gen = 1; l._on_same(d); sv.listing = null
		elif i % 3 == 1: d["version"] = GameConst.PROTOCOL_VERSION; d["map"] = sv.map_print(); l._answered = 0.0; l._answer(d, true)
		else: l._answered = 0.0; d["t"] = "ask" if i & 1 else "same"; l._on_board_note(RelayPoint.code_topic("AB2CD"), d, board); sv.listing = null
	check("odd notes for a host", sv.running, "%d ways" % sv._punch.size())
	var q := QuickMatch.new(); q.code = "AB2CD"
	for i in 6000:
		var d := {}
		for k: String in ["t", "from", "game", "gen", "people", "strict", "address", "six", "varies", "local", "ok", "why", "seats", "soon"]:
			if rng.randf() < 0.75: d[k] = odd[rng.randi() % odd.size()]
		if i & 1: d["ok"] = true
		q._on_answer(d, "test"); q._on_board_note("x", d, board); q.refusal = ""
	check("odd answers for somebody who's looking", true, "%d games" % q._answers.size()); q.free(); l.free()
	sv.stop(""); sv.queue_free()
	# --- The little packets between players
	var key := noise(8); var n := Neighbors.new(); add_child(n); n.me.id = 1; n.local_port = 24815; n._helper = RouterHelper.new(); n.add_child(n._helper)
	n._four = PacketPeerUDP.new(); n._four.bind(24815, "127.0.0.1", 65536); n.ready_to_go = true; n._refresh_at = 1 << 40
	var cards: Array[Neighbors.Card] = []
	for i in 3:
		var k := Neighbors.Card.new(); k.id = i + 2; k.home = ["127.0.0.1:%d" % (24816 + i)]; cards.append(k)
	n.meet(cards, key, 1)
	var u := PacketPeerUDP.new(); u.bind(24816, "127.0.0.1"); u.set_dest_address("127.0.0.1", 24815); var back := 0; var strangers := PacketPeerUDP.new(); strangers.bind(24830, "127.0.0.1"); strangers.set_dest_address("127.0.0.1", 24815); var told := 0
	for i in 5000:
		var d := noise(rng.randi_range(0, 60)); u.put_packet(d); d = noise(rng.randi_range(17, 40)); d[0] = 0x0F; d[1] = 0xFB
		strangers.put_packet(d) # right beginning, wrong key
		for k in 8: d[2 + k] = key[k]
		d[12] = 1; d[16] = 1; if rng.randf() < 0.8: d[11] = rng.randi_range(2, 4)
		if rng.randf() < 0.8: d[10] = rng.randi_range(0, 1)
		u.put_packet(d)
		if i % 40 == 0: await get_tree().process_frame
		while u.get_available_packet_count() > 0: u.get_packet(); back += 1
		while strangers.get_available_packet_count() > 0: strangers.get_packet(); told += 1
	check("packets from players", n.people.size() == 3 and n.people.values().all(func(x) -> bool: return x.ways.size() <= Neighbors.MOST_WAYS), "answered %d, ping %s" % [back, n.results()])
	check("strangers get no answer", told == 0, str(told)); check("still knows who's who", n.ask_about_host() in [0, 1, 2]); n.queue_free()
	print("garbage test: %d bad" % bad); get_tree().quit(bad)
