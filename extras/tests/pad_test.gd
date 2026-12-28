extends Node
var main: Node
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func btn(b: int, hold := 0.12) -> void:
	for p in [true, false]:
		var e := InputEventJoypadButton.new(); e.device = 0; e.button_index = b; e.pressed = p; e.pressure = 1.0 if p else 0.0; Input.parse_input_event(e)
		await wait(hold)
func axis(a: int, v: float) -> void:
	var e := InputEventJoypadMotion.new(); e.device = 0; e.axis = a; e.axis_value = v; Input.parse_input_event(e)
func focus() -> String:
	var f := get_viewport().gui_get_focus_owner()
	return (f as Button).text if f is Button else str(f)
func st(n: String) -> void:
	var c: GameClient = main.client
	if c == null: print("%-34s page=%s focus='%s'" % [n, main.menu._page, focus()])
	else: print("%-34s pos=(%.1f,%.1f,%.1f) yaw=%.2f pitch=%.2f ammo=%d class=%d aim=%d ability_cd=%d slot=%d sprint=%s crouch=%d car=%s overlay=%s pad=%s focus='%s'" % [n, c.state.pos.x, c.state.pos.y, c.state.pos.z, wrapf(c.yaw, -PI, PI), c.pitch, c.state.ammo, c.class_index, c.state.aim_t, c.state.ability_cd, c.state.slot, c.state.sprinting, c.state.crouch, c.state.car_on, main.overlay.get_script().get_global_name() if main.overlay else "-", InputSetup.using_pad, focus()])
func wheel(at: Vector2, n: int) -> void:
	Input.warp_mouse(at); await wait(0.1)
	for i in n:
		for p in [true, false]:
			var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_WHEEL_DOWN; e.pressed = p; e.factor = 1.0; e.position = at; e.global_position = at; get_viewport().push_input(e, true)
		await wait(0.03)
func _ready() -> void:
	main = load("res://main.tscn").instantiate(); add_child(main)
	Settings.values["shadows"] = 0; Settings.values["antialiasing"] = 0; Settings.values["resolution"] = 180; Settings.values["quality"] = 0; Settings.values["vibration"] = false; Settings.values["class_index"] = 0; Settings.values["player_name"] = "Tester"; Settings.apply()
	await wait(1.0); st("title")
	# --- controller only from here
	await btn(JOY_BUTTON_DPAD_DOWN); st("dpad down"); await btn(JOY_BUTTON_DPAD_UP); st("dpad up")
	for i in 3: await btn(JOY_BUTTON_DPAD_DOWN)
	st("down x3"); await btn(JOY_BUTTON_A)
	for i in 60:
		if main.client != null and main.client.status == GameClient.Status.PLAYING and main.overlay != null: break
		if i % 10 == 0: st("waiting")
		await wait(0.3)
	await wait(0.5); st("A = practice")
	await btn(JOY_BUTTON_DPAD_RIGHT); st("dpad right"); await btn(JOY_BUTTON_DPAD_LEFT); await btn(JOY_BUTTON_A); await wait(0.6); st("A = select only"); print("   selected ", main.overlay._current, " alive ", main.client.alive); await btn(JOY_BUTTON_X); await wait(1.2); st("X = deploy")
	axis(JOY_AXIS_LEFT_Y, -1.0); await wait(1.0); axis(JOY_AXIS_LEFT_Y, 0.0); await wait(0.3); st("left stick up 1 s")
	axis(JOY_AXIS_RIGHT_X, 0.6); await wait(0.6); axis(JOY_AXIS_RIGHT_X, 0.0); await wait(0.1); st("right stick right")
	axis(JOY_AXIS_RIGHT_Y, -0.6); await wait(0.5); axis(JOY_AXIS_RIGHT_Y, 0.0); await wait(0.1); st("right stick up")
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0); await wait(0.6); axis(JOY_AXIS_TRIGGER_RIGHT, 0.0); await wait(0.2); st("right trigger")
	await btn(JOY_BUTTON_X); await wait(2.5); st("X = reload")
	await btn(JOY_BUTTON_Y); await wait(0.8); st("Y = pistol"); await btn(JOY_BUTTON_Y); await wait(0.8); st("Y = fists"); await btn(JOY_BUTTON_Y); await wait(0.8); st("Y = rifle")
	axis(JOY_AXIS_LEFT_Y, -1.0); await wait(0.2); await btn(JOY_BUTTON_LEFT_STICK); await wait(0.5); st("stick click = sprint"); axis(JOY_AXIS_TRIGGER_LEFT, 1.0); await wait(0.5); st("left trigger while running"); axis(JOY_AXIS_TRIGGER_LEFT, 0.0); axis(JOY_AXIS_LEFT_Y, 0.0); await wait(0.3)
	await btn(JOY_BUTTON_B); await wait(0.5); st("B = crouch"); await btn(JOY_BUTTON_B); await wait(0.5); st("B = stand")
	await btn(JOY_BUTTON_LEFT_SHOULDER); await wait(0.6); st("LB = RC car"); await btn(JOY_BUTTON_LEFT_SHOULDER); await wait(0.6); st("LB = boom")
	await btn(JOY_BUTTON_DPAD_UP); await wait(0.6); st("dpad up = class screen")
	for i in 3: await btn(JOY_BUTTON_DPAD_RIGHT)
	await btn(JOY_BUTTON_A); await wait(0.5); st("right x3, A = select James"); await btn(JOY_BUTTON_X); await wait(1.2); st("X = deploy James")
	axis(JOY_AXIS_TRIGGER_LEFT, 1.0); await wait(0.6); st("left trigger = scope"); axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await btn(JOY_BUTTON_START); await wait(0.4); st("Start = menu"); await btn(JOY_BUTTON_DPAD_DOWN); st("dpad down"); await btn(JOY_BUTTON_B); await wait(0.4); st("B = back")
	main._quit()
