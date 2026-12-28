extends Node
const ProgressLab := preload("res://extras/tests/progress_lab.gd")
# Pictures out of a real match for 0.8.1. --only=fists,knuckles,sledge,nade,stubby,daze,other --out=/tmp/g81
var main: Node; var keys := [0, 0]; var n := 0; var hold := Vector3(-16, 0.1, -25.6); var held := true; var safe := true; var out := "/tmp/g81"; var foe_want := -1; var foe_keys := 0
func wait(s: float) -> void:
	RenderingServer.render_loop_enabled = false; await get_tree().create_timer(maxf(s, 0.01)).timeout
func shot(what: String) -> void:
	RenderingServer.render_loop_enabled = true; for i in 2: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [out, n, what]); n += 1; print("shot ", what); RenderingServer.render_loop_enabled = false
func me() -> GameServer.Player: return main.server.players[main.client.my_id]
func bot() -> GameServer.Player:
	for p: GameServer.Player in main.server.players.values(): if p.is_bot and p.decoy_of == 0 and p.team != me().team: return p
	return null
class Doll extends BotBrain:
	var want := 0; var btn := 0; var yaw := 0.0; var cmd := PlayerCmd.new()
	func on_spawn(_y: float) -> void: pass
	func on_hurt(_b: GameServer.Player) -> void: pass
	func think() -> PlayerCmd: cmd.move_x = 0; cmd.move_y = 0; cmd.buttons = btn | PlayerCmd.slot(want); cmd.set_look(yaw, 0.0); return cmd
func _process(_d: float) -> void:
	if main == null or main.server == null or main.client == null or not main.client.alive or not held: return
	var b := bot(); if b != null: b.state.pos = hold; b.state.vel = Vector3.ZERO; b.health = maxi(b.health, 100)
	if safe and me() != null and me().alive: me().health = maxi(me().health, 90)
func gear(main_: int, second: int, nade: int, melee: int) -> void:
	var d: Array[ClassDef] = main.client.defs
	for i in 5: MyGear.pick_main(d[i], main_ if main_ < d[i].primaries.size() else 0); MyGear.pick_second(d[i], second); MyGear.pick_nade(d[i], nade); MyGear.pick_melee(d[i], melee)
func spawn(cls: int, at := Vector3(-29.4, 0.1, -26), yaw := -PI / 2) -> void:
	main.client.deploy(cls); if main.client.alive: main.client.ask_respawn()
	await wait(0.3); while not main.client.alive: await wait(0.1)
	var b := bot(); if b != null and not b.brain is Doll: b.brain = Doll.new(main.server, b, 1); (b.brain as Doll).yaw = PI / 2
	await wait(0.3); me().state.ability_cd = 0; me().state.pos = at; main.client.yaw = yaw; main.client.pitch = 0.0; me().protect_until = 0; await wait(0.4); main.client.dazed = 0.0
func press(k: int, s := 0.08) -> void: keys = [keys[0] | k, 0]; await wait(s); keys = [keys[0] & ~k, 0]
func _ready() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = a.trim_prefix("--only=")
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	for pair: Array in [["window_mode", 0], ["shadows", 0], ["quality", 1], ["antialiasing", 1], ["player_name", "Tester"], ["resolution", 0], ["news_seen", "99"], ["gear", {}], ["volume", 0]]: Settings.values[pair[0]] = pair[1]
	ProgressLab.somebody_new(); main = load("res://main.tscn").instantiate(); add_child(main); await wait(0.4)
	var d: Dictionary = Progress.data.duplicate(true); d.characters = true
	for i in Catalog.all(): d.owned[i.id] = {"how": "gift", "price": 0, "when": 1}
	ProgressLab.put(d)
	main._practice_port = 45555 + randi() % 300; main._token = "x"; main._mode = main.Mode.PRACTICE; main.server = GameServer.new(); main.add_child(main.server); var o: GameServer.Options = main._options(); o.bot_fill = 1; main.server.start(o); main._connect_to("127.0.0.1", o.port, "x")
	while main.client.status != GameClient.Status.PLAYING or main.overlay == null: await wait(0.2)
	main.overlay.deployed.emit(0); while not main.client.alive: await wait(0.1)
	main.client.input_override = func(_g: GameClient, c: PlayerCmd) -> void: c.buttons = keys[0]; c.move_y = keys[1]
	for what in ["fists", "knuckles", "sledge", "nade", "stubby", "daze", "other", "guns", "pad"]:
		if only == "" or what in only.split(","): await call(what)
	print("ok ", n); get_tree().quit()
func fists() -> void:
	gear(0, 0, 0, 0); await spawn(0); hold = Vector3(-27.9, 0.1, -26); main.client._want = 2; await wait(0.6); await shot("fists"); await press(PlayerCmd.FIRE, 0.05); await shot("fists_out"); await wait(0.5); await press(PlayerCmd.FIRE, 0.05); await shot("fists_out2")
	main.client.yaw = -PI / 2 + 1.35; await wait(0.3); await shot("fists_street")
func knuckles() -> void:
	gear(0, 1, 2, 1); await spawn(1); hold = Vector3(-27.9, 0.1, -26); main.client._want = 2; await wait(0.6); await shot("knuckles"); await press(PlayerCmd.FIRE, 0.05); await shot("knuckles_out")
func sledge() -> void:
	gear(1, 0, 0, 3); await spawn(2); hold = Vector3(-27.6, 0.1, -26); main.client._want = 2; await wait(0.6); await shot("sledge"); await press(PlayerCmd.FIRE, 0.05); await wait(0.18); await shot("sledge_up"); await wait(0.10); await shot("sledge_hit"); await wait(0.25); await shot("sledge_after")
func nade() -> void:
	gear(0, 2, 0, 0); hold = Vector3(-14, 0.1, -25.6); await spawn(0); main.client._want = 3; await wait(0.6); await shot("nade"); keys = [PlayerCmd.FIRE, 0]; await wait(0.5); await shot("nade_pull"); await wait(0.8); await shot("nade_full"); keys = [0, 0]; await wait(0.07); await shot("nade_leaves"); await wait(0.1); await shot("nade_gone"); await wait(0.4); await shot("nade_after")
func stubby() -> void:
	gear(0, 2, 0, 0); hold = Vector3(-25.5, 0.1, -25.8); await spawn(3); main.client._want = 1; await wait(0.6); await shot("stubby"); await press(PlayerCmd.FIRE, 0.03); await shot("stubby_fired"); await wait(0.3); await press(PlayerCmd.FIRE, 0.05); await wait(0.7); await shot("stubby_load"); await wait(1.6); keys = [PlayerCmd.AIM, 0]; await wait(0.4); await shot("stubby_aim"); keys = [0, 0]
func daze() -> void:
	gear(0, 0, 0, 0); hold = Vector3(-21, 0.1, -25.6); await spawn(0); await wait(0.4); await shot("clear"); main.client.dazed = 4.0
	var last := 4.0
	for t: float in [3.9, 3.0, 2.0, 1.6, 1.2, 0.8, 0.4]: await wait(last - t); last = t; main.client.dazed = t; await shot("daze_%.1f" % t)
func other() -> void:
	gear(0, 0, 0, 0); await spawn(0); var b := bot(); var doll := b.brain as Doll; hold = Vector3(-26.2, 0.1, -25.2)
	for row: Array in [[0, 0, 0], [0, 1, 1], [2, 0, 3]]:
		b.gear = Gear.new(); b.gear.put(b.next_class, 0, 0, row[0], row[2]); main.server._kill(b, null, Protocol.Kill.FALL, Vector3.ZERO); await wait(5.5); doll.want = 2; await wait(1.2); await shot("other_melee%d" % row[2]); doll.btn = PlayerCmd.FIRE; await wait(0.25); await shot("other_hits%d" % row[2]); doll.btn = 0; await wait(1.2)
	doll.want = 3; await wait(0.8); await shot("other_nade"); doll.btn = PlayerCmd.FIRE; await wait(1.4); await shot("other_nade_back"); doll.btn = 0; await wait(0.22); await shot("other_nade_throw"); await wait(0.2); await shot("other_nade_gone")
func guns() -> void:
	for cls in 5:
		var d: ClassDef = main.client.defs[cls]
		for m in d.primaries.size():
			gear(m, 0, 0, 0); hold = Vector3(-18, 0.1, -25.6); await spawn(cls); await wait(0.6); await shot("g%d%d_hip" % [cls, m]); keys = [PlayerCmd.AIM, 0]; await wait(0.5); await shot("g%d%d_aim" % [cls, m]); keys = [0, 0]; await wait(0.2)
func pad() -> void:
	gear(0, 2, 0, 2); hold = Vector3(-18, 0.1, -25.6); await spawn(0); InputSetup.using_pad = true; await wait(0.8); await shot("pad_hud"); main.client._want = 3; await wait(0.7); await shot("pad_nade")
