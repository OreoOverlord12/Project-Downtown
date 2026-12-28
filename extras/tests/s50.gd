extends Node
# Pictures of the Stats page. --acts=classes,kills,heat,... --scale=1.0
var main: Node; var page: StatsPage
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + k + "="): return a.substr(a.find("=") + 1)
	return d
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/%s%s.png" % [arg("tag", ""), n]); print("shot ", n)
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func tab(i: int) -> void:
	StatsPage._tab = i; page._draw_tabs(); page._redraw(); await settle()
func settle() -> void:
	for i in 3: await get_tree().process_frame
	while page._step != StatsPage.Step.READY or (page._heat != null and page._heat_at < page._chosen.size()): await get_tree().process_frame
	for i in 3: await get_tree().process_frame
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/shots"); Settings.values["window_mode"] = 0; Settings.values["shadows"] = 0; Settings.values["quality"] = 0; Settings.values["resolution"] = 240; Settings.values["antialiasing"] = 0; Settings.values["ui_scale"] = float(arg("scale", "1.0")); Settings.values["player_name"] = "Tester"
	main = load("res://main.tscn").instantiate(); add_child(main); await wait(0.5)
	if "home" in arg("acts", ""): await shot("home")
	main.menu.show_stats(); page = main.menu._holder.get_child(0); var t := Time.get_ticks_msec(); await settle(); print("open after ", Time.get_ticks_msec() - t, " ms, pages ", page._pages.size())
	for a in arg("acts", "classes,kills,heat,players").split(","):
		match a:
			"classes": await tab(0); await shot("classes")
			"kills": await tab(1); await shot("kills")
			"heat": StatsPage._floor = 0; StatsPage._show = HeatMap.Show.TIME; StatsPage._class = -1; t = Time.get_ticks_msec(); await tab(2); print("heat after ", Time.get_ticks_msec() - t); await shot("heat")
			"paths": StatsPage._show = HeatMap.Show.PATHS; await tab(2); page._view._point(Vector2(0, 2)); await shot("paths")
			"up": StatsPage._floor = 1; StatsPage._show = HeatMap.Show.TIME; await tab(2); page._view._point(Vector2(22, 10)); await shot("up")
			"deaths": StatsPage._floor = 0; StatsPage._show = HeatMap.Show.DEATHS; await tab(2); await shot("deaths")
			"killmap": StatsPage._floor = 0; StatsPage._show = HeatMap.Show.KILLS; StatsPage._class = 3; await tab(2); await shot("killmap")
			"players": await tab(3); await shot("players")
			"bots": StatsPage._who = LogStats.Who.BOTS; page._draw_filters(); await tab(0); await shot("bots"); await tab(1); await shot("bots_kills"); StatsPage._class = -1; StatsPage._show = HeatMap.Show.TIME; await tab(2); await shot("bots_heat"); StatsPage._who = LogStats.Who.PEOPLE; page._draw_filters()
			"one": StatsPage._code = page._stats.people.keys()[0]; page._draw_filters(); await tab(0); await shot("one"); StatsPage._code = ""; page._draw_filters()
			"save": page._on_save(); await wait(0.3); await shot("save")
	main._quit()
