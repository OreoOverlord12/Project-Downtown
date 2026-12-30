extends Node
var main: Node
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func labels() -> String: return " | ".join(main.menu.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text.replace("\n", " / ")).filter(func(t: String) -> bool: return t != ""))
func _ready() -> void:
	Engine.max_fps = 60
	main = load("res://main.tscn").instantiate(); add_child(main); await wait(0.3)
	var act := OS.get_cmdline_user_args()[1].trim_prefix("--do=")
	Settings.put("player_name", act.capitalize()); Settings.put("host_bots", false); Settings.put("host_port", 24777); Settings.put("host_off", "city" if act == "serve" else "creekside")
	if act == "serve":
		main._serve_only(); await wait(9.0); print("[serve] ", labels()); main._stop_server(); main._open_menu(); await wait(0.3); print("[serve] stopped, page=", main.menu._page)
	else:
		main.menu.show_join(); await wait(2.5); print("[find] games found: ", main.menu._lan_games)
		var b: Array = main.menu._lan_list.find_children("*", "Button", true, false); print("[find] buttons: ", b.map(func(x: Button) -> String: return x.text))
		if b.size() > 0: (b[0] as Button).pressed.emit(); await wait(2.0); print("[find] playing: ", main.client != null and main.client.alive, " on '", main.client.server_name if main.client else "", "', map ", main.client.map.display_name if main.client != null and main.client.map != null else "none")
	get_tree().quit()
