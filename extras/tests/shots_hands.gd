extends "res://extras/tests/shots_093.gd"
# Any gun in the hands in a real match, and on another player: --class=4 --slot=1 --gun=smg_old --out=folder
func put(all: Dictionary) -> void: for k: String in all: Settings.values[k] = all[k]
func _ready() -> void:
	out = arg("out", "/tmp/sgg"); DirAccess.make_dir_recursive_absolute(out); var cls := int(arg("class", "4"))
	put({"window_mode": 0, "quality": 0, "shadows": 0, "antialiasing": 0, "resolution": 720, "player_name": "Tester", "news_seen": "99", "host_score": 0, "host_minutes": 0, "host_bot_fill": 2, "host_off": "creekside", "host_last": "", "ui_scale": 1.0, "host_who": 0, "minimap": true})
	main = load("res://main.tscn").instantiate(); add_child(main); await wait(1.0); preload("res://extras/tests/progress_lab.gd").everything()
	quick = true; RenderingServer.render_loop_enabled = false; main._start_game(main.Mode.PRACTICE); var t := Time.get_ticks_msec()
	while (main.client == null or main.client.status != GameClient.Status.PLAYING or not main.overlay is ClassPicker) and Time.get_ticks_msec() - t < 90000: await wait(0.2)
	await wait(1.0); var c: GameClient = main.client; var i := range(c.defs[cls].secondaries.size()).filter(func(n: int) -> bool: return c.defs[cls].secondaries[n].model == arg("gun", "smg_old"))
	print("gun is choice ", i); (main.overlay as ClassPicker)._select(cls); (main.overlay as ClassPicker)._go(); await wait(2.0)
	var e := InputEventKey.new(); e.physical_keycode = KEY_2; e.keycode = KEY_2; e.pressed = true; Input.parse_input_event(e); await wait(1.2); print("holding ", c.kit.weapon(c.state.slot).display_name, ", sprint ", c.kit.sprint_speed); await shot("1_hands")
	main._quit()
