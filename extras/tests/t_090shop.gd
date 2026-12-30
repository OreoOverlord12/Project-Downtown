extends "res://extras/tests/t_shop.gd"
# Buys a camo and a skin through the Weapons page, with a pretend mouse and a pretend controller.
#   xvfb-run godot --path . --script res://extras/tests/boot.gd -- --node=res://extras/tests/t_090shop.gd --new=1


func fresh(tokenz: int) -> void:
	if page() != null:
		page()._on_cancel()
	await frames()
	Settings.values.cosmetics = {}
	await start(tokenz)


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	Settings.values["window_mode"] = 0
	Settings.values["ui_scale"] = 1.0
	Settings.values["news_seen"] = ProjectSettings.get_setting("application/config/version")
	Settings.values["player_name"] = "Tester"
	Settings.values["volume"] = 0.0
	Settings.apply()
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await frames(20)
	get_viewport().disable_3d = true
	await camo()
	await skin()
	await with_pad()
	await poor()
	print("%d checks, %d failed" % [n, bad])
	ProgressLab.wipe()
	get_tree().quit(bad)


func camo() -> void:
	print("a camo, with the mouse")
	await fresh(3000)
	var p := page()
	await click(find(p, "Character"))
	ok("the camo place opens", p._places[p._at].camo and find(p, "Flames") != null, p._title.text)
	await click(find(p, "Flames"))
	ok("a locked camo can be looked at", p._title.text == "Flames" and p._tag.text == "Locked" and MyCosmetics.camo_of("jim") == 0 and find(p, "Buy") != null)
	ok("it shows on the pictures", p._mine != null and p._mine.visible and p._theirs.visible)
	await click(find(p, "Buy"))
	await guard()
	var d := dialog()
	ok("it asks first, and says who it is for", d != null and "Buy Flames camo?" in words(d.box) and "Only for Jim." in words(d.box), words(d.box) if d != null else null)
	await click(find(d, "Buy"))
	await frames()
	ok("bought: 1,500 paid", Progress.owns("camo/jim/flames") and Progress.balance() == 1500, Progress.balance())
	ok("only Jim's", not Progress.owns("camo/bob/flames"))
	await guard()
	await click(find(dialog(), "Equip"))
	ok("put on", MyCosmetics.camo_of("jim") == 3 and p._tag.text == "Equipped" and dialog() == null, [MyCosmetics.camo_of("jim"), p._tag.text])
	await click(find(p, "Save"))
	await frames(3)
	ok("kept after Save", MyCosmetics.camo_of("jim") == 3 and page() == null)
	await click(find(main.menu, "Weapons"))
	await frames(3)
	p = page()
	await click(find(p, "Character"))
	await click(find(p, "None"))
	ok("taken off", MyCosmetics.camo_of("jim") == 0)
	await click(find(p, "Cancel"))
	await frames(3)
	ok("Cancel puts it back on", MyCosmetics.camo_of("jim") == 3)


func skin() -> void:
	print("a weapon skin, with the mouse")
	await fresh(2000)
	var p := page()
	await click(find(p, "Primary"))
	await click(find(p, "Gold"))
	ok("a locked skin can be looked at", p._skin == 4 and MyCosmetics.skin_of("rifle") == 0 and find(p, "Buy") != null, [p._skin, p._title.text])
	await click(find(p, "Buy"))
	await guard()
	var d := dialog()
	ok("it asks first, and says which gun it is for", d != null and "Only for the Em-Four." in words(d.box), words(d.box) if d != null else null)
	await click(find(d, "Buy"))
	await frames()
	ok("bought: 2,000 paid", Progress.owns("skin/rifle/gold") and Progress.balance() == 0, Progress.balance())
	await guard()
	await click(find(dialog(), "Equip"))
	ok("put on the gun", MyCosmetics.skin_of("rifle") == 4 and dialog() == null)
	await click(find(p, "Standard"))
	ok("and off again", MyCosmetics.skin_of("rifle") == 0)
	await click(find(p, "Gold"))
	ok("owned: one click puts it on", MyCosmetics.skin_of("rifle") == 4 and find(p, "Buy") == null)


func with_pad() -> void:
	print("with a controller")
	await fresh(500)
	var p := page()
	await pad(JOY_BUTTON_DPAD_DOWN) # the first press only shows where we are
	find(p, "Character").grab_focus()
	await pad(JOY_BUTTON_A)
	ok("A opens the camos", p._places[p._at].camo)
	ok("everything can be reached", reach(p).is_empty(), reach(p).slice(0, 4))
	find(p, "Woodland").grab_focus()
	await pad(JOY_BUTTON_A)
	ok("A looks at one", p._title.text == "Woodland" and p._tag.text == "Locked")
	var buy := find(p, "Buy")
	ok("the button to buy can be reached", buy != null and reach(p).is_empty())
	buy.grab_focus()
	await pad(JOY_BUTTON_A)
	await guard()
	var d := dialog()
	ok("the question comes up", d != null)
	await pad(JOY_BUTTON_A)
	await guard()
	ok("A buys", Progress.owns("camo/jim/woodland") and Progress.balance() == 0, Progress.balance())
	await pad(JOY_BUTTON_A)
	await frames()
	ok("A puts it on, and something stays marked", MyCosmetics.camo_of("jim") == 1 and focus() != null, [MyCosmetics.camo_of("jim"), focus()])


func poor() -> void:
	print("not enough")
	await fresh(400)
	var p := page()
	await click(find(p, "Character"))
	await click(find(p, "Woodland"))
	ok("it says how much is missing", "100 TZ missing" in words(price(p._gun_side)) and find(p, "Buy") == null, words(price(p._gun_side)) if price(p._gun_side) != null else null)
	ok("nothing bought", not Progress.owns("camo/jim/woodland") and Progress.balance() == 400)
