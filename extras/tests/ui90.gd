extends "res://extras/tests/ui81.gd"
# Menu pictures for 0.9.0: the impact grenade, the color wheel with its checkmark, the controller
# settings and what is owned on the Tokenz page. --out=/tmp/u90 --z=1.0
# Uses made-up progress in a folder for tests, see ProgressLab.


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	out = args.get("out", "/tmp/u90")
	for pair: Array in [["window_mode", 0], ["shadows", 1], ["quality", 1], ["antialiasing", 1], ["player_name", "Tester"], ["ui_scale", float(args.get("z", "1.0"))], ["news_seen", ProjectSettings.get_setting("application/config/version")], ["sights", {}], ["gear", {}], ["cosmetics", {}], ["volume", 0.0]]:
		Settings.values[pair[0]] = pair[1]
	Settings.apply()
	DirAccess.make_dir_recursive_absolute(out)
	ProgressLab.somebody_new()
	RenderingServer.render_loop_enabled = false
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await frames(20)
	ProgressLab.everything()
	MyCosmetics.pick_camo("jim", 3)
	MyCosmetics.pick_skin("rifle", 3)
	get_viewport().disable_3d = true

	press(main.menu, "Weapons")
	await frames(4)
	page()._show_person(0)
	page()._look_at(3)
	await frames(2)
	press(page(), "Impact")
	await frames(6)
	await shot("impact")
	page()._look_at(0)
	await frames(2)
	press(page(), "Red dot")
	await frames(4)
	if page()._own_swatch != null:
		page()._own_swatch.pressed.emit()
		await frames(6)
		await shot("wheel")
		var done := page().find_child("Done", true, false) as Button
		if done != null:
			done.pressed.emit()
			await frames(6)
			await shot("wheel_closed")
	else:
		print("no own colour swatch")
	page()._on_cancel()
	await frames(4)

	press(main.menu, "Settings")
	await frames(4)
	press(main.menu, "Controller")
	await frames(4)
	await shot("controller")
	get_tree().quit()
