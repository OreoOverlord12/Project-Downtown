extends Node
# What's new pages and the lights in the real menu. --pics takes pictures
var main: Node; var fails := 0; var pics := false
func ok(w: String, c: bool) -> void: fails += int(not c); print(("ok   " if c else "FAIL ") + w)
func frames(n: int) -> void: for i in n: await get_tree().process_frame
func btn(t: String) -> Button:
	for b: Button in main.menu._holder.find_children("*", "Button", true, false): if b.text == t: return b
	return null
func has(t: String) -> bool: return main.menu._holder.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return t in l.text)
func shot(n: String) -> void:
	if not pics: return
	await frames(2); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("/tmp/shots/news_%s.png" % n); print("shot ", n)
func fresh(seen: String) -> void:
	if main != null: main.queue_free(); await frames(3)
	Settings.put("news_seen", seen); main = load("res://main.tscn").instantiate(); add_child(main); await frames(4)
func _ready() -> void: pics = "--pics" in OS.get_cmdline_user_args(); go.call_deferred()
func go() -> void:
	var list := News.all(); ok("every page is complete, in order, newest is this version", str(list[-1].version) == Updater.mine() and range(1, list.size()).all(func(i: int) -> bool: return Updater.is_newer(list[i].version, list[i - 1].version)))
	ok("season", ChristmasLights.is_season(12, 25) and ChristmasLights.is_season(1, 6) and not ChristmasLights.is_season(1, 7) and not ChristmasLights.is_season(11, 30))
	var n := list.size(); await fresh(list[-2].version); ok("coming from the last version: opens on this one", main.menu._page == "news" and has(list[-1].title) and btn("Done") != null); await shot("one")
	btn("Previous").pressed.emit(); await frames(3); ok("back one", has(list[-2].title)); btn("Next").pressed.emit(); await frames(2); btn("Done").pressed.emit(); await frames(3)
	ok("home, and remembered", main.menu.on_home() and Settings.text("news_seen") == Updater.mine()); await shot("home")
	Settings.load_file(); ok("saved to disk", Settings.text("news_seen") == Updater.mine())
	await fresh(Updater.mine()); ok("not again next time", main.menu.on_home())
	await fresh(list[-4].version); ok("three updates: starts at the first of them, 1 of 3", has(list[-3].title) and has("1 of 3")); await shot("three")
	btn("Next").pressed.emit(); await frames(2); ok("2 of 3", has("2 of 3") and has(list[-2].version)); btn("X").pressed.emit(); await frames(3); ok("X closes all of it", main.menu.on_home() and News.first_unseen() < 0)
	btn("What's new").pressed.emit(); await frames(3); ok("button opens the newest", has("%d of %d" % [n, n])); for i in n - 1: btn("Previous").pressed.emit(); await frames(2)
	ok("all the way to 0.1.0", has("The first one") and btn("Previous").disabled); await shot("first")
	var e := InputEventAction.new(); e.action = "ui_cancel"; e.pressed = true; Input.parse_input_event(e); await frames(4); ok("Esc closes", main.menu.on_home())
	main.menu.show_settings(); await frames(4); await shot("settings"); main.menu.show_stats(); await frames(8); await shot("stats"); main.menu.show_host(); await frames(4); await shot("host")
	# every page has to fit in a small window, with big menu text too
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(800, 600)]:
		for big in [1.0, 1.5]:
			Settings.put("ui_scale", big); Settings.apply(); get_window().size = size; await frames(5); main.menu.show_home(); await frames(3); var room := get_viewport().get_visible_rect().size; var bad := ""
			for i in range(-2, n):
				if i == -2: main.menu.show_no_answer(true); await frames(3)
				if i == -1: main.menu.show_no_answer(false); await frames(3)
				if i >= 0: main.menu._open_news(i); await frames(3)
				for b: Button in main.menu._holder.find_children("*", "Button", true, false): if not Rect2(Vector2.ZERO, room).grow(1).encloses(b.get_global_rect()): bad += "%d:%s " % [i, b.text]
			ok("fits at %s, text x%.1f %s" % [size, big, bad], bad == "")
	print("failed: ", fails); get_tree().quit()
