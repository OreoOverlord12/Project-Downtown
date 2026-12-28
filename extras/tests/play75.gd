extends Node
# A drawn match with a real player's game: things break around them. Run it like break_shots.gd. Pictures go to --out=/tmp/p75
var sv: GameServer; var c: GameClient; var out := "/tmp/p75"
func ticks(n: int) -> void: for i in n: await get_tree().physics_frame
func snap(name_: String) -> void: RenderingServer.render_loop_enabled = true; await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s_%s.jpg" % [out, name_], 0.88); RenderingServer.render_loop_enabled = false
func _ready() -> void:
	for q in OS.get_cmdline_user_args(): if q.begins_with("--out="): out = q.trim_prefix("--out=")
	RenderingServer.render_loop_enabled = false; InputSetup.apply(); Settings.values["voice"] = 0
	sv = GameServer.new(); add_child(sv); var o := GameServer.Options.new(); o.use_internet = false; o.bots = true; o.bot_fill = 6; o.port = 25990; o.score_limit = 0; o.time_limit_minutes = 0; sv.start(o); await ticks(20)
	c = GameClient.new(); add_child(c); c.join("127.0.0.1", 25990, "Tester", 0); while c.status != GameClient.Status.PLAYING: await ticks(1)
	RenderingServer.render_loop_enabled = true; var t := Time.get_ticks_msec(); await c.warm_up(); print("warm up ", Time.get_ticks_msec() - t, " ms"); RenderingServer.render_loop_enabled = false
	c.deploy(0); while not c.alive: await ticks(5)
	var me: GameServer.Player = sv.players[c.my_id]; me.protect_until = 1 << 29; var worst := 0; var broke := 0
	var spots := [[Vector3(-5.5, 0.2, 5.6), 90.0], [Vector3(-15, 0.2, -19), 0.0], [Vector3(2, 0.2, -11), 60.0], [Vector3(-46, 0.2, 10), 200.0]]
	for k in spots.size():
		me.health = 150; me.state.pos = spots[k][0]; me.state.vel = Vector3.ZERO; await ticks(30); c.yaw = deg_to_rad(spots[k][1]); c.pitch = -0.08; await ticks(20); await snap("%d_before" % k)
		var bot: GameServer.Player = sv.players.values().filter(func(p): return p.is_bot and p.team != me.team)[0]
		for j in 7: me.health = 150; var at: Vector3 = me.state.pos + Vector3(-sin(c.yaw), 0.05, -cos(c.yaw)) * (3.5 + j * 2.0) + Vector3(randf_range(-2, 2), 0.3, randf_range(-2, 2)); sv._boom(bot, at, 5.0, 175.0, 0.0, sv.tick, 0, Protocol.Kill.GRENADE, [me.id]); await ticks(3)
		for j in 26: await get_tree().process_frame; var u := Time.get_ticks_usec(); c.props.update(c.view_now(), 0.0); worst = maxi(worst, Time.get_ticks_usec() - u)
		await snap("%d_during" % k); await ticks(140); me.state.pos = spots[k][0]; await ticks(20); await snap("%d_after" % k)
	print("worst picture's work for breaking things ", worst, " us; shown broken ", c.props.shown_broken, ", on the host ", sv.world.props.filter(func(p): return p.broken).size(), ", pieces lying around ", c.props._shards.size() + c.props._toppled.size())
	sv._new_match(); await ticks(90); print("after a new match: ", c.world.props.filter(func(p): return p.broken).size(), " broken, ", c.props._shards.size(), " pieces"); c.leave(); sv.stop(); get_tree().quit()
