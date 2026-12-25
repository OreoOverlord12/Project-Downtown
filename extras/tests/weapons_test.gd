extends Node
# The Weapons page and the Info panels, driven by a pretend mouse, keys and a controller; what gets saved and what others
# see in a real match with a second player.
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
func button(root: Node, text: String) -> Button:
	for b: Button in root.find_children("*", "Button", true, false): if b.text.begins_with(text) and b.is_visible_in_tree(): return b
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
		if b.is_visible_in_tree() and not Rect2(Vector2.ZERO, room).grow(1).encloses(Rect2(b.get_global_transform_with_canvas().origin, b.size * b.get_global_transform_with_canvas().get_scale())): bad += b.text + "/" + b.tooltip_text + " "
	return bad
func _ready() -> void:
	get_tree().root.size = Vector2i(1280, 720); Settings.values["sights"] = {}; Settings.values["player_name"] = "Mason"; Settings.values["class_index"] = 0; Settings.values["host_bot_fill"] = 0; Settings.values["ui_scale"] = 1.0; Settings.values["news_seen"] = "99"
	for g in Sights.GUNS: ok("%s: every sight has its model" % g, range(Sights.list(g).size()).all(func(i: int) -> bool: return ResourceLoader.exists("res://models/%s.res" % Sights.model(g, i))))
	main = load("res://main.tscn").instantiate(); add_child(main); await wait(0.5)
	print("the page"); await click(button(main.menu, "Weapons")); ok("opens", page() != null and page()._title.text == "Automatic rifle"); ok("the usual rifle sight is the red dot", MySights.of("rifle") == 0 and button(page(), "Red dot") != null)
	await click(hint(page(), "Circle")); await click(hint(page(), "Green")); ok("shape and color", MySights.shape("rifle") == 1 and MySights.color("rifle") == 1)
	await click(button(page(), "Iron: ring")); ok("iron sights have no shape or color to pick", MySights.of("rifle") == 2 and hint(page(), "Circle") == null)
	await click(button(page(), "Red dot 1.5x")); ok("1.5x: %.2f" % (tan(deg_to_rad(main_view(0, 0) * 0.5)) / tan(deg_to_rad(main_view(0, 1) * 0.5))), MySights.of("rifle") == 1 and is_equal_approx(tan(deg_to_rad(main_view(0, 0) * 0.5)) / tan(deg_to_rad(main_view(0, 1) * 0.5)), 1.5)); ok("keeps shape and color", MySights.shape("rifle") == 1)
	await click(page()._list.get_child(1)); ok("the shotgun has no red dot", page()._title.text == "Shotgun" and button(page(), "Red dot") == null and button(page(), "Iron: glow") != null)
	await click(page()._list.get_child(3)); await click(button(page(), "Red dot")); ok("sniper rifle with a red dot", MySights.of("sniper") == 1 and absf(main_view(3, 1) - 66.0) < 0.1 and absf(main_view(3, 0) - 26.0) < 0.1)
	await click(button(page(), "Cancel")); ok("Cancel takes it all back", page() == null and MySights.all() == PackedByteArray([0, 0, 0, 0, 0]) and main.menu.on_home())
	await click(button(main.menu, "Weapons")); await click(button(page(), "Red dot 1.5x")); await click(hint(page(), "Arrow")); await click(hint(page(), "Blue")); await click(page()._list.get_child(4)); await click(button(page(), "Iron: tall")); await click(button(page(), "Save")); ok("Save keeps it: " + saved(), page() == null and saved().contains("zoom") and saved().contains("tall") and MySights.all() == PackedByteArray([1, 0, 0, 0, 2]))
	Settings.values["sights"] = {}; Settings.load_file(); ok("still there after a restart", MySights.all() == PackedByteArray([1, 0, 0, 0, 2]) and MySights.shape("rifle") == 3 and MySights.color("rifle") == 2)
	for junk: Variant in [{"rifle": 5}, {"rifle": {"sight": [], "shape": "x", "color": {}}}, {5: 5}, {"rifle": {"sight": "gone", "shape": 99, "color": -4}}]: Settings.values["sights"] = junk; MySights.all(); ok("odd things in the file: %s" % str(junk), MySights.of("rifle") == 0 and MySights.shape("rifle") in [0, 3] and MySights.color("rifle") == 0)
	Settings.load_file()
	for z: float in [1.0, 1.4]:
		for size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(800, 600)]:
			get_window().content_scale_factor = z; get_window().size = size; await frames(4); main.menu.show_weapons(); await frames(4); var bad := ""
			for i in 5: page()._at = i; page()._fill(); await frames(3); bad += outside(page())
			ok("fits at %s, text x%.1f %s" % [size, z, bad], bad == "" or size.x == 800); main.menu.show_home(); await frames(2)
	get_window().content_scale_factor = 1.0; get_window().size = Vector2i(1280, 720); await frames(4)
	print("controller"); await click(button(main.menu, "Weapons")); InputSetup.using_pad = true; button(page(), "Red dot").grab_focus(); await pad(JOY_BUTTON_A); var f := get_viewport().gui_get_focus_owner() as Button; ok("the focus stays where it was: %s" % (f.text if f else "nowhere"), f != null and f.text == "Red dot" and MySights.of("rifle") == 0); await click(button(page(), "Cancel")); InputSetup.using_pad = false
	print("in a match"); await click(button(main.menu, "Practice")); while main.client == null or main.client.status != GameClient.Status.PLAYING or main.overlay == null: await wait(0.1)
	await wait(0.5); var c: GameClient = main.client; var pk: ClassPicker = main.overlay
	other = GameClient.new(); add_child(other); GameClient._secret = "somebody else"; other.join("127.0.0.1", c.host_port if c.host_port > 0 else main._practice_port, "Ben", 0); other.input_override = func(_g: GameClient, k: PlayerCmd) -> void: k.buttons = 0
	for i in 100: await wait(0.1); if other.status == GameClient.Status.PLAYING: break
	ok("a second player is in", other.status == GameClient.Status.PLAYING); ok("and knows our sights: %s" % other.roster[c.my_id].sights, other.roster[c.my_id].sights == PackedByteArray([1, 0, 0, 0, 2]))
	for i in 4:
		await click(button(pk._cards[i], "Info")); var info: ClassInfo = pk._on_top; ok("Info for %s, and it doesn't pick him" % c.defs[i].display_name, info != null and info._def == c.defs[i] and pk._current == 0); if info: await key(KEY_ESCAPE)
		ok("Esc closes only that", pk._on_top == null and main.overlay == pk)
	InputSetup.using_pad = true; await pad(JOY_BUTTON_Y); ok("Y opens it too", pk._on_top != null); await pad(JOY_BUTTON_Y); ok("and closes it", pk._on_top == null); InputSetup.using_pad = false
	await click(button(pk, "Weapons")); ok("Weapons from here", page() != null); await key(KEY_3); ok("1-4 do nothing behind it", main.overlay == pk and page() != null and pk._current == 0 and not c.alive); await click(button(page(), "Iron: glow")); await click(button(page(), "Save")); await wait(0.5); ok("others see it: %s" % other.roster[c.my_id].sights, page() == null and other.roster[c.my_id].sights[0] == 4)
	await click(pk._deploy); for i in 60: await wait(0.1); if c.alive: break
	await wait(0.5); ok("in the match with it", c.alive and c.view_model.weapon.aimer.mesh.resource_path.ends_with("sight_rifle_glow.res"))
	other.deploy(0); for i in 60: await wait(0.1); if other.alive: break
	await wait(0.3); ok("the other one's copy of us has it", other.remotes[c.my_id].model != null and other.remotes[c.my_id].model.weapon.aimer.mesh.resource_path.ends_with("sight_rifle_glow.res"))
	print("failed: ", fails); other.queue_free(); main._quit()
func main_view(cls: int, sight: int) -> float: return Sights.view(ClassDef.load_all()[cls].primary, sight)
