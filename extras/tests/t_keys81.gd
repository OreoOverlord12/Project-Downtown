extends Node
const ProgressLab := preload("res://extras/tests/progress_lab.gd")
# The keys, the wheel and the controller for the four slots of 0.8.1, pressed in a real match. Needs a window: ui.sh
var main: Node; var n := 0; var bad := 0
var saw_out := false # the melee weapon has been in the hands
func _physics_process(_d: float) -> void: if main != null and main.client != null and main.client.state != null and main.client.state.slot == 2: saw_out = true
func ok(what: String, good: bool, note: Variant = "") -> void: n += 1; bad += int(not good); print("  ", "ok   " if good else "FAIL ", what, "  ", note)
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func key(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
func tap(k: Key) -> void: key(k, true); await wait(0.06); key(k, false); await wait(0.06)
func mouse(b: MouseButton, down: bool) -> void: var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = down; e.position = Vector2(320, 180); e.global_position = e.position; Input.parse_input_event(e)
func wheel(b: MouseButton) -> void: mouse(b, true); mouse(b, false); await wait(0.1)
func pad(b: JoyButton, down: bool) -> void: var e := InputEventJoypadButton.new(); e.device = 0; e.button_index = b; e.pressed = down; e.pressure = 1.0 if down else 0.0; Input.parse_input_event(e)
func push(b: JoyButton, s := 0.06) -> void: pad(b, true); await wait(s); pad(b, false); await wait(0.06)
func axis(a: JoyAxis, v: float) -> void: var e := InputEventJoypadMotion.new(); e.device = 0; e.axis = a; e.axis_value = v; Input.parse_input_event(e)
func me() -> GameServer.Player: return main.server.players[main.client.my_id]
func s() -> PlayerState: return main.client.state
func fresh(nade := 0, melee := 2) -> void:
	for d: ClassDef in main.client.defs: MyGear.pick_nade(d, nade); MyGear.pick_melee(d, melee); MyGear.pick_second(d, 1)
	main.client.deploy(0); if main.client.alive: main.client.ask_respawn()
	await wait(0.3); while not main.client.alive: await wait(0.1)
	me().protect_until = 0; await wait(0.5)
func _ready() -> void:
	t_binds()
	for pair: Array in [["window_mode", 0], ["shadows", 0], ["quality", 0], ["antialiasing", 0], ["resolution", 180], ["player_name", "Tester"], ["news_seen", "99"], ["gear", {}], ["volume", 0], ["vibration", false]]: Settings.values[pair[0]] = pair[1]
	ProgressLab.somebody_new(); main = load("res://main.tscn").instantiate(); add_child(main); await wait(0.4)
	var d: Dictionary = Progress.data.duplicate(true); d.characters = true
	for i in Catalog.all(): d.owned[i.id] = {"how": "gift", "price": 0, "when": 1}
	ProgressLab.put(d)
	main._practice_port = 45555 + randi() % 300; main._token = "x"; main._mode = main.Mode.PRACTICE; main.server = GameServer.new(); main.add_child(main.server); var o: GameServer.Options = main._options(); o.bots = false; o.bot_fill = 0; main.server.start(o); main._connect_to("127.0.0.1", o.port, "x")
	while main.client.status != GameClient.Status.PLAYING or main.overlay == null: await wait(0.2)
	main.overlay.deployed.emit(0); while not main.client.alive: await wait(0.1)
	await wait(0.4); await keyboard(); await controller()
	print("%d checks, %d failed" % [n, bad]); get_tree().quit(bad)

func t_binds() -> void:
	print("binds"); Settings.binds = {}; ok("as they come", InputSetup.binds("weapon_3", 0) == ["k:3"] and InputSetup.binds("weapon_4", 0) == ["k:4"] and InputSetup.binds("weapon_3", 1) == [] and InputSetup.binds("quick_melee", 0) == ["k:F"] and InputSetup.binds("quick_melee", 1) == ["b:8"])
	Settings.binds = {"ability/0": ["k:3"], "chat/0": ["k:T", "k:4"], "crouch/1": ["b:8"]}; ok("a key the player gave to something else stays there", InputSetup.binds("weapon_3", 0) == [] and InputSetup.binds("weapon_4", 0) == [] and InputSetup.binds("weapon_3", 1) == [] and InputSetup.binds("ability", 0) == ["k:3"] and InputSetup.binds("chat", 0) == ["k:T", "k:4"]); ok("and everything else as before", InputSetup.binds("weapon_1", 0) == ["k:1"] and InputSetup.binds("swap_gun", 0) == ["m:4", "m:5"] and InputSetup.binds("crouch", 0) == ["k:Ctrl"])
	InputSetup.apply(); var e := InputEventKey.new(); e.physical_keycode = KEY_3; e.pressed = true; ok("one key, one thing", e.is_action("ability") and not e.is_action("weapon_3")); Settings.binds["weapon_3/0"] = ["k:X"]; ok("another key for it works", InputSetup.binds("weapon_3", 0) == ["k:X"]); Settings.binds = {}; InputSetup.apply()

func keyboard() -> void:
	print("keyboard"); await fresh(); InputSetup.using_pad = false
	for row: Array in [[KEY_2, 1], [KEY_3, 2], [KEY_1, 0], [KEY_3, 2], [KEY_2, 1], [KEY_1, 0]]: await tap(row[0]); await wait(0.1); ok("key %d" % (row[1] + 1), s().slot == row[1] and me().state.slot == row[1], s().slot)
	await wait(0.6); var seen: Array[int] = []; for i in 3: await wheel(MOUSE_BUTTON_WHEEL_DOWN); seen.append(s().slot)
	for i in 3: await wheel(MOUSE_BUTTON_WHEEL_UP); seen.append(s().slot)
	ok("the wheel goes through them, both ways, without the grenade", seen == [1, 2, 0, 2, 1, 0], seen); await wait(0.6)
	await tap(KEY_4); await wait(0.5); ok("key 4: the grenade", s().holding and s().picked and me().state.holding); mouse(MOUSE_BUTTON_LEFT, true); await wait(0.6); ok("holding the left button pulls back", s().pull_t > 20 and me().state.pull_t > 15, s().pull_t); mouse(MOUSE_BUTTON_RIGHT, true); await wait(0.1); mouse(MOUSE_BUTTON_RIGHT, false); mouse(MOUSE_BUTTON_LEFT, false); await wait(0.3); ok("the right button calls it off", s().pull_t == 0 and s().holding and s().grenades == 1)
	await wheel(MOUSE_BUTTON_WHEEL_DOWN); await wait(0.1); ok("the wheel goes back to the gun first", s().slot == 0 and not s().holding, [s().slot, s().holding]); await tap(KEY_4); await wait(0.5); mouse(MOUSE_BUTTON_LEFT, true); await wait(1.4); ok("all the way back", s().pulled() == 1.0); mouse(MOUSE_BUTTON_LEFT, false); await wait(0.25); ok("letting go throws it", s().grenades == 0 and main.server.grenades.size() == 1); await wait(0.6); ok("the gun is back", s().slot == 0 and not s().holding and main.client._want == 0, main.client._want)
	await tap(KEY_4); await wait(0.3); ok("nothing without a grenade", not s().holding and s().slot == 0 and main.client._want == 0); me().state.grenades = 1; await wait(0.5); ok("and a new one doesn't jump into the hand", not s().holding and s().grenades == 1); await tap(KEY_G); await wait(0.3); ok("G throws at once", s().grenades == 0 and main.server.grenades.size() >= 1)
	await fresh(1); main.client.pitch = -0.7; await tap(KEY_4); await wait(0.4); ok("the claymore in the hand", s().holding); mouse(MOUSE_BUTTON_LEFT, true); await wait(0.1); mouse(MOUSE_BUTTON_LEFT, false); await wait(0.3); ok("a click puts it down", main.server.mines.size() == 1 and s().grenades == 0, main.server.mines.size()); await wait(0.5); ok("no shot with that click", s().ammo == 25, s().ammo)
	await quick_tests()
	await fresh(1); main.client.pitch = -0.7; await tap(KEY_G); await wait(0.4); ok("G takes the claymore out", s().holding and not s().picked); await tap(KEY_1); await wait(0.3); ok("key 1 puts it away", not s().holding and s().grenades == 1); await tap(KEY_G); await wait(0.4); await tap(KEY_G); await wait(0.3); ok("so does G", not s().holding and s().grenades == 1)

# Watches one quick melee: the weapon comes out, one swing is used, and the slot from before is back.
func quick(what: String, back: int) -> void:
	var hit := false
	for i in 40: await wait(0.05); hit = hit or (s().melee_cd > 0 and me().state.melee_cd > 0)
	ok(what + ": hits and goes back", saw_out and hit and s().slot == back and me().state.slot == back and main.client._want == back and main.client._quick_back == -1, [saw_out, hit, s().slot, main.client._want])

func quick_tests() -> void:
	for m in 4:
		await fresh(0, m); ok("melee %d in the kit" % m, main.client.kit.melee_pick == m, main.client.kit.melee.display_name); saw_out = false; await tap(KEY_F); await quick("F with " + main.client.kit.melee.display_name, 0)
	await tap(KEY_2); await wait(0.6); saw_out = false; await tap(KEY_F); await quick("from the second weapon", 1)
	await tap(KEY_1); await wait(0.6); s().ammo = 5; me().state.ammo = 5; await tap(KEY_R); await wait(0.2); saw_out = false; await tap(KEY_F); await quick("in the middle of a reload", 0)
	await tap(KEY_4); await wait(0.5); saw_out = false; await tap(KEY_F); await quick("with a grenade in the hand", 0); ok("the grenade is not used up", s().grenades == 1 and not s().holding)
	await tap(KEY_3); await wait(0.6); saw_out = false; await tap(KEY_F); await quick("with the melee weapon out already", 2)
	await tap(KEY_1); await wait(0.6); await tap(KEY_F); await tap(KEY_2); await wait(1.2); ok("another key during it wins", s().slot == 1 and main.client._quick_back == -1, s().slot); await tap(KEY_1); await wait(0.6)

func controller() -> void:
	print("controller"); await fresh(); pad(JOY_BUTTON_DPAD_RIGHT, true); pad(JOY_BUTTON_DPAD_RIGHT, false); await wait(0.1); ok("a controller", InputSetup.using_pad); var seen: Array[int] = []
	for i in 4: await push(JOY_BUTTON_Y); await wait(0.15); seen.append(s().slot)
	ok("Y goes back and forth between the two guns", seen == [1, 0, 1, 0], seen); saw_out = false; await push(JOY_BUTTON_RIGHT_STICK); await quick("the right stick", 0)
	await push(JOY_BUTTON_Y); await wait(0.6); saw_out = false; await push(JOY_BUTTON_RIGHT_STICK); await quick("the same with the second weapon", 1); await push(JOY_BUTTON_RIGHT_STICK); await push(JOY_BUTTON_Y); await wait(1.0); ok("Y during it: the other gun", s().slot == 0, s().slot)
	await push(JOY_BUTTON_RIGHT_SHOULDER, 0.08); await wait(0.25); ok("a tap on RB: the quick throw", s().grenades == 0 and main.server.grenades.size() == 1)
	await fresh(); pad(JOY_BUTTON_RIGHT_SHOULDER, true); await wait(0.8); ok("holding RB takes it out and pulls it back", s().holding and s().pull_t > 10 and s().grenades == 1, s().pull_t); await wait(1.0); ok("all the way", s().pulled() == 1.0); pad(JOY_BUTTON_RIGHT_SHOULDER, false); await wait(0.25); ok("letting go throws it", s().grenades == 0 and main.server.grenades.size() == 1); await wait(0.5); ok("the gun is back", not s().holding and main.client._want == 0)
	await fresh(); pad(JOY_BUTTON_RIGHT_SHOULDER, true); await wait(0.8); axis(JOY_AXIS_TRIGGER_LEFT, 1.0); await wait(0.15); axis(JOY_AXIS_TRIGGER_LEFT, 0.0); ok("LT calls it off", s().pull_t == 0 and s().grenades == 1); pad(JOY_BUTTON_RIGHT_SHOULDER, false); await wait(0.3); ok("nothing flew", main.server.grenades.is_empty() and s().holding); axis(JOY_AXIS_TRIGGER_RIGHT, 1.0); await wait(0.5); ok("RT pulls back too", s().pull_t > 10, s().pull_t); axis(JOY_AXIS_TRIGGER_RIGHT, 0.0); await wait(0.3); ok("and throws", s().grenades == 0)
	await fresh(); pad(JOY_BUTTON_RIGHT_SHOULDER, true); await wait(0.7); await push(JOY_BUTTON_Y); await wait(0.2); pad(JOY_BUTTON_RIGHT_SHOULDER, false); await wait(0.3); ok("Y instead: back to the gun, nothing flew", s().slot == 0 and not s().holding and s().grenades == 1 and main.server.grenades.is_empty(), [s().slot, s().holding, s().grenades])
	await fresh(1); main.client.pitch = -0.7; await push(JOY_BUTTON_RIGHT_SHOULDER); await wait(0.4); ok("RB takes out the claymore", s().holding); axis(JOY_AXIS_TRIGGER_RIGHT, 1.0); await wait(0.12); axis(JOY_AXIS_TRIGGER_RIGHT, 0.0); await wait(0.3); ok("RT puts it down", main.server.mines.size() >= 1 and s().grenades == 0)
