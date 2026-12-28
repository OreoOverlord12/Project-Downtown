extends "res://extras/tests/ui81.gd"
# Menu pictures for 0.10.0: picking the map for practice and for hosting. --out=/tmp/u100 --z=1.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	out = args.get("out", "/tmp/u100")
	for pair: Array in [["window_mode", 0], ["shadows", 1], ["quality", 1], ["antialiasing", 1], ["player_name", "Tester"], ["ui_scale", float(args.get("z", "1.0"))], ["news_seen", ProjectSettings.get_setting("application/config/version")], ["host_map", "city"], ["volume", 0.0]]:
		Settings.values[pair[0]] = pair[1]
	Settings.apply()
	DirAccess.make_dir_recursive_absolute(out)
	ProgressLab.somebody_new()
	RenderingServer.render_loop_enabled = false
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await frames(20)
	ProgressLab.everything()
	get_viewport().disable_3d = true
	await shot("menu")
	press(main.menu, "Practice against bots")
	await frames(6)
	await shot("practice_city")
	for o: OptionButton in main.menu.find_children("*", "OptionButton", true, false):
		if o.item_count == MapList.all().size() and o.is_visible_in_tree() and o.get_item_text(1) == "Creekside":
			o.select(1)
			o.item_selected.emit(1)
	await frames(6)
	print("map now ", Settings.text("host_map"))
	await shot("practice_creekside")
	main.menu.show_host()
	await frames(6)
	await shot("host_creekside")
	main.menu.show_join()
	await frames(6)
	await shot("join")
	get_tree().quit()
