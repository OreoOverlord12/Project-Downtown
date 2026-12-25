extends Node
var main: Node; var t0 := 0.0
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func say(s: String) -> void: print("%5.1f %s" % [Time.get_ticks_msec() / 1000.0 - t0, s])
func _ready() -> void:
	main = load("res://main.tscn").instantiate(); add_child(main)
	Settings.values["shadows"] = 0; Settings.values["antialiasing"] = 0; Settings.values["resolution"] = 144; Settings.values["quality"] = 0; Settings.values["vibration"] = false; Settings.apply()
	Settings.put("class_index", 0); Settings.put("host_bots", false)
	t0 = Time.get_ticks_msec() / 1000.0
	say("MENU")
	while true:
		await wait(0.5)
		var c: GameClient = main.client
		var focus := get_viewport().gui_get_focus_owner()
		if c == null: say("menu page=%s focus=%s" % [main.menu._page if main.menu else "-", (focus as Button).text if focus is Button else str(focus)])
		else: say("st=%d alive=%s pos=(%.1f,%.1f,%.1f) yaw=%.2f pitch=%.2f ammo=%d cls=%d aim=%d abcd=%d slot=%d sprint=%s crouch=%d car=%s v=%.1f overlay=%s mouse=%d pad=%s fps=%d" % [c.status, c.alive, c.state.pos.x, c.state.pos.y, c.state.pos.z, c.yaw, c.pitch, c.state.ammo, c.class_index, c.state.aim_t, c.state.ability_cd, c.state.slot, c.state.sprinting, c.state.crouch, c.state.car_on, Vector2(c.state.vel.x, c.state.vel.z).length(), main.overlay.get_script().get_global_name() if main.overlay else "-", Input.mouse_mode, InputSetup.using_pad, Engine.get_frames_per_second()])
