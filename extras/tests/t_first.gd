extends Node
# How long the game stands still when a match begins: --map=creekside --frames=12. Prints every pause over 0.3 s.
var main: Node
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="): return a.get_slice("=", 1)
	return d
func _ready() -> void:
	main = load("res://main.tscn").instantiate(); add_child(main)
	Settings.put("host_port", 24791); Settings.put("player_name", "Tester")
	if arg("map", "") != "": Settings.put("host_off", "city" if arg("map", "") == "creekside" else "creekside")
	for i in 10: await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	main._start_game(main.Mode.PRACTICE)
	var last := Time.get_ticks_msec()
	var in_match := 0
	var was := ""
	while in_match < int(arg("frames", "12")) and Time.get_ticks_msec() - t0 < int(arg("limit", "240")) * 1000:
		await get_tree().process_frame
		var a := Time.get_ticks_msec()
		await RenderingServer.frame_post_draw
		var b := Time.get_ticks_msec()
		var c: Node = main.client
		var now: String = "no client" if c == null else ["idle", "connecting", "greeting", "PLAYING", "closed"][c.status]
		if a - last > 300 or b - a > 300 or now != was:
			print("%6.1f s: %5.1f s thinking, %5.1f s drawing, %s, pipelines %d" % [(b - t0) / 1000.0, (a - last) / 1000.0, (b - a) / 1000.0, now, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW)])
		was = now; last = b
		if now == "PLAYING": in_match += 1
	print("server alive: %s" % main._server_alive())
	main._end_match("")
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()
