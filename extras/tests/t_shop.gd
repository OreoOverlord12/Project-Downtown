extends Node
# Buys guns and sights the way people do: with a pretend mouse, a pretend keyboard and a pretend controller, clicking far too fast,
# changing their mind, leaving. "d.guard()" stands for "right away": pictures can take half a second where this runs. And does the same with locked characters. Uses made-up progress in a folder for tests.
#   xvfb-run godot --path . --script res://extras/tests/boot.gd -- --node=res://extras/tests/t_shop.gd --new=1
const ProgressLab := preload("res://extras/tests/progress_lab.gd")
var main: Node; var n := 0; var bad := 0
func ok(what: String, good: bool, more: Variant = "") -> void: n += 1; bad += int(not good); print("  ok   " if good else "  FAIL ", what, "  ", more)
func frames(k := 2) -> void: for i in k: await get_tree().process_frame
func guard() -> void: await get_tree().create_timer(0.4).timeout; await frames()
# --- the pretend devices
func send(e: InputEvent, down: bool) -> void: e.pressed = down; get_viewport().push_input(e, true)
func tap(at: Vector2) -> void:
	var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; get_viewport().push_input(m, true)
	for down in [true, false]: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = at; e.global_position = at; send(e, down)
func click(c: Control) -> void: tap(c.get_global_transform_with_canvas() * (c.size * 0.5)); await frames()
func key(code: Key) -> void:
	for down in [true, false]: var e := InputEventKey.new(); e.keycode = code; e.physical_keycode = code; send(e, down)
	await frames()
func pad(b: JoyButton) -> void:
	for down in [true, false]: var e := InputEventJoypadButton.new(); e.button_index = b; send(e, down)
	await frames()
# --- finding things
func words(b: Control) -> Array: return ([b.text] if b is Button and b.text != "" else []) + b.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
func find(root: Node, t: String) -> Button:
	for b: Button in root.find_children("*", "Button", true, false): if b.is_visible_in_tree() and not b.is_queued_for_deletion() and t in words(b): return b
	return null
func page() -> WeaponsPage: var p := main.find_children("*", "WeaponsPage", true, false).filter(func(q: Node) -> bool: return not q.is_queued_for_deletion()); return p[0] if not p.is_empty() else null
func dialog() -> Dialog: var p := main.find_children("*", "Dialog", true, false).filter(func(q: Node) -> bool: return not q.is_queued_for_deletion()); return p[0] if not p.is_empty() else null
func price(side: Control) -> Control:
	for c in side.get_children(): if c.has_meta("price") and not c.is_queued_for_deletion(): return c
	return null
func focus() -> Control: return get_viewport().gui_get_focus_owner()
func gun(d: int) -> String: var c := ClassDef.load_all()[d]; return c.primaries[MyGear.main_of(c)].model
## Everything on the page that a controller can get to from where it is now, one step at a time.
func reach(root: Node) -> Array:
	var seen := [focus()]; var i := 0
	while i < seen.size():
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]: var c: Control = seen[i].find_valid_focus_neighbor(side) if seen[i] != null else null; if c != null and c not in seen: seen.append(c)
		i += 1
	var all := root.find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return c.is_visible_in_tree() and c.get_focus_mode_with_override() == Control.FOCUS_ALL and not c.is_queued_for_deletion())
	return all.filter(func(c: Control) -> bool: return c not in seen).map(func(c: Control) -> String: return "%s %s" % [c.get_class(), words(c)])
func start(tokenz: int, characters := true) -> void:
	if page() != null: page()._on_cancel()
	await frames(); ProgressLab.somebody_new(); ProgressLab.give(tokenz); Progress.data.characters = characters; Settings.values.gear = {}; Settings.values.sights = {}; main.menu.show_home(); await frames(3); await click(find(main.menu, "Weapons")); await frames(3)

func _ready() -> void:
	RenderingServer.render_loop_enabled = false; Settings.values["window_mode"] = 0; Settings.values["ui_scale"] = 1.0; Settings.values["news_seen"] = ProjectSettings.get_setting("application/config/version"); Settings.values["player_name"] = "Tester"; Settings.values["volume"] = 0.0
	Settings.apply(); main = load("res://main.tscn").instantiate(); add_child(main); await frames(20); get_viewport().disable_3d = true; if main.menu._lights != null: main.menu._lights.set_process(false) # December: without drawing, their pictures pile up
	await mouse(); await keyboard(); await controller(); await trouble(); await starting_over(); await characters()
	print("%d checks, %d failed" % [n, bad]); ProgressLab.wipe(); get_tree().quit(bad)

func mouse() -> void:
	print("with the mouse"); await start(0); var p := page(); await click(find(p, "Heavy AR"))
	ok("a locked gun can be looked at", p._title.text == "Skar" and p._tag.text == "Locked" and price(p._gun_side) != null); ok("it says how much is missing, and there's nothing to press", "1,000 TZ missing" in words(price(p._gun_side)) and find(p, "Buy") == null, words(price(p._gun_side)))
	ok("it isn't in Jim's hands", gun(0) == "rifle" and MyGear.outfit(ClassDef.load_all(), 0).primary.model == "rifle"); await click(find(p, "Save")); ok("saving doesn't change that", page() == null and gun(0) == "rifle" and Progress.balance() == 0)
	await start(2300); p = page(); await click(find(p, "Heavy AR")); var buy := find(p, "Buy"); ok("with enough of them there's a button", buy != null); var at := buy.get_global_transform_with_canvas() * (buy.size * 0.5)
	for k in 6: tap(at)
	await frames(); ok("six quick clicks only bring up the question", dialog() != null and not Progress.owns("weapon/rifle_heavy") and Progress.balance() == 2300); var d := dialog(); ok("it says what is left then", "1,300 TZ" in words(d.box) and "Buy Skar?" in words(d.box), words(d.box))
	await guard(); var yes := find(d, "Buy"); at = yes.get_global_transform_with_canvas() * (yes.size * 0.5); for k in 8: tap(at); if k % 3 == 0: await frames(1)
	await frames(); ok("eight quick clicks on Buy pay once", Progress.balance() == 1300 and Progress.data.spent == 1000 and Progress.owns("weapon/rifle_heavy")); ok("and it isn't equipped by accident", gun(0) == "rifle" and dialog() != null, words(d.box))
	await guard(); await click(find(d, "Equip")); ok("one click puts it into Jim's hands", gun(0) == "rifle_heavy" and dialog() == null and p._tag.text == "Equipped"); ok("the price is gone", price(p._gun_side) == null); await click(find(p, "Cancel")); ok("leaving with Cancel keeps it", gun(0) == "rifle_heavy")
	await start(2300); p = page(); await click(find(p, "Iron: ring")); ok("a locked sight shows in the picture", p._sight > 0 and price(p._sight_side) != null and MySights.of("rifle") == 0); await click(find(p, "Buy")); d = dialog(); await guard(); await click(find(d, "Buy")); await guard(); await click(find(d, "Not now"))
	ok("bought, but not put on", Progress.owns("sight/ring") and MySights.of("rifle") == 0 and Progress.balance() == 2100); await click(find(p, "Bob")); ok("it's unlocked for Bob's shotgun too", Progress.owns_sight("shotgun", 1) and not ("200" in words(find(p, "Iron: ring"))), words(find(p, "Iron: ring")))
	await click(find(p, "Iron: ring")); ok("a click puts it on there", MySights.of("shotgun") > 0); await click(find(p, "Cancel")); ok("and Cancel takes it back", MySights.of("shotgun") == 0)
	# the wheel scrolls the page, whatever is below the pointer
	await start(0); p = page(); var chip: Array = main.menu.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return b is Tokenz.Chip and b.is_visible_in_tree()); await click(chip[0]); ok("a click on the balance explains it", dialog() != null and " ".join(words(dialog().box)).contains("Tokenz"), words(dialog().box).slice(0, 3) if dialog() else ""); await guard(); await key(KEY_ESCAPE); ok("Esc closes that, not the page", dialog() == null and page() != null)

func keyboard() -> void:
	print("with the keyboard"); await start(1000); var p := page(); await key(KEY_TAB); ok("something has the focus", focus() != null and p.is_ancestor_of(focus())); ok("the arrow keys get to everything", reach(p).is_empty(), reach(p))
	find(p, "Heavy AR").grab_focus(); await key(KEY_ENTER); ok("Enter looks at it, and the focus stays there", p._title.text == "Skar" and focus() != null and "Heavy AR" in words(focus())); ok("the button to buy can be reached", reach(p).is_empty(), reach(p)); find(p, "Buy").grab_focus(); await key(KEY_ENTER); var d := dialog(); ok("Enter asks", d != null and focus() != null and d.is_ancestor_of(focus()))
	d.guard(); await key(KEY_ENTER); ok("Enter twice right away doesn't buy", not Progress.owns("weapon/rifle_heavy")); await guard(); for k in 6: await key(KEY_TAB)
	ok("Tab stays in the question", d.is_ancestor_of(focus())); await key(KEY_ESCAPE); ok("Esc closes only the question", dialog() == null and page() == p and Progress.balance() == 1000 and focus() != null and "Buy" in words(focus()))
	await key(KEY_ENTER); await guard(); d = dialog(); find(d, "Buy").grab_focus(); await key(KEY_ENTER); d.guard(); await key(KEY_ENTER); d.guard(); await key(KEY_SPACE); ok("bought once, nothing else", Progress.balance() == 0 and Progress.owns("weapon/rifle_heavy") and gun(0) == "rifle"); await guard(); await key(KEY_ESCAPE); ok("the focus is on what was bought", focus() != null and "Heavy AR" in words(focus()), words(focus()) if focus() else "none")
	await key(KEY_ESCAPE); ok("Esc leaves the page", page() == null)

func controller() -> void:
	print("with a controller"); await start(1200); var p := page(); await pad(JOY_BUTTON_DPAD_DOWN); ok("the pad finds something to stand on", focus() != null and p.is_ancestor_of(focus())); var left := []; var defs := ClassDef.load_all()
	for who in 5: for place in 4:
		p._show_person(who); p._look_at(place); await frames(); if focus() == null: await pad(JOY_BUTTON_DPAD_DOWN)
		left += reach(p)
		for i in p._places[place].things.size(): p._on_thing(i); await frames(); var gone: Array = reach(p) if focus() != null else ["no focus"]; left += gone.map(func(x: Variant) -> String: return "%s, place %d, thing %d: %s" % [defs[who].display_name, place, i, x])
	ok("everything on every page can be reached, for every character", left.is_empty(), left.slice(0, 4)); p._show_person(3); p._look_at(0); await frames(); var b := find(p, "DMR"); b.grab_focus(); await pad(JOY_BUTTON_A); ok("A looks at it", p._title.text == "SR-52" and "DMR" in words(focus())); find(p, "Buy").grab_focus(); await pad(JOY_BUTTON_A); var d := dialog(); ok("A asks", d != null)
	await guard(); await pad(JOY_BUTTON_B); ok("B goes back to the page", dialog() == null and page() == p and Progress.balance() == 1200); await pad(JOY_BUTTON_A); await guard(); d = dialog(); await pad(JOY_BUTTON_A); ok("A buys", Progress.owns("weapon/dmr") and Progress.balance() == 200); await guard(); ok("the focus is on Equip", focus() != null and "Equip" in words(focus())); await pad(JOY_BUTTON_A); ok("A equips", gun(3) == "dmr" and dialog() == null); ok("and the focus is on it", focus() != null and "DMR" in words(focus()), words(focus()) if focus() else "none"); p._on_sight(1); await frames(); find(p, "Red dot").grab_focus(); await pad(JOY_BUTTON_A); ok("a sight that costs too much: the focus stays on it", find(p, "Buy") == null and "Red dot" in words(focus()))
	ok("James has it, nobody else changed", gun(0) == "rifle" and defs[3].primaries[MyGear.main_of(defs[3])].model == "dmr"); await pad(JOY_BUTTON_B); ok("B leaves the page, it stays equipped", page() == null and gun(3) == "dmr")

func trouble() -> void:
	print("when something goes wrong"); await start(1000); var p := page(); await click(find(p, "Heavy AR")); await click(find(p, "Buy")); await guard()
	# another copy of the game spends them in the meantime
	var other: Dictionary = Progress.data.duplicate(true); other.spent = 900; other.owned["sight/ring"] = {"how": "bought", "price": 900, "when": 1}; other.rev = int(Progress.data.rev) + 5; var keep: Dictionary = Progress.data; ProgressFile.save(other); Progress.data = keep
	await click(find(dialog(), "Buy")); ok("spent somewhere else in the meantime: nothing gets bought", not Progress.owns("weapon/rifle_heavy") and Progress.balance() == 100 and dialog() == null, "%d TZ" % Progress.balance()); ok("and the page says so", "900 TZ missing" in words(price(p._gun_side)), words(price(p._gun_side)))
	# the disk doesn't take it
	await start(1000); p = page(); await click(find(p, "Heavy AR")); await click(find(p, "Buy")); await guard(); var real := ProgressFile.folder; ProgressFile.folder = "/proc/testing/no"; await click(find(dialog(), "Buy")); ProgressFile.folder = real
	ok("can't be written down: not bought, nothing paid, and it says so", not Progress.owns("weapon/rifle_heavy") and Progress.balance() == 1000 and dialog() != null and "That didn't work" in words(dialog().box), words(dialog().box) if dialog() else ""); await guard(); await click(find(dialog(), "Close")); await click(find(p, "Buy")); await guard(); await click(find(dialog(), "Buy")); ok("the next try works", Progress.owns("weapon/rifle_heavy") and Progress.balance() == 0)
	await guard(); p._on_cancel(); await frames(); ok("leaving with the question open is fine", page() == null and Progress.owns("weapon/rifle_heavy"))

func starting_over() -> void:
	print("the reset button, with a controller"); ProgressLab.average(9); main.menu.show_home(); await frames(3); var had := Progress.balance(); var things := Progress.count_owned(); Settings.values.gear = {"jim": ["rifle_heavy", "pistol", ""]}; SettingsPage._tab = 4; await click(find(main.menu, "Settings")); await frames(3); var st: SettingsPage = main.menu.find_children("*", "SettingsPage", true, false)[0]
	await pad(JOY_BUTTON_DPAD_DOWN); find(st, "Reset progress").grab_focus(); await pad(JOY_BUTTON_A); var d := dialog(); ok("A only asks", d != null and Progress.balance() == had); await guard(); ok("Cancel is marked, not Reset", focus() != null and "Cancel" in words(focus())); await pad(JOY_BUTTON_A); ok("so A twice changes nothing", dialog() == null and Progress.balance() == had and Progress.data.characters); ok("the focus is back", focus() != null and "Reset progress" in words(focus()), words(focus()) if focus() else "none")
	await pad(JOY_BUTTON_A); await guard(); await pad(JOY_BUTTON_DPAD_RIGHT); ok("one step to the right is Reset", "Reset" in words(focus())); await pad(JOY_BUTTON_A); await frames(4); ok("a new player: Jim, nothing bought, 0 TZ", not Progress.data.characters and Progress.count_owned() == 0 and Progress.balance() == 0 and dialog() == null); ok("the focus stays on the page", focus() != null and st.is_ancestor_of(focus()), words(focus()) if focus() else "none"); ok("the arrow keys still get to everything", reach(st).is_empty(), reach(st))
	var undo := find(st, "Undo reset"); ok("Undo is there now", undo != null); undo.grab_focus(); await pad(JOY_BUTTON_A); await guard(); await pad(JOY_BUTTON_DPAD_RIGHT); await pad(JOY_BUTTON_A); await frames(4); ok("and brings everything back", Progress.data.characters and Progress.balance() == had and Progress.count_owned() == things); ok("then Undo is gone, and the focus is still somewhere", find(st, "Undo reset") == null and focus() != null and st.is_ancestor_of(focus()), words(focus()) if focus() else "none")
	await pad(JOY_BUTTON_B); await frames(); ok("B leaves the settings", main.menu.find_children("*", "SettingsPage", true, false).filter(func(x: Node) -> bool: return not x.is_queued_for_deletion()).is_empty()); Settings.values.gear = {}

func characters() -> void:
	print("characters"); ProgressLab.somebody_new(); var defs := ClassDef.load_all(); var got := [-1]; main.menu.visible = false; var layer := Control.new(); layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); main.add_child(layer); var c := ClassPicker.create(defs, 0, 3, 0, true); c.deployed.connect(func(i: int) -> void: got[0] = i); layer.add_child(c); await frames(4)
	ok("James was picked before the reset: now it's Jim", c._current == 0 and c._deploy.text == "Deploy" and c._facts.name.text == "Jim"); ok("the note says how it goes", "Complete your first match to unlock all characters." in words(c)); await click(c._cards[1]); ok("a click on Bob does nothing", c._current == 0)
	for k: Key in [KEY_2, KEY_3, KEY_4, KEY_5]: await key(k)
	ok("the number keys don't either", c._current == 0); c._cards[2].grab_focus(); await pad(JOY_BUTTON_A); ok("nor the controller", c._current == 0); await pad(JOY_BUTTON_X); ok("X deploys as Jim", got[0] == 0); got[0] = -1; await key(KEY_ENTER); ok("Enter as well", got[0] == 0)
	await click(find(c, "Info")); ok("their numbers can be read", c._on_top is ClassInfo); c._close_top(); await frames(); c._open_info(4); await frames(); ok("those of a locked one too", c._on_top is ClassInfo); c._close_top(); await frames(); Progress.settle("shop-1", ProgressLab.facts(3, 1, 400, 200.0), {"jim": [1.0, 200.0]}); await frames()
	ok("the first match ends while this is open: all of them are there", c._locks.is_empty() and not c._locked_note.visible); await click(c._cards[1]); ok("and Bob can be picked", c._current == 1); await key(KEY_5); ok("Carl with a number key", c._current == 4); await pad(JOY_BUTTON_DPAD_DOWN); c._cards[2].grab_focus(); await pad(JOY_BUTTON_A); ok("Tucker with the controller", c._current == 2); layer.queue_free(); await frames()
