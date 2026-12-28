extends Node
# Real matches through the real menus: what ends up in the logbook? Works without a window.
var main: Node; var fails := 0
func ok(what: String, good: bool) -> void:
	print("  ", "ok   " if good else "FAIL ", what); if not good: fails += 1
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func pages() -> Array:
	var out := []
	for f in LogBook.files(): out.append(JSON.parse_string(FileAccess.get_file_as_string(f)))
	return out
func drive(g: GameClient, c: PlayerCmd) -> void: c.move_y = 127; g.yaw += 0.012; c.buttons = PlayerCmd.FIRE if (g.seq / 20) % 3 == 0 else 0
func play(goal: int) -> void:
	main._practice_port = 45100 + randi() % 300; main._token = "x"; main._mode = main.Mode.PRACTICE; main.server = GameServer.new(); main.add_child(main.server); var o: GameServer.Options = main._options(); o.score_limit = goal; main.server.start(o); main._connect_to("127.0.0.1", o.port, "x")
	while main.client.status != GameClient.Status.PLAYING or main.overlay == null: await wait(0.1)
	main.client.input_override = drive; main.overlay.deployed.emit(2)
	while not main.client.alive: await wait(0.1)
func _ready() -> void:
	for f in LogBook.files(): DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Settings.values["window_mode"] = 0; Settings.values["shadows"] = 0; Settings.values["quality"] = 0; Settings.values["antialiasing"] = 0; Settings.values["player_name"] = "Tester"
	main = load("res://main.tscn").instantiate(); add_child(main); await wait(0.5)
	print("the usual way: Practice in the menu, with the server as its own program"); main.menu.practice.emit(); while main.client == null or main.client.status != GameClient.Status.PLAYING or main.overlay == null: await wait(0.1)
	main.client.input_override = drive; main.overlay.deployed.emit(0); await wait(26.0); ok("nothing saved while it goes on, or only the page of this match: %d" % pages().size(), pages().size() <= 1); main._end_match(""); await wait(0.5); var p := pages()
	ok("one page after leaving: %d, %s, %.0f s, over %s" % [p.size(), p[0].mode if p else "", p[0].seconds if p else 0.0, p[0].over if p else ""], p.size() == 1 and p[0].mode == "practice" and not p[0].over and p[0].seconds > 20)
	print("a short look: no page"); await wait(1.6); await play(50); await wait(6.0); main._end_match(""); await wait(0.5); ok("still one: %d" % pages().size(), pages().size() == 1)
	print("a match that ends, then the next one"); await wait(0.5); await play(7); var t := 0.0; while main.client.phase != Protocol.Phase.ENDED and t < 160.0: await wait(0.25); t += 0.25
	var sv: GameServer = main.server; var won := sv.winner; await wait(2.5); p = pages(); var last: Dictionary = p[-1]; ok("saved right after the end (%.0f s): over %s, winner %s = %d, kills %d of %d" % [t, last.over, last.winner, won, last.deaths.filter(func(d: Array) -> bool: return d[1] >= 0).size(), sv.scores[0] + sv.scores[1]], p.size() == 2 and last.over and int(last.winner) == won and last.deaths.filter(func(d: Array) -> bool: return d[1] >= 0).size() == sv.scores[0] + sv.scores[1])
	var me: Array = last.players.filter(func(q: Array) -> bool: return q[0] != ""); ok("only my code: %s" % [me], me.size() == 1 and me[0][0] == PlayerCode.mine())
	while main.client.phase == Protocol.Phase.ENDED: await wait(0.2)
	await wait(24.0); print("restarting it halfway"); main.client.restart_match(); await wait(1.0); p = pages(); ok("the cut-off match has its own page: %d, over %s, %.0f s" % [p.size(), p[-1].over, p[-1].seconds], p.size() == 3 and not p[-1].over)
	await wait(24.0); print("changing sides, then quitting the program"); main.client.choose_team(1 - main.client.my_team()); await wait(3.0); var team: int = main.client.my_team(); main._quitting = false; main._drop_client(); LogBook.wait(); p = pages(); last = p[-1]
	ok("saved on the way out: %d pages, %.0f s" % [p.size(), last.seconds], p.size() == 4); ok("my side at the end: %d" % team, last.players.filter(func(q: Array) -> bool: return q[0] != "")[0][1] == team)
	ok("every match has another key", p.map(func(q: Dictionary) -> String: return q.match).size() == 4 and {p[0].match: 1, p[1].match: 1, p[2].match: 1, p[3].match: 1}.size() == 4)
	var all := ""; for f in LogBook.files(): all += FileAccess.get_file_as_string(f)
	ok("no names in any of them", not all.contains("Tester") and not all.contains("[bot]")); print("failed: ", fails); main._stop_server(); await wait(0.3); get_tree().quit()
