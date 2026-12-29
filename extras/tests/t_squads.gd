extends Node
# Squads without the internet: who leads, who follows, full squads, wrong codes, other versions, no connection. Then the
# host's side: the same team, places kept free, evening out the teams, votes. See also vote_test.sh and move_test.sh.
var bad := 0; var n := 0
func ok(what: String, good: bool) -> void: n += 1; bad += int(not good); print("  ok   " if good else "  FAIL ", what)
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
## A squad member whose message board is only this list.
class Friend extends Squad:
	static var everybody: Array[Friend] = []
	var online := true; var called := ""; var told := ""; var heard: Array[String] = []; var version := 0; var named := ""
	func _init(p_name: String) -> void: named = p_name; everybody.append(self); follow.connect(func(c: String) -> void: heard.append(c)); ended.connect(func(w: String) -> void: told = w)
	func connected() -> bool: return online
	func _process(dt: float) -> void:
		if online and state != State.NONE and _heard_boards == 0: _heard_boards = Time.get_ticks_msec(); if state == State.JOINING: _say("who")
		super(dt)
	func _say(kind: String) -> void:
		if me == null or not online: return
		me.name = named; var note := {"t": "squad", "k": kind, "from": me.id, "v": version if version > 0 else GameConst.NET_VERSION}
		if kind == "here": note.merge({"name": named, "turn": me.turn, "doing": me.doing, "game": me.game, "code": me.code, "map": me.map})
		for f in everybody: if f != self and f.code == code and f.online: f._on_note.call_deferred(JSON.parse_string(JSON.stringify(note)))
func friend(name: String) -> Friend: var f := Friend.new(name); add_child(f); return f
func names(f: Friend) -> String: return " ".join(f.members().map(func(m: Squad.Member) -> String: return m.name if m != f.me else f.named))
func person(sv: GameServer, team: int, squad := 0) -> GameServer.Player: var p := GameServer.Player.new(); p.id = sv._take_id(); p.name = "P%d" % p.id; p.team = team; p.squad = squad; sv.players[p.id] = p; return p
func teams(sv: GameServer) -> Array: return [sv.players.values().filter(func(p: GameServer.Player) -> bool: return p.team == 0).size(), sv.players.values().filter(func(p: GameServer.Player) -> bool: return p.team == 1).size()]
func _ready() -> void:
	print("among friends"); var a := friend("Ann"); a.make(); ok("a code with 6 letters: %s" % a.code, a.code.length() == 6 and a.i_lead() and a.party() == 1 and not a.has_company())
	var b := friend("Ben"); b.enter(a.code.to_lower() + " "); await wait(2.0); var c := friend("Cleo"); c.enter(a.code); await wait(2.2)
	ok("three of them, in order: %s | %s | %s" % [names(a), names(b), names(c)], names(a) == "Ann Ben Cleo" and names(b) == names(a) and names(c) == names(a)); ok("Ann leads, the party is 3", a.i_lead() and not b.i_lead() and a.party() == 3 and b.party() == 1)
	ok("all have the same number for the host, and it isn't the code", a.tag() == b.tag() and a.tag() == c.tag() and a.tag() != 0)
	a.tell(Squad.Doing.PLAYING, "game1", "K7PQ4", "city"); await wait(0.5); ok("both follow, once: %s %s" % [b.heard, c.heard], b.heard == ["K7PQ4"] and c.heard == ["K7PQ4"]); b.tell(Squad.Doing.PLAYING, "game1", "K7PQ4", "city"); await wait(0.4)
	ok("the party is 1 while they play", a.party() <= 2); a.tell(Squad.Doing.PLAYING, "game1", "K7PQ4", "creekside"); await wait(0.5); ok("another map isn't another match", b.heard.size() == 1 and c.heard.size() == 1)
	a.tell(Squad.Doing.PLAYING, "game2", "MM7QX", "city"); await wait(0.5); ok("but another match is: %s %s" % [b.heard, c.heard], b.heard.back() == "MM7QX" and c.heard.back() == "MM7QX")
	a.leave(); await wait(0.4); ok("Ann leaves, Ben leads: %s" % names(b), names(b) == "Ben Cleo" and b.i_lead() and not c.i_lead() and names(c) == names(b))
	c.online = false; b.me.doing = Squad.Doing.MENU; b._others[c.me.id].doing = Squad.Doing.MENU; b._others[c.me.id].seen_at -= 14000; await wait(1.6); ok("somebody whose internet is gone disappears: %s" % names(b), names(b) == "Ben")
	print("not getting in"); var d := friend("Dan"); d.enter("ZZZZZZ"); await wait(4.0); ok("a wrong code: '%s'" % d.told, d.told.begins_with("No squad found") and not d.active() and d.state == Squad.State.NONE)
	var e := friend("Eve"); e.online = false; e.enter(b.code); e._began -= 8000; await wait(1.4); ok("no internet: '%s'" % e.told, e.told.begins_with("No connection"))
	var f := friend("Flo"); f.version = 7; f.enter(b.code); await wait(0.3); var g := friend("Gus"); g.version = 0; g.enter(b.code); await wait(2.0); ok("another version isn't in it: %s" % names(b), not "Flo" in names(b) and "Gus" in names(b)); f.leave()
	var many: Array[Friend] = []
	for i in 6: var x := friend("F%d" % i); x.enter(b.code); many.append(x)
	await wait(2.4); ok("eight of them: %s" % names(b), b.members().size() == 8); var late := friend("Late"); late.enter(b.code); await wait(2.4); ok("the ninth: '%s'" % late.told, late.told == "That squad is full." and b.members().size() == 8)
	var turns := {}; for m in b.members(): turns[m.id] = m.turn
	ok("everybody agrees on who leads", many.all(func(x: Friend) -> bool: return x.leader().id == b.me.id))
	for bogus: Dictionary in [{}, {"t": "squad"}, {"t": "squad", "k": "here", "from": 5, "v": GameConst.NET_VERSION}, {"t": "squad", "k": "here", "from": "0123456789abcdef", "v": GameConst.NET_VERSION, "name": [1], "turn": "x", "doing": 99, "game": {}, "code": 4.5, "map": null}, {"t": "squad", "k": "bye", "from": "0123456789abcdef", "v": GameConst.NET_VERSION}, {"t": "squad", "k": 7, "from": "0123456789abcdee", "v": 1e300}]: b._on_note(bogus)
	ok("rubbish on the board does nothing: %d" % b.members().size(), b.members().size() == 8)

	for q: Array in [["K7PQ4X", "K7PQ4X"], [" k7pq4x\n", "K7PQ4X"], ["join my squad: K7PQ4X.", "K7PQ4X"], ["Come on, the code is \"K7PQ4X\" ok", "K7PQ4X"], ["", ""]]: ok("pasted '%s': %s" % [q[0].strip_edges(), SquadPanel._code_in(q[0])], SquadPanel._code_in(q[0]) == q[1])
	print("at the host"); var sv := GameServer.new(); add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.bots = false; o.port = 24700 + randi() % 90; o.team_size = 8; await sv.start(o); sv.set_physics_process(false); sv.set_process(false)
	person(sv, 0); var t := sv._team_for(55, 3); ok("three friends come: the other team, 2 places are kept (%d, %d)" % [t, sv.held_seats()], t == 1 and sv.held_seats() == 2 and sv.held_seats(55) == 0); person(sv, t, 55)
	ok("strangers go to the smaller team, with the kept places counted: %d" % sv._smaller_team(0), sv._smaller_team(0) == 0)
	t = sv._team_for(55, 1); ok("the second one", t == 1 and sv.held_seats() == 1); person(sv, t, 55); t = sv._team_for(55, 1); ok("the third one, nothing is kept any more", t == 1 and sv.held_seats() == 0); person(sv, t, 55)
	t = sv._team_for(55, 1); ok("a fourth one comes later: same team", t == 1); person(sv, t, 55); sv.players.clear()
	for i in 5: person(sv, 0)
	for i in 3: person(sv, 1)
	t = sv._team_for(77, 5); ok("five friends, 3 and 5 are taken: where they fit", t == 1 and sv.held_seats() == 4); sv._held[77].until = 0; ok("and after a while nobody waits for them", sv.held_seats() == 0)
	sv.players.clear(); for i in 8: person(sv, 1, 9 if i < 3 else 0)
	person(sv, 0); t = sv._team_for(9, 1); ok("their team is full: the other one", t == 0); sv.players.clear()
	for i in 12: person(sv, 0, 5 if i < 4 else 0)
	for i in 4: person(sv, 1)
	sv._even_out(8); ok("a smaller map: %s, and friends stay together" % [teams(sv)], teams(sv) == [8, 8] and sv.players.values().filter(func(p: GameServer.Player) -> bool: return p.squad == 5 and p.team == 0).size() == 4)
	sv.players.clear()
	print("squads: %d checks, %d failed" % [n, bad]); get_tree().quit(1 if bad > 0 else 0)
