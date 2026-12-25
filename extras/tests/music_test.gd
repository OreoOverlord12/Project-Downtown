extends Node
# Which tune plays when, and does the slider work?
func say(t: String) -> void:
	print(t, ": tune '", Sfx._tune, "' ", Sfx._music.map(func(p: AudioStreamPlayer) -> String: return "-" if p.stream == null else "%s %s %.1f dB at %.1f s loop %s" % [p.stream.resource_path.get_file(), "on" if p.playing else "off", p.volume_db, p.get_playback_position(), p.stream.loop]))
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func _ready() -> void:
	Settings.values["shadows"] = 0; Settings.values["quality"] = 0; Settings.values["resolution"] = 360; var main: Node = load("res://main.tscn").instantiate(); add_child(main); await wait(4.0); say("menu")
	Settings.put("music", 0.0); await wait(0.6); say("slider at 0"); Settings.put("music", 1.0); await wait(0.6); say("slider at 100%"); Settings.put("music", 0.6)
	main._start_game(main.Mode.PRACTICE); while main.client == null or main.client.status != GameClient.Status.PLAYING or main.hud == null: await wait(0.3)
	await wait(4.0); say("match"); main._end_match(""); await wait(4.0); say("menu again"); main._quit()
