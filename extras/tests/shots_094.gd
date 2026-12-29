extends "res://extras/tests/shots_093.gd"
# Custom Match, minimap, squad marks, the kill message. --out=folder [--map=creekside] [--menus=0]
class Pinger:
	extends Node
	var c: GameClient
	func _process(_d: float) -> void:
		if not is_instance_valid(c): return
		var n := 0
		for r: RemotePlayer in c.remotes.values():
			if r.team == c.my_team(): continue
			r.shown_flags |= Protocol.F_MARKED; n += 1
			if n < 4: r.shown = true; r.shown_pos = c.state.pos + Vector3(4.0 * n, 0, -5.0 + 2.0 * n) # close enough for the minimap
func put(all: Dictionary) -> void: for k: String in all: Settings.values[k] = all[k]
func _ready() -> void:
	out = arg("out", "/tmp/s94"); DirAccess.make_dir_recursive_absolute(out); var id := arg("map", "creekside")
	put({"window_mode": 0, "quality": 0, "shadows": 0, "antialiasing": 0, "resolution": int(arg("res", "360")), "player_name": "Tester", "news_seen": "99", "host_score": 0, "host_score_creekside": 0, "host_minutes": 0, "host_bot_fill": 8, "host_bot_fill_creekside": 12, "host_team_size_creekside": 12, "host_off": "city" if id != "city" else "creekside", "host_last": "", "ui_scale": float(arg("scale", "1.0")), "host_who": 0, "fps_limit": 0, "minimap": true, "minimap_shape": 0, "minimap_turns": false, "minimap_size": 200.0})
	main = load("res://main.tscn").instantiate(); add_child(main); await wait(1.0); preload("res://extras/tests/progress_lab.gd").everything(); var m: MainMenu = main.menu
	if arg("menus", "1") == "1":
		m.show_home(); await wait(0.3); await shot("1_home"); m.show_custom(); await wait(0.5)
		for q: Array in [["a1", "Moose's game", "creekside", 11, 32, "K7PQ4"], ["a2", "Kazoo the Third's game", "city", 3, 16, "K7PQ3"], ["a3", "Waffles's game", "city", 16, 16, "K7PQ9"]]: m._browser._on_card({"game": q[0], "name": q[1], "place": MapList.of(q[2]).path, "people": q[3], "seats": q[4], "code": q[5], "gen": 0})
		m._lan_games["x"] = {"ip": "192.168.1.5", "port": 24777, "name": "Bagel's game", "people": 2, "seats": 16, "game": "zz", "map": "City", "seen": Time.get_ticks_msec() + 9000}
		await wait(1.8); await shot("2_join"); m.show_host(); await wait(0.4); await shot("3_host")
	quick = true; RenderingServer.render_loop_enabled = false; main._start_game(main.Mode.PRACTICE); var t := Time.get_ticks_msec()
	while (main.client == null or main.client.status != GameClient.Status.PLAYING or not main.overlay is ClassPicker) and Time.get_ticks_msec() - t < 90000: await wait(0.2)
	await wait(1.0); main.overlay.deployed.emit(1); await wait(6.0); var c: GameClient = main.client; print("in on ", c.map_path, " alive ", c.alive, " roster ", c.roster.size())
	c.pitch = -0.12; c.mark_for_squad(); await wait(0.5); print("marks ", c.squad_marks.size())
	var p := Pinger.new(); p.c = c; p.process_priority = 5000; add_child(p); await wait(0.3)
	c.kill_confirmed.emit("Waffles"); c.assisted.emit("Moose"); await shot("4_circle")
	put({"minimap_shape": 1, "minimap_turns": true, "minimap_size": 300.0}); c.mark_for_squad(); c.kill_confirmed.emit("Waffles"); await wait(0.4); await shot("5_square_turns")
	put({"minimap_shape": 0, "minimap_size": 160.0}); await wait(0.2); await shot("6_small_turns"); c.mark_for_squad(); await wait(0.4); c.yaw += 2.6; await wait(0.3); await shot("7_mark_behind"); put({"minimap": false}); await wait(0.2); await shot("8_off")
	main._quit()
