extends Node
var main: Node
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/%s.png" % n)
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func _ready() -> void:
	main = load("res://main.tscn").instantiate(); add_child(main)
	Settings.values["shadows"] = 1; Settings.values["class_index"] = 0; Settings.values["render_scale"] = 0.7; Settings.values["player_name"] = "Tester"; Settings.values["host_bots"] = false; Settings.values["host_port"] = 24790
	await wait(0.5); main._start_game(false)
	while main.client == null or main.client.status != GameClient.Status.PLAYING or not main.client.alive or main.hud == null: await wait(0.2)
	main._close_overlay()
	var c: GameClient = main.client
	await wait(4.0)
	c.host_state = RouterHelper.State.NO_ROUTER; c.host_address = "203.0.113.7:24777"; c.host_info_changed.emit(); await wait(0.5); await shot("i1_toast")
	main._open_pause(); await wait(0.6); await shot("i2_pause")
	var f: LineEdit = main.overlay.find_children("*", "LineEdit", true, false)[1]; f.text = "198.51.100.4:51820"
	for b: Button in main.overlay.find_children("*", "Button", true, false): if b.text == "Let them in": b.pressed.emit()
	await wait(0.4); await shot("i3_letin")
	main.overlay._show_settings(); await wait(0.6); await shot("i4_settings")
	main._quit()
