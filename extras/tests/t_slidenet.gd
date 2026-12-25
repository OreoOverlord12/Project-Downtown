extends Node
# Sliding and Bob's charge over a real connection: does the player's own game agree with the server, and what do others see?
var sv: GameServer; var cl: Array[GameClient] = []; var fails := 0; var keys := [0, 127]
func ok(what: String, good: bool) -> void:
	print("  ", "ok   " if good else "FAIL ", what); if not good: fails += 1
func ticks(n: int) -> void: for i in n: await get_tree().physics_frame
func srv(i: int) -> GameServer.Player: return sv.players[cl[i].my_id]
func put(i: int, pos: Vector3, yaw: float) -> void:
	srv(i).state.pos = pos; srv(i).state.vel = Vector3.ZERO; cl[i].yaw = yaw; await ticks(25)
func _ready() -> void:
	InputSetup.apply(); Settings.values["voice"] = 0; sv = GameServer.new(); add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.bots = false; o.bot_fill = 0; o.port = 25611; o.score_limit = 0; o.time_limit_minutes = 0; sv.start(o); await ticks(10)
	for i in 2:
		GameClient._secret = "player %d" % i; var c := GameClient.new(); add_child(c); c.join("127.0.0.1", 25611, ["Ann", "Ben"][i], 0); cl.append(c); c.controls_on = true
		for k in 600: await ticks(1); if c.status == GameClient.Status.PLAYING: break
	cl[0].input_override = func(_g: GameClient, k: PlayerCmd) -> void: k.buttons = keys[0]; k.move_y = keys[1]
	cl[1].input_override = func(_g: GameClient, k: PlayerCmd) -> void: k.buttons = 0; k.move_y = 0
	var S := PlayerCmd.SPRINT; var C := PlayerCmd.CROUCH; var me := cl[0]; var lane := Vector3(-29.4, 0.1, -26)
	for cls: int in [0, 1, 2, 3]:
		me.deploy(cls); cl[1].deploy(0); keys = [0, 0]
		if me.alive and me.class_index != cls: me.ask_respawn()
		for i in 1200: await ticks(1); if me.alive and me.class_index == cls and cl[1].alive: break
		var who := me.defs[cls].display_name; srv(0).state.ability_cd = 0; await put(0, lane, -PI / 2); await ticks(20); var fixes := me.stat_corrections; keys = [S, 127]; await ticks(45); var top := Vector2(me.state.vel.x, me.state.vel.z).length(); keys[0] = S | C
		var seen := false; var slid := 0; var fell := 0.0
		for i in 60: await ticks(1); slid = maxi(slid, me.state.slide_t); seen = seen or (cl[1].remotes[me.my_id].shown_flags & Protocol.F_SLIDE) != 0; if i == 20: fell = me.state.eye().y - me.state.pos.y
		ok("%s: %.1f m/s, slide %d ticks, the other one sees it %s, eyes at %.2f m, corrections %d" % [who, top, slid, seen, fell, me.stat_corrections - fixes], (slid > 50 and seen) == (cls != 1) and me.stat_corrections - fixes <= 1); keys = [0, 0]; await ticks(40)
	print("Bob's charge"); me.deploy(1); me.ask_respawn(); await ticks(5)
	for i in 1200: await ticks(1); if me.alive and me.class_index == 1: break
	srv(0).state.ability_cd = 0; await put(0, lane, -PI / 2); await ticks(20); var fixes := me.stat_corrections; keys = [PlayerCmd.ABILITY, 0]; await ticks(6); keys = [PlayerCmd.JUMP, 0]; ok("charging", me.state.charging)
	var before := me.yaw; var from := me.state.charge_yaw; var t0 := Time.get_ticks_usec(); var high := 0.0
	for i in 40: me._turn(0.4, 0.0); await get_tree().process_frame; high = maxf(high, me.state.vel.y)
	var secs := (Time.get_ticks_usec() - t0) / 1e6; var view := rad_to_deg(absf(angle_difference(before, me.yaw))) / secs; var run := absf(wrapi(me.state.charge_yaw - from, -32768, 32768)) * 360.0 / 65536.0 / secs
	ok("spinning the mouse: the view turns %.0f and he turns %.0f degrees a second" % [view, run], view < 99.0 and view > 70.0 and run < 99.0 and run > 60.0); ok("the jump key does nothing", high < 0.5); keys = [0, 0]
	await ticks(150); ok("over, corrections %d %s" % [me.stat_corrections - fixes, me.stat_last_fix], not me.state.charging and me.stat_corrections - fixes <= 2); before = me.yaw; me._turn(1.0, 0.0); ok("then the view is free again", absf(angle_difference(before, me.yaw)) > 0.9)
	srv(0).state.ability_cd = 0; await ticks(20); keys = [PlayerCmd.JUMP, 0]; await ticks(6); keys = [PlayerCmd.ABILITY, 0]; await ticks(5); ok("no charge in the middle of a jump", not me.state.charging)
	print("failed: ", fails); sv.stop(); get_tree().quit()
