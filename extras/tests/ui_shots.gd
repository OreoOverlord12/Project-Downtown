extends Node
var main: Node
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func snap(n: String) -> void:
	await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("/tmp/shots/u_%s.png" % n); print("shot ", n)
func _ready() -> void:
	main = load("res://main.tscn").instantiate(); add_child(main)
	for k in ["quality", "shadows", "antialiasing"]: Settings.values[k] = 0
	Settings.values["resolution"] = 360; Settings.values["look"] = 8; Settings.values["show_net"] = false; Settings.values["player_name"] = "Tester"; Settings.apply(); await wait(0.3)
	main.menu.show_join("I found the game, but couldn't get through to it. Try it the other way round: you host, and they join you."); await wait(0.5); await snap("join")
	Settings.put("host_bots", true); main._start_game(main.Mode.HOST)
	while main.client == null or main.client.status != GameClient.Status.PLAYING or main.overlay == null: await wait(0.2)
	await wait(0.6); await snap("picker")
	for i in main.overlay._swatches.size(): if i == 3: main.overlay._swatches[i].pressed.emit()
	await wait(1.5); await snap("picker2"); print("my look now ", main.client.my_look())
	main._close_overlay(); await wait(0.5); main._open_pause(); await wait(0.6); await snap("pause"); main._close_overlay()
	Settings.put("tag_size", 1.8); Settings.changed.emit(); await wait(0.5); await snap("tags_big"); Settings.put("tags", false); Settings.changed.emit(); await wait(0.4); await snap("tags_off")
	Settings.put("tags", true); Settings.put("tag_size", 1.0); print(NetLog.report()); main._quit()
