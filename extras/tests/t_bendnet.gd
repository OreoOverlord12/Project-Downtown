extends Node
# A real player as James shoots just past a walking bot during Hellfire, over a slow connection. Does his own screen agree with the server?
class Walker extends BotBrain:
	var dir := 1; var turn := 0
	func on_spawn(_y: float) -> void: pass
	func on_hurt(_b: GameServer.Player) -> void: pass
	func think() -> PlayerCmd:
		var c := _cmd; c.buttons = 0; turn += 1
		if turn % 90 == 0: dir = -dir
		c.move_x = 90 * dir; c.move_y = 0; c.set_look(PI / 2, 0); return c
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + k + "="): return a.substr(a.find("=") + 1)
	return d
var hits := {}; var shots := 0; var want := []
func _ready() -> void:
	InputSetup.apply(); var sv := GameServer.new(); add_child(sv); var o := GameServer.Options.new(); o.port = int(arg("port", "24555")); o.use_internet = false; o.score_limit = 0; o.time_limit_minutes = 0; o.bot_fill = 1; sv.start(o)
	while not sv.running: await get_tree().process_frame
	var c := GameClient.new(); c.mode = "practice"; add_child(c); c.join("127.0.0.1", int(arg("via", str(o.port))), "Tester", 3); while c.status != GameClient.Status.PLAYING or c.roster.size() < 2: await get_tree().process_frame
	c.deploy(3); while not c.alive: await get_tree().process_frame
	var me: GameServer.Player; var foe: GameServer.Player
	for p: GameServer.Player in sv.players.values():
		if p.is_bot and p.team != c.my_team(): foe = p
		elif not p.is_bot: me = p
	foe.brain = Walker.new(sv, foe, 0); while not foe.alive: await get_tree().process_frame
	me.protect_until = 0; me.state.pos = Vector3(-24, 0.05, 0.5); var base := Vector3(-12, 0.05, 0.5)
	var predicted := {}; var confirmed := {}; var plan := {}; var gaps := {}
	c.hit.connect(func(_a: int, f: int, _s: Vector3, early: bool) -> void: if early: predicted[c.seq] = f)
	var G := {"gap": 0.05}
	c.input_override = func(g: GameClient, cmd: PlayerCmd) -> void:
		cmd.buttons = PlayerCmd.AIM
		if g.state.ability_cd == 0 and g.state.ability_t == 0: cmd.buttons |= PlayerCmd.ABILITY
		var r: RemotePlayer = g.remotes.get(foe.id)
		if r == null or not r.has_position(g.clock.view_tick()): return
		var at := r.pos_at(cmd.view_tick()) + Vector3(0, 1.0, 0); var eye := g.state.eye(); var to := at - eye; var flat := Vector3(to.x, 0, to.z).normalized(); var side := Vector3(-flat.z, 0, flat.x)
		at += side * (g.defs[r.class_index].body_radius + float(G.gap)) * (1.0 if (g.seq / 80) % 2 == 0 else -1.0); to = at - eye; g.yaw = atan2(-to.x, -to.z); g.pitch = atan2(to.y, Vector2(to.x, to.z).length()); g._stop_kick()
		if g.state.ability_t > 10 and g.state.fire_cd == 0 and g.state.ammo > 0 and g.state.reload_t == 0 and g.state.aim_amount(g.defs[3].primary) > 0.95: cmd.buttons |= PlayerCmd.FIRE; gaps[g.seq] = G.gap; G.gap = randf_range(-0.02, 0.13)
	# The server's word on every shot
	var secs := float(arg("secs", "60")); var end := Time.get_ticks_msec() + int(secs * 1000); var dmg := me.damage; var results := {}
	while Time.get_ticks_msec() < end:
		await get_tree().physics_frame
		foe.health = 5000; foe.protect_until = 0; me.health = 110; me.state.ability_cd = mini(me.state.ability_cd, 30)
		if absf(foe.state.pos.z - 0.5) > 2.2 or absf(foe.state.pos.x + 12) > 1.0: foe.state.pos = base
		if me.damage != dmg: results[me.last_seq] = me.damage - dmg; dmg = me.damage
	for i in 40: await get_tree().physics_frame
	var both := 0; var only_me := []; var only_server := []; var none := 0
	for q: int in gaps:
		var s := false; for k in range(q, q + 1): s = s or results.has(k)
		var p := predicted.has(q)
		if s and p: both += 1
		elif p: only_me.append("%.1f cm" % (gaps[q] * 100))
		elif s: only_server.append("%.1f cm" % (gaps[q] * 100))
		else: none += 1
	var early := gaps.keys().filter(func(q: int) -> bool: return gaps[q] < 0.095); var late := gaps.keys().filter(func(q: int) -> bool: return gaps[q] > 0.105)
	print("ping %d ms, %d shots: hit on both %d, missed on both %d, only on his screen %s, only on the server %s" % [roundi(c.ping_ms), gaps.size(), both, none, only_me, only_server])
	print("aimed up to 9.5 cm past: %d of %d hit; more than 10.5 cm past: %d of %d hit" % [early.filter(func(q: int) -> bool: return results.has(q)).size(), early.size(), late.filter(func(q: int) -> bool: return results.has(q)).size(), late.size()])
	print("corrections ", c.stat_corrections); c.leave(); sv.stop(); get_tree().quit()
