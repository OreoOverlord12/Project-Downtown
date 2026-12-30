extends Node
# The Weapons page and the Info panels, driven by a pretend mouse, keys and a controller; what gets saved and what others
# see in a real match with a second player. Everything is unlocked in here, t_shop.gd is about buying.
# Without a graphics card all of it takes 20 minutes; --sizes=0 leaves out the window sizes, which take the longest.
const Lab := preload("res://extras/tests/progress_lab.gd")
var main: Node; var fails := 0; var other: GameClient
func ok(what: String, good: bool) -> void:
	print("  ", "ok   " if good else "FAIL ", what); if not good: fails += 1
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func frames(n: int) -> void: for i in n: await get_tree().process_frame
func key(k: Key) -> void:
	for d: bool in [true, false]: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = d; Input.parse_input_event(e); await frames(2)
	await frames(2)
func pad(b: JoyButton) -> void:
	for d: bool in [true, false]: var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = d; Input.parse_input_event(e); await frames(3)
func click(c: Control) -> void:
	if c == null: ok("something to click", false); return
	var at := c.get_global_transform_with_canvas() * (c.size * 0.5); var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; get_viewport().push_input(m, true)
	for d: bool in [true, false]: var e := InputEventMouseButton.new(); e.position = at; e.global_position = at; e.button_index = MOUSE_BUTTON_LEFT; e.pressed = d; get_viewport().push_input(e, true)
	await frames(4)
## What's written on a button. Some have it in a label inside.
func words(b: Button) -> String:
	if b.text != "": return b.text
	for l: Label in b.find_children("*", "Label", true, false): return l.text
	return ""
func button(root: Node, text: String) -> Button:
	for b: Button in root.find_children("*", "Button", true, false): if words(b).begins_with(text) and b.is_visible_in_tree(): return b
	return null
func hint(root: Node, text: String) -> Button:
	for b: Button in root.find_children("*", "Button", true, false): if b.tooltip_text == text and b.is_visible_in_tree(): return b
	return null
func page() -> WeaponsPage:
	var all := get_tree().root.find_children("*", "WeaponsPage", true, false).filter(func(p: Node) -> bool: return not p.is_queued_for_deletion()); return all[0] if not all.is_empty() else null
func saved() -> String: var c := ConfigFile.new(); c.load(Settings.FILE); return str(c.get_value("settings", "sights", "nothing"))
func outside(root: Control) -> String:
	var room := get_viewport().get_visible_rect().size; var bad := ""
	for b: Button in root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not (page() != null and page()._rows.is_ancestor_of(b)) and not Rect2(Vector2.ZERO, room).grow(1).encloses(Rect2(b.get_global_transform_with_canvas().origin, b.size * b.get_global_transform_with_canvas().get_scale())): bad += b.text + "/" + b.tooltip_text + " "
	return bad
func person(i: int) -> void: await click(button(page(), ["Jim", "Bob", "Tucker", "James", "Carl"][i])); await place(0)
func place(i: int) -> void: await click(page()._list.get_child(i))
func gear() -> String: var c := ConfigFile.new(); c.load(Settings.FILE); return str(c.get_value("settings", "gear", "nothing"))
func _ready() -> void:
	for q: Array in [["window_mode", 0], ["quality", 0], ["shadows", 0], ["antialiasing", 0], ["resolution", 144]]: Settings.values[q[0]] = q[1] # drawing takes 10 times as long otherwise, without a graphics card
	get_tree().root.size = Vector2i(1280, 720); Settings.values["sights"] = {}; Settings.values["gear"] = {}; Settings.values["player_name"] = "Tester"; Settings.values["class_index"] = 0; Settings.values["host_bot_fill"] = 0; Settings.values["ui_scale"] = 1.0; Settings.values["news_seen"] = "99"; Settings.save_file()
	for g in Sights.GUNS: ok("%s: every sight has its model" % g, range(Sights.list(g).size()).all(func(i: int) -> bool: return Sights.model(g, i) == "" or ResourceLoader.exists("res://models/%s.res" % Sights.model(g, i))))
	main = load("res://main.tscn").instantiate(); add_child(main); await wait(0.5); var defs := ClassDef.load_all(); var DOT := Sights.Kind.DOT; var SCOPE := Sights.Kind.SCOPE
	for d in defs: for g: WeaponDef in d.primaries + d.secondaries + d.melees: ok("%s has a model and a sound" % g.display_name, WeaponModel.KINDS.has(g.model) and (g.kind == WeaponDef.Kind.SWING or ResourceLoader.exists("res://audio/shot_%s.wav" % g.model)))
	Lab.everything(); print("the page"); await click(button(main.menu, "Weapons")); ok("opens", page() != null and page()._title.text == "Em-Four" and page()._type.text == "Medium AR"); ok("the usual rifle sight is the red dot", MySights.of("rifle") == 0 and button(page(), "Red dot") != null)
	await click(hint(page(), "Circle")); await click(hint(page(), "Green")); ok("shape and color", MySights.shape("rifle") == 1 and MySights.color_pick("rifle") == 1)
	await click(button(page(), "Iron: ring")); ok("iron sights have no shape or color to pick", MySights.of("rifle") == 2 and hint(page(), "Circle") == null)
	await click(button(page(), "Red dot 1.5x")); ok("1.5x: %.2f" % (tan(deg_to_rad(main_view(0, 0) * 0.5)) / tan(deg_to_rad(main_view(0, 1) * 0.5))), MySights.of("rifle") == 1 and is_equal_approx(tan(deg_to_rad(main_view(0, 0) * 0.5)) / tan(deg_to_rad(main_view(0, 1) * 0.5)), 1.5)); ok("keeps shape and color", MySights.shape("rifle") == 1 and MySights.color_pick("rifle") == 1)
	print("color wheel"); await click(hint(page(), "Your own color")); var w := page()._wheel; ok("the sixth color brings it up", w != null and w.is_visible_in_tree() and not page()._gun_picture.visible and MySights.color_pick("rifle") == Sights.OWN)
	var mid := w.get_global_transform_with_canvas() * (w.size * 0.5); var r := minf(w.size.x, w.size.y) * 0.5; print("     ", w.size)
	for q: Array in [[0.0, "red"], [TAU / 3, "green"], [TAU * 2 / 3, "blue"]]:
		var at := mid + Vector2.from_angle(q[0]) * r * 0.9; for d: bool in [true, false]: var e := InputEventMouseButton.new(); e.position = at; e.global_position = at; e.button_index = MOUSE_BUTTON_LEFT; e.button_mask = MOUSE_BUTTON_MASK_LEFT if d else 0; e.pressed = d; get_viewport().push_input(e, true)
		await frames(2); var c := MySights.color("rifle"); ok("a click on %s gives %s" % [q[1], c.to_html(false)], absf(wrapf(c.h - q[0] / TAU, -0.5, 0.5)) < 0.02 and c.s > 0.85)
	var down := InputEventMouseButton.new(); down.position = mid; down.global_position = mid; down.button_index = MOUSE_BUTTON_LEFT; down.button_mask = MOUSE_BUTTON_MASK_LEFT; down.pressed = true; get_viewport().push_input(down, true)
	for i in 5: var m := InputEventMouseMotion.new(); m.position = mid + Vector2(r * 0.18 * i, 0); m.global_position = m.position; m.button_mask = MOUSE_BUTTON_MASK_LEFT; get_viewport().push_input(m, true)
	await frames(2); ok("dragging works: %s" % MySights.color("rifle").to_html(false), absf(MySights.color("rifle").s - 0.75) < 0.05); down = down.duplicate(); down.pressed = false; down.button_mask = 0; get_viewport().push_input(down, true)
	var before := MySights.color("rifle"); for k in 4: var e := InputEventMouseButton.new(); e.position = mid; e.global_position = mid; e.button_index = MOUSE_BUTTON_WHEEL_DOWN; e.pressed = k % 2 == 0; get_viewport().push_input(e, true)
	await frames(2); ok("the mouse wheel doesn't change it", MySights.color("rifle") == before)
	await pad(JOY_BUTTON_DPAD_DOWN); w.grab_focus(); await pad(JOY_BUTTON_A); for i in 3: await pad(JOY_BUTTON_DPAD_UP)
	await pad(JOY_BUTTON_A); ok("controller: A, up, up, up, A: %s" % MySights.color("rifle").to_html(false), absf(wrapf(MySights.color("rifle").h - before.h, -0.5, 0.5)) > 0.03 and not w._picking); await pad(JOY_BUTTON_DPAD_DOWN); ok("then the focus moves on again", get_viewport().gui_get_focus_owner() != w); InputSetup.using_pad = false
	await click(hint(page(), "Red")); ok("another color puts the gun back", page()._wheel == null and page()._gun_picture.visible)
	print("guns"); await person(1); ok("the name is on top: %s" % page()._name.text, page()._name.text == "Bob" and page()._list.get_child_count() == 5); ok("the shotgun has no red dot", page()._title.text == "Remmy" and button(page(), "Red dot") == null and button(page(), "Iron: glow") != null)
	await person(3); await click(hint(page(), "Carat")); await click(hint(page(), "Yellow")); ok("scope: a yellow carat", MySights.shape("sniper", SCOPE) == 1 and MySights.color_pick("sniper", SCOPE) == 3 and MySights.shape("sniper") == 0); await click(button(page(), "Red dot")); ok("sniper rifle with a red dot", MySights.of("sniper") == 1 and absf(main_view(3, 1) - 66.0) < 0.1 and absf(main_view(3, 0) - 26.0) < 0.1)
	await person(1); await click(button(page(), "Coach Gun")); ok("another gun: %s" % page()._title.text, page()._title.text == "Coach Gun" and MyGear.main_of(defs[1]) == 1); await place(1); ok("second weapons: iron sights only", button(page(), "Red dot") == null and button(page(), "Iron: bead") != null); await click(button(page(), "Stubby")); ok("nothing to change on the sawed-off: %s" % page()._type.text, button(page(), "Iron") == null and MyGear.second_of(defs[1]) == 2 and MyGear.second_of(defs[0]) == 0); await place(2); ok("the melee weapons", ["Fists", "Brass knuckles", "Louie", "Sledgehammer"].all(func(t: String) -> bool: return button(page(), t) != null)); await click(button(page(), "Louie")); ok("the bat has no sights", button(page(), "Iron") == null and MyGear.melee_of(defs[1]) == 2 and MyGear.melee_of(defs[0]) == 0)
	await person(4); ok("Carl has the launcher first: %s" % page()._title.text, page()._title.text == "Thumper"); await place(1); ok("and the old SMG second", page()._title.text == "Grease Gun" and ["Klock", "Magnum", "Stubby"].all(func(t: String) -> bool: return button(page(), t) != null)); await click(button(page(), "Klock")); await place(3); ok("he picks his own grenade", button(page(), "Claymore") != null and MyGear.second_of(defs[4]) == 1 and MyGear.second_of(defs[0]) == 0)
	await click(button(page(), "Cancel")); ok("Cancel takes it all back", page() == null and Array(MySights.all()).all(func(q: int) -> bool: return q == 0) and MyGear.all(defs).same(Gear.new()) and main.menu.on_home())
	await click(button(main.menu, "Weapons")); await click(button(page(), "Red dot 1.5x")); await click(hint(page(), "Arrow")); await click(hint(page(), "Blue")); await click(button(page(), "Skar")); await person(1); await click(button(page(), "Double-A")); await person(2); await click(button(page(), "Skorpio")); await person(3); await click(button(page(), "SR-52")); await person(4); await place(2); await click(button(page(), "Louie")); await person(0); await place(1); await click(button(page(), "Magnum")); await click(button(page(), "Iron: tall")); await place(3); await click(button(page(), "Claymore")); await click(button(page(), "Save"))
	ok("Save keeps it: " + gear(), saved().contains("zoom") and gear().contains("rifle_heavy") and gear().contains("claymore")); Settings.values["sights"] = {}; Settings.values["gear"] = {}; Settings.load_file(); var g := MyGear.all(defs)
	ok("still there after a restart: %s, %s, %s, %s" % [g.mains, g.seconds, g.melees, g.nades], g.mains == PackedByteArray([1, 2, 1, 2, 0]) and g.seconds == PackedByteArray([1, 0, 0, 0, 0]) and g.melees == PackedByteArray([0, 0, 0, 0, 2]) and g.nades == PackedByteArray([1, 0, 0, 0, 0]) and MySights.of("revolver") == 2 and MySights.shape("rifle") == 3 and MySights.color_pick("rifle") == 2)
	for junk: Variant in [{"rifle": 5}, {"rifle": {"sight": [], "shape": "x", "color": {}, "own": 7}}, {5: 5}, {"rifle": {"sight": "gone", "shape": 99, "color": -4, "own": "zz"}}]: Settings.values["sights"] = junk; MySights.all(); MySights.color("rifle"); ok("odd things in the file: %s" % str(junk), MySights.of("rifle") == 0 and MySights.shape("rifle") in [0, 3] and MySights.color_pick("rifle") == 0)
	for junk: Variant in [{"main_jim": 5}, {"main_jim": [], "second": {}, "grenade": "x"}, {5: 5}, {"second": "launcher"}]: Settings.values["gear"] = junk; ok("odd things in the file: %s" % str(junk), MyGear.all(defs).same(Gear.new()))
	Settings.values["gear"] = {"second": "bat", "grenade": "nade_ping"}; g = MyGear.all(defs); ok("picks from before 0.7.2 still count: %s, %s, %s" % [g.seconds, g.melees, g.nades], g.seconds == PackedByteArray([0, 0, 0, 0, 0]) and g.melees == PackedByteArray([2, 2, 2, 2, 0]) and g.nades == PackedByteArray([3, 3, 3, 3, 3])); var b := StreamPeerBuffer.new(); g.write(b); b.seek(0); ok("they arrive on the host the same", Gear.read(b).same(g))
	Settings.load_file()
	for z: float in ([] if "--sizes=0" in OS.get_cmdline_user_args() else [1.0, 1.4]):
		for size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(800, 600)]:
			get_window().content_scale_factor = z; get_window().size = size; await frames(4); main.menu.show_weapons(); await frames(4); var bad := ""
			for q in 25: page()._show_person(q / 5); page()._at = q % 5; page()._color_open = false; page()._fill(); await frames(3); bad += outside(page())
			MySights.pick_color("rifle", DOT, 5); page()._show_person(0); page()._at = 0; page()._places[0].now = 0; page()._places[0].shown = 0; page()._color_open = true; page()._fill(); await frames(3); bad += outside(page()); if page()._wheel == null or page()._wheel.size.x < 90: bad += " wheel %s" % [page()._wheel.size if page()._wheel else 0]
			ok("fits at %s, text x%.1f %s" % [size, z, bad], bad == "" or size.x == 800); main.menu.show_home(); await frames(2)
	Settings.load_file(); get_window().content_scale_factor = 1.0; get_window().size = Vector2i(1280, 720); await frames(4)
	print("controller"); await click(button(main.menu, "Weapons")); InputSetup.using_pad = true; button(page(), "Red dot").grab_focus(); await pad(JOY_BUTTON_A); var f := get_viewport().gui_get_focus_owner() as Button; ok("the focus stays where it was: %s" % (words(f) if f else "nowhere"), f != null and words(f) == "Red dot"); await click(button(page(), "Cancel")); InputSetup.using_pad = false
	print("in a match"); await click(button(main.menu, "Practice")); await click(button(main.menu, "Start")); while main.client == null or main.client.status != GameClient.Status.PLAYING or main.overlay == null: await wait(0.1)
	await wait(0.5); var c: GameClient = main.client; var pk: ClassPicker = main.overlay; var sv: GameServer = main.server; if sv == null: for q in get_tree().root.find_children("*", "GameServer", true, false): sv = q
	other = GameClient.new(); add_child(other); GameClient._secret = "somebody else"; other.join("127.0.0.1", c.host_port if c.host_port > 0 else main._practice_port, "Ben", 0); other.input_override = func(_g: GameClient, k: PlayerCmd) -> void: k.buttons = 0
	for i in 100: await wait(0.1); if other.status == GameClient.Status.PLAYING: break
	ok("a second player is in", other.status == GameClient.Status.PLAYING); var rs := Sights.GUNS.find("rifle"); ok("and knows our sights: %s" % other.roster[c.my_id].sights, other.roster[c.my_id].sights[rs] == 1); if sv != null: ok("the host knows our guns: %s" % sv.players[c.my_id].gear.mains, sv.players[c.my_id].gear.same(MyGear.all(defs)))
	for i in 5:
		await click(button(pk._cards[i], "Info")); var info: ClassInfo = pk._on_top; ok("Info for %s, and it doesn't pick him" % c.defs[i].display_name, info != null and info._def == c.defs[i] and pk._current == 0); if info: await key(KEY_ESCAPE)
		ok("Esc closes only that", pk._on_top == null and main.overlay == pk)
	ok("the cards show our guns: %s" % [pk._gun_names.map(func(l: Label) -> String: return l.text)], pk._gun_names[0].text == "Skar" and pk._gun_names[3].text == "SR-52")
	InputSetup.using_pad = true; await pad(JOY_BUTTON_Y); ok("Y opens it too", pk._on_top != null); await pad(JOY_BUTTON_Y); ok("and closes it", pk._on_top == null); InputSetup.using_pad = false
	await click(button(pk, "Weapons")); ok("Weapons from here", page() != null); await key(KEY_3); ok("1-5 do nothing behind it", main.overlay == pk and page() != null and pk._current == 0 and not c.alive); await click(button(page(), "Iron: glow")); await click(button(page(), "Save")); await wait(0.5); await key(KEY_5); ok("5 picks Carl", pk._current == 4); await key(KEY_1)
	await click(pk._deploy); for i in 60: await wait(0.1); if c.alive: break
	await wait(0.5); ok("in the match with it: %s, %s, %s" % [c.kit.primary.display_name, c.kit.secondary.display_name, c.kit.grenade.display_name], c.alive and c.kit.primary.model == "rifle_heavy" and c.kit.secondary.model == "revolver" and c.kit.grenade.model == "claymore" and c.view_model.weapon.aimer.mesh.resource_path.ends_with("sight_rifle_glow.res"))
	other.deploy(0); for i in 60: await wait(0.1); if other.alive: break
	await wait(0.4); ok("the other one sees that gun and the sight", other.remotes[c.my_id].kit.primary.model == "rifle_heavy" and other.remotes[c.my_id].model != null and other.remotes[c.my_id].model.weapon.aimer.mesh.resource_path.ends_with("sight_rifle_glow.res")); ok("and has the usual one himself: %s" % other.kit.primary.display_name, other.kit.primary.model == "rifle_heavy")
	MyGear.pick_main(defs[0], 0); c.tell_look() if c.has_method("tell_look") else null; await wait(0.3); print("     ", c.kit.primary.display_name)
	print("failed: ", fails); other.queue_free(); main._quit()
func main_view(cls: int, sight: int) -> float: return Sights.view(ClassDef.load_all()[cls].primary, sight)
