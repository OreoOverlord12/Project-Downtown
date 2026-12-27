extends Node
const ProgressLab := preload("res://extras/tests/progress_lab.gd")
# One player presses random buttons over a bad connection, with every class and gun: how often does the host have to correct
# their own game? --secs= --port= (of the relay, or of the host) --bots=0 --seed=
var sv: GameServer; var c: GameClient; var keys := 0; var move := Vector2i.ZERO; var rng := RandomNumberGenerator.new(); var a := {}
func ticks(n: int) -> void: for i in n: await get_tree().physics_frame
func _ready() -> void:
	for q in OS.get_cmdline_user_args(): a[q.get_slice("=", 0).trim_prefix("--")] = q.substr(q.find("=") + 1)
	rng.seed = int(a.get("seed", "1")); seed(rng.seed); InputSetup.apply(); Settings.values["voice"] = 0; Settings.values["gear"] = {}; Settings.values["sights"] = {}
	ProgressLab.somebody_new(); var mine: Dictionary = Progress.data.duplicate(true); mine.characters = true; for i in Catalog.all(): mine.owned[i.id] = {"how": "test", "price": 0, "when": 1}
	ProgressLab.put(mine)
	sv = GameServer.new(); add_child(sv); var o := GameServer.Options.new(); o.use_internet = false; o.bots = a.get("bots", "0") != "0"; o.bot_fill = int(a.get("bots", "0")); o.port = 25700; o.score_limit = 0; o.time_limit_minutes = 0; sv.start(o); await ticks(10)
	c = GameClient.new(); add_child(c); c.join("127.0.0.1", int(a.get("port", "25700")), "Ann", 0); c.controls_on = true
	for k in 900: await ticks(1); if c.status == GameClient.Status.PLAYING: break
	print("status ", c.status, " ping ", c.ping_ms if "ping_ms" in c else -1); c.input_override = func(g: GameClient, k: PlayerCmd) -> void: k.buttons = keys; k.move_x = move.x; k.move_y = move.y; g.yaw += rng.randf_range(-0.04, 0.04); g.pitch = clampf(g.pitch + rng.randf_range(-0.03, 0.03), -1.0, 0.9)
	var defs := c.defs; var reasons := {}; var total := 0; var played := 0; var did := {}; var B := [PlayerCmd.FIRE, PlayerCmd.AIM, PlayerCmd.RELOAD, PlayerCmd.ABILITY, PlayerCmd.GRENADE, PlayerCmd.SLOT_LOW, PlayerCmd.SLOT_HIGH, PlayerCmd.JUMP, PlayerCmd.CROUCH, PlayerCmd.SPRINT]
	for life in 999:
		if played > int(a.get("secs", "60")) * 60: break
		var cls := life % 5; MyGear.pick_main(defs[cls], rng.randi() % defs[cls].primaries.size()); MyGear.pick_second(defs[cls], rng.randi() % defs[cls].secondaries.size()); MyGear.pick_nade(defs[cls], rng.randi() % 4); MyGear.pick_melee(defs[cls], rng.randi() % 4); c.send_look()
		if c.alive: c.ask_respawn()
		await ticks(20); c.deploy(cls); keys = 0; move = Vector2i.ZERO
		for i in 900: await ticks(1); if c.alive and c.class_index == cls: break
		if not c.alive: continue
		await ticks(30); var p: GameServer.Player = sv.players[c.my_id]; var want := MyGear.all(defs).outfit(defs[cls], cls); if c.kit.primary.model != want.primary.model or c.kit.secondary.model != want.secondary.model or c.kit.grenade.model != want.grenade.model or c.kit.melee.model != want.melee.model or p.kit.primary.model != c.kit.primary.model: print("WRONG GUNS ", c.kit.primary.model, " ", p.kit.primary.model, " ", want.primary.model)
		p.ready_at.fill(0); p.state.ability_cd = 0; await ticks(30); var before := c.stat_corrections; var life_t := 0
		while c.alive and life_t < 900:
			if life_t % 9 == 0:
				var k: int = B[rng.randi() % B.size()]; keys = keys ^ k; if rng.randf() < 0.3: keys &= ~(PlayerCmd.FIRE | PlayerCmd.GRENADE | PlayerCmd.ABILITY | PlayerCmd.RELOAD)
				if rng.randf() < 0.35: move = Vector2i([-127, 0, 127][rng.randi() % 3], [-127, 0, 127, 127][rng.randi() % 4])
			if life_t % 300 == 299: p.state.ability_cd = mini(p.state.ability_cd, 5); await ticks(1); before = c.stat_corrections if c.stat_corrections - before <= 1 else before
			await ticks(1); life_t += 1; played += 1
			if c.stat_corrections > before: total += c.stat_corrections - before; var why := "%s %s: %s" % [defs[cls].display_name, c.kit.primary.model, c.stat_last_fix]; reasons[why] = reasons.get(why, 0) + 1; before = c.stat_corrections
	print("%.0f s played, %d corrections, %.2f a minute" % [played / 60.0, total, total * 3600.0 / played])
	var list := reasons.keys(); list.sort_custom(func(x, y) -> bool: return reasons[x] > reasons[y]); for r in list.slice(0, 25): print("   ", reasons[r], "x ", r)
	c.leave(); sv.stop(); get_tree().quit()
