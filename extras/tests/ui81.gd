extends Node
const ProgressLab := preload("res://extras/tests/progress_lab.gd")
# Pictures of everything that came with 0.8.1. --what=weapons,buy,info,picker,stats,settings,help --who=0 --z=1.0 (menu size) --own=all|0|2450 --out=/tmp/u81
# Uses made-up progress in a folder for tests, see ProgressLab. Nothing of the player's own is touched.
var args := {}; var main: Node; var n := 0; var out := "/tmp/u81"
func frames(k: int) -> void: for i in k: await get_tree().process_frame
func shot(what: String) -> void:
	RenderingServer.render_loop_enabled = true; await frames(3); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [out, n, what]); n += 1; RenderingServer.render_loop_enabled = false
func button(root: Node, t: String) -> Button:
	for b: Button in root.find_children("*", "Button", true, false):
		if not b.is_visible_in_tree(): continue
		if b.text == t: return b
		for l: Label in b.find_children("*", "Label", true, false): if l.text == t: return b
	print("no button ", t); return null
func press(root: Node, t: String) -> void:
	var b := button(root, t); if b != null: b.pressed.emit()
func page() -> WeaponsPage: return main.menu.find_children("*", "WeaponsPage", true, false)[0]
func _ready() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	out = args.get("out", out); var who := int(args.get("who", "0"))
	for pair: Array in [["window_mode", 0], ["shadows", 1], ["quality", 1], ["antialiasing", 1], ["player_name", "Tester"], ["ui_scale", float(args.get("z", "1.0"))], ["news_seen", ProjectSettings.get_setting("application/config/version")], ["sights", {}], ["gear", {}], ["cosmetics", {}], ["volume", 0]]: Settings.values[pair[0]] = pair[1]
	Settings.apply(); DirAccess.make_dir_recursive_absolute(out); ProgressLab.somebody_new(); RenderingServer.render_loop_enabled = false; main = load("res://main.tscn").instantiate(); add_child(main); await frames(20)
	var own := String(args.get("own", "all")); var d: Dictionary = Progress.data.duplicate(true); d.characters = true
	if own == "all": for i in Catalog.all(): d.owned[i.id] = {"how": "gift", "price": 0, "when": 1}
	else: d.earned += int(own)
	ProgressLab.put(d); var what := String(args.get("what", "weapons")).split(","); get_viewport().disable_3d = true
	if "weapons" in what:
		press(main.menu, "Weapons"); await frames(4); page()._show_person(who); await frames(2)
		for place in String(args.get("place", "0,1,2,3")).split(","):
			page()._look_at(int(place)); await frames(4); await shot("w%s" % place)
			for c in String(args.get("click", "")).split("|", false):
				for b: Button in page()._rows.find_children("*", "Button", true, false):
					if b.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == c): b.pressed.emit(); await frames(4); await shot("w%s_%s" % [place, c.replace(" ", "")]); break
		if "buy" in what: press(page(), "Buy"); await frames(4); await shot("ask"); press(page(), "Buy")
	if args.has("book"): # pages of t_balance.gd, so that the Stats page has something to show
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LogBook.FOLDER)); var k := 0
		for f in DirAccess.get_files_at(String(args.book).get_base_dir()):
			if f.begins_with(String(args.book).get_file() + "_0"): var q := FileAccess.get_file_as_string(String(args.book).get_base_dir() + "/" + f); k += 1; var w := FileAccess.open("%s/2026-12-%02d_12-00-00_%d.json" % [LogBook.FOLDER, k, k], FileAccess.WRITE); w.store_string(q); w.close()
	if "info" in what or "picker" in what: main.menu.visible = false
	if "info" in what:
		var p := ClassInfo.create(ClassDef.load_all()[who]); add_child(p); await frames(4); await shot("info"); p.queue_free()
	if "picker" in what:
		var p := ClassPicker.create(ClassDef.load_all(), 0, who, 2); add_child(p); await frames(6); await shot("picker"); p.queue_free()
	main.menu.visible = true
	if "stats" in what:
		press(main.menu, "Stats"); await get_tree().create_timer(1.5).timeout; await frames(6); if args.has("bots"): press(main.menu, "Bots"); await get_tree().create_timer(1.0).timeout; await frames(3)
		await shot("stats")
		for t in String(args.get("tabs", "Weapons,Kills,Tokenz")).split(","): press(main.menu, t); await get_tree().create_timer(1.2).timeout; await frames(6); await shot("stats_" + t)
	if "settings" in what:
		main.menu.show_home(); await frames(3); press(main.menu, "Settings"); await frames(4)
		for t in String(args.get("tabs", "Controls")).split(","): press(main.menu, t); await frames(4); await shot("settings_" + t)
	print("ok ", n); get_tree().quit()
