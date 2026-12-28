extends Node
# Betas: which versions count, what the lists may offer, the backup, the page in Settings. --pics=folder takes pictures
var main: Node; var fails := 0; var pics := ""
func ok(w: String, c: bool) -> void: fails += int(not c); print(("ok   " if c else "FAIL ") + w)
func frames(n: int) -> void: for i in n: await get_tree().process_frame
func btn(t: String) -> Button:
	for b: Button in main.find_children("*", "Button", true, false): if b.text == t and b.is_visible_in_tree(): return b
	return null
func has(t: String) -> bool: return main.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return t in l.text and l.is_visible_in_tree())
func shot(n: String) -> void:
	if pics == "": return
	await frames(4); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pics, n]); print("shot ", n)
func be(v: String) -> void: ProjectSettings.set_setting("application/config/version", v)
func list(v: String, file := "update.zip") -> PackedByteArray:
	var one := {"file": file, "size": 5000000, "sha256": "a".repeat(64)}
	return JSON.stringify({"version": v, "linux": one, "windows": one}).to_utf8_buffer()
func offer(v: String) -> Updater.Offer: var o := Updater.Offer.new(); o.version = v; o.size = 171000000; return o
func write(path: String, text: String) -> void: DirAccess.make_dir_recursive_absolute(path.get_base_dir()); var f := FileAccess.open(path, FileAccess.WRITE); f.store_string(text); f.close()
func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--pics="): pics = a.trim_prefix("--pics=")
	go.call_deferred()
func go() -> void:
	var real := About.version()
	ok("which ones are betas", ["0.9.90", "0.9.91", "0.10.90", "0.9.90.1", "1.0.99"].all(About.is_beta) and not ["0.9.2", "0.10.0", "0.9.9", "0.8", "1.0.0", "0.10.0.1", "0.90.1"].any(About.is_beta))
	ok("order: 0.9.2 < 0.9.5 < 0.9.90 < 0.9.91 < 0.10.0", Updater.is_newer("0.9.90", "0.9.5") and Updater.is_newer("0.9.91", "0.9.90") and Updater.is_newer("0.10.0", "0.9.91"))
	ok("normal versions keep their number for matchmaking", GameConst.NET_VERSION == GameConst.PROTOCOL_VERSION + (30000 if About.is_beta() else 0) and GameConst.PROTOCOL_VERSION + 30000 < 65536)
	var u := Updater.new(); add_child(u); ok("the one in this game", Updater.live == u)
	# what a list may offer
	ok("a beta on the normal page is ignored", u._read_list(list("0.9.90"), false) == null); ok("a normal one on the beta page is ignored", u._read_list(list("0.9.5"), true) == null)
	ok("both are read from their own page", u._read_list(list("0.9.90"), true).version == "0.9.90" and u._read_list(list("0.9.5"), false).version == "0.9.5")
	ok("strange file names are ignored", u._read_list(list("0.9.90", "../x.zip"), true) == null and u._read_list(list("0.9.90", "x.exe"), true) == null); ok("rubbish", u._read_list("hello".to_utf8_buffer(), true) == null and u._read_list("[1]".to_utf8_buffer(), true) == null)
	var S := Updater.BetaState
	be("0.9.2"); u.latest = offer("0.9.2"); u._read_beta([0, 200, [], list("0.9.90")]); ok("0.9.2 can get 0.9.90", u.beta_state == S.THERE and u.offer_for(Updater.Get.BETA) == u.beta and u.offer_for(Updater.Get.NORMAL) == null and u.offer_for(Updater.Get.UPDATE) == null)
	u._read_beta([0, 404, [], PackedByteArray()]); ok("no beta yet", u.beta_state == S.NONE and u.beta == null); u._read_beta([2, 0, [], PackedByteArray()]); ok("no internet", u.beta_state == S.NO_ANSWER); u._read_beta([0, 500, [], PackedByteArray()]); ok("GitHub has trouble", u.beta_state == S.NO_ANSWER)
	u.latest = offer("0.10.0"); u._read_beta([0, 200, [], list("0.9.92")]); ok("betas from before the finished version are over", u.beta_state == S.NONE)
	be("0.9.91"); u.latest = offer("0.9.2"); u._read_beta([0, 200, [], list("0.9.91")]); ok("this is the newest beta, and there's a way back", u.beta_state == S.NONE and u.offer_for(Updater.Get.NORMAL).version == "0.9.2")
	# news after coming back
	be("0.9.2"); Settings.put("news_seen", "0.9.90"); ok("back from a beta: nothing old pops up", News.first_unseen() == -1 and Settings.text("news_seen") == "0.9.2")
	be("0.9.1"); Settings.put("news_seen", "0.9.90"); News.first_unseen(); be(real); ok("... and the next version's page still shows", Settings.text("news_seen") == "0.9.1" and News.first_unseen() >= 0); Settings.put("news_seen", real)
	# the backup
	Progress.reset(); Progress.data.earned = 1234; Progress._keep(func(d: Dictionary) -> void: d.earned = 1234); Settings.put("fov", 91.0); Settings.binds["jump/0"] = ["k:J"]
	write(LogBook.FOLDER + "/zz_one.test", "one"); write("user://testing/logs/big.log", "x"); ok("backup made", BetaBackup.make() and BetaBackup.is_there() and absi(BetaBackup.when() - int(Time.get_unix_time_from_system())) < 5)
	ok("it has everything in it", BetaBackup.progress().get("earned") == 1234 and FileAccess.file_exists(BetaBackup.FOLDER + "/settings.cfg") and FileAccess.file_exists(BetaBackup.FOLDER + "/logbook/zz_one.test") and not DirAccess.dir_exists_absolute(BetaBackup.FOLDER + "/logs"))
	Progress._keep(func(d: Dictionary) -> void: d.earned = 9000); Settings.put("fov", 110.0); Settings.binds = {}; Settings.save_file(); DirAccess.remove_absolute(LogBook.FOLDER + "/zz_one.test"); write(LogBook.FOLDER + "/zz_two.test", "two")
	var kept := ProgressFile.stashes(Progress.RESTORES).size(); ok("restored", BetaBackup.restore()); ok("progress and settings are back", Progress.data.earned == 1234 and Settings.num("fov") == 91.0 and Settings.binds.get("jump/0") == ["k:J"])
	ok("the stats have both matches", FileAccess.file_exists(LogBook.FOLDER + "/zz_one.test") and FileAccess.file_exists(LogBook.FOLDER + "/zz_two.test")); ok("what was there before is kept as a file", ProgressFile.stashes(Progress.RESTORES).size() == kept + 1)
	Progress._keep(func(d: Dictionary) -> void: d.earned = 2000); ok("a second one replaces it", BetaBackup.make() and BetaBackup.progress().earned == 2000 and not DirAccess.dir_exists_absolute(BetaBackup.FOLDER + ".new"))
	write("user://testing/logbook_blocked", "x"); var folder := BetaBackup.FOLDER; BetaBackup.FOLDER = "user://testing/logbook_blocked/no"; ok("no room for a backup: says so", not BetaBackup.make()); u.latest = offer("0.9.2"); u.beta = offer("0.9.90"); var said := [""]; u.failed.connect(func(w: String) -> void: said[0] = w)
	be("0.9.2"); u.start(Updater.Get.BETA); ok("... and nothing is downloaded", said[0] == Updater.NO_BACKUP and not u.busy); BetaBackup.FOLDER = folder; be(real)
	# the real menu
	get_viewport().disable_3d = true # only the menus matter here
	main = load("res://main.tscn").instantiate(); add_child(main); await frames(5); main.updater = u; u.wanted.connect(main._get_version); u.beta_checked.connect(main._note_beta)
	u.busy = true # it must not ask the real page now
	var page := func() -> void: SettingsPage._tab = 5; main.menu.show_settings(); await frames(4)
	be("0.9.2"); u.beta = null; await page.call(); ok("checking", has("Checking...")); u.beta_state = S.NONE; u.beta_checked.emit(); await frames(3); ok("none right now", has("None right now") and btn("Download beta") == null and btn("Back to normal version") == null); await shot("none")
	u.beta_state = S.NO_ANSWER; u.beta_checked.emit(); await frames(3); ok("no answer: try again", btn("Try again") != null)
	be("0.9.2"); u.latest = offer("0.9.2"); u.beta = offer("0.9.90"); u.beta_state = S.THERE; u.beta_checked.emit(); await frames(3); ok("there is one", btn("Download beta") != null and has("Beta 0.9.90")); await shot("there")
	btn("Download beta").pressed.emit(); await frames(3); ok("asks first", btn("Download") != null and has("unfinished")); await shot("ask"); var got := []; u.wanted.connect(func(w: int) -> void: got.append(w)); await get_tree().create_timer(0.5).timeout
	btn("Download").pressed.emit(); await frames(3); ok("download page", got == [Updater.Get.BETA] and main.menu.on_update_page() and has("Beta 0.9.90") and btn("Cancel") != null); await shot("download"); btn("Cancel").pressed.emit(); await frames(3); ok("cancelled: home, no BETA sign, normal updates still on", main.menu.on_home() and not has("BETA") and not main._not_now)
	be("0.9.90"); u.beta = null; u.beta_state = S.NONE; main.menu.show_home(); await frames(3); ok("BETA sign", has("BETA") and has("0.9.90")); await shot("home_beta")
	u.beta = offer("0.9.91"); u.beta_state = S.THERE; main._note_beta(); await frames(3); ok("a newer beta is only a button", btn("Download beta 0.9.91") != null and main.menu.on_home()); await shot("home_newer")
	await page.call(); ok("way back", btn("Back to normal version") != null and btn("Restore backup") != null); await shot("beta_page"); btn("Restore backup").pressed.emit(); await frames(3); await shot("restore"); await get_tree().create_timer(0.5).timeout; btn("Restore").pressed.emit(); await frames(3); ok("restored from the page", has("Backup restored."))
	btn("Back to normal version").pressed.emit(); await frames(3); await shot("ask_back"); await get_tree().create_timer(0.5).timeout; btn("Go back").pressed.emit(); await frames(3); ok("on the way back", got[-1] == Updater.Get.NORMAL and has("Normal version 0.9.2")); await shot("back")
	main.menu.show_home(); await frames(2)
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(800, 600)]:
		for big in [1.0, 1.4]:
			Settings.put("ui_scale", big); Settings.apply(); get_window().size = size; await frames(5); var bad := ""
			for home in [true, false]:
				if home: main.menu.show_home(); await frames(4)
				else: await page.call()
				var room := get_viewport().get_visible_rect().size
				if home and main.menu._holder.find_children("*", "LineEdit", true, false).any(func(l: LineEdit) -> bool: return l.get_global_rect().end.y > room.y + 1): bad += "name "
				for b: Button in main.menu._holder.find_children("*", "Button", true, false):
					var r := b.get_global_rect(); if r.position.x < -1 or r.end.x > minf(room.x, 657) or (home and r.end.y > room.y + 1): bad += "%s " % b.text
			ok("fits at %s, text x%.1f %s" % [size, big, bad], bad == ""); await shot("fit_%d_%.1f" % [size.x, big])
	be(real); for f: String in ["zz_one.test", "zz_two.test"]: DirAccess.remove_absolute(LogBook.FOLDER + "/" + f)
	print("failed: ", fails); get_tree().quit()
