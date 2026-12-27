extends SceneTree
# James's bending Hellfire bullets, shot by shot with the server's own code.
class Still extends BotBrain:
	var want := PlayerCmd.new(); var yaw := 0.0; var pitch := 0.0; var btn := 0
	func on_spawn(_y: float) -> void: pass
	func on_hurt(_b: GameServer.Player) -> void: pass
	func think() -> PlayerCmd: want.buttons = btn; want.move_x = 0; want.move_y = 0; want.set_look(yaw, pitch); return want
var sv: GameServer; var fails := 0; const SPOT := Vector3(-24, 0.05, 0.5)
func ok(what: String, good: bool) -> void:
	printerr("  ", "ok   " if good else "FAIL ", what); if not good: fails += 1
func _initialize() -> void: run.call_deferred()
func step(n := 1) -> void: for i in n: sv._physics_process(1.0 / 60)
func add(id: int, team: int, cls: int, at: Vector3) -> GameServer.Player:
	if id == 1: sv.drops.clear()
	var p := GameServer.Player.new(); p.id = id; p.is_bot = true; p.team = team; p.class_index = cls; p.next_class = cls; p.brain = Still.new(sv, p, 0); p.name = "x%d" % id; p.deployed = true; sv.players[id] = p; sv._spawn(p); p.gear = Gear.new(); p.kit = p.gear.outfit(sv.defs[p.class_index], p.class_index); p.state.reset(p.state.pos, p.kit, p.team); p.state.slides = false; p.protect_until = 0; p.state.pos = at; p.state.ability_cd = 0; return p
# One shot by James at "far" meters, "side" meters beside the middle and "high" above the feet. Returns health left.
func shot(cls: int, side: float, high: float, how := "scope", far := 9.0, down := false, their_team := 1) -> int:
	sv.scores.assign([0, 0]); sv.phase = Protocol.Phase.PLAYING; sv.phase_end_tick = 0; sv.players.clear()
	sv.car_fires.reset(); var me := add(1, 0, 3, SPOT); var o := add(2, their_team, cls, SPOT + Vector3(far, 0, 0)); var b: Still = me.brain; var gun := PlayerCmd.SLOT_LOW if how == "pistol" else 0
	if down: (o.brain as Still).btn = PlayerCmd.CROUCH
	b.btn = gun; step(50); if how != "off": b.btn = gun | PlayerCmd.ABILITY; step(2)
	b.btn = gun | (0 if how == "hip" else PlayerCmd.AIM); step(50); o.state.pos = Vector3(SPOT.x + far, me.state.pos.y, SPOT.z); o.state.vel = Vector3.ZERO
	var g := o.state.pos + Vector3(0, high, side) - me.state.eye(); b.yaw = atan2(-g.x, -g.z); b.pitch = atan2(g.y, Vector2(g.x, g.z).length()); step(2)
	if how == "hip": seed_spread(me, g)
	var had := me.state.loaded(); b.btn |= PlayerCmd.FIRE; var n := 0; while me.state.loaded() == had and n < 60: step(); n += 1
	return o.health if o.alive else 0
func seed_spread(_me: GameServer.Player, _g: Vector3) -> void: pass
func run() -> void:
	sv = GameServer.new(); get_root().add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.bots = false; o.port = 24600 + randi() % 90; o.score_limit = 0; o.time_limit_minutes = 0
	await sv.start(o); sv.set_physics_process(false); for i in 5: await physics_frame
	var d := sv.defs; printerr("pulls ", d[3].homing_body, " ", d[3].homing_head)
	for cls in 4:
		var line := "%-6s" % d[cls].display_name; var good := true
		for cm: float in [-2.0, 1.0, 5.0, 9.5, 10.5, 15.0]:
			var left := shot(cls, d[cls].body_radius + cm * 0.01, 1.0); var hit := left < d[cls].health; line += "  %+.1f cm: %s" % [cm, "hit" if hit else "miss"]; good = good and hit == (cm < 10.0)
		ok("past the body   " + line, good)
		line = "%-6s" % d[cls].display_name; good = true; var hy := Ballistics.head_height(d[cls], 0.0)
		for cm: float in [-2.0, 1.0, 3.5, 4.5, 8.0]:
			var left := shot(cls, 0.0, hy + d[cls].head_radius + cm * 0.01); var hit := left < d[cls].health; line += "  %+.1f cm: %s" % [cm, "hit" if hit else "miss"]; good = good and hit == (cm < 4.0) and (not hit or left == 0)
		ok("over the head   " + line, good)
	var bob := d[1]; var line := ""; var top := 0.0; var got := {}
	for cm in range(0, 30, 1):
		var y := Ballistics.head_height(bob, 0.0) - bob.head_radius * 0.6 - cm * 0.01; got[cm] = shot(1, 0.0, y); line += "%d " % got[cm]
	printerr("  Bob, straight ahead, 0..29 cm below where his head shows: ", line); ok("a shot at his neck becomes a head shot, a shot at his chest doesn't", got[2] == 0 and got[7] == 20 and got[20] == 20)
	ok("without Hellfire nothing bends: 1 cm past Jim %d of 150" % shot(0, 0.31, 1.0, "off"), shot(0, 0.31, 1.0, "off") == 150)
	ok("without Hellfire a body hit is the usual 75: %d" % (150 - shot(0, 0.1, 1.0, "off")), shot(0, 0.1, 1.0, "off") == 75)
	ok("pistol doesn't bend: %d" % shot(0, 0.34, 1.0, "pistol"), shot(0, 0.34, 1.0, "pistol") == 150)
	var far_hits := 0; for k in 5: far_hits += int(shot(0, 0.38, 1.0, "scope", 40.0) == 0)
	ok("8 cm past at 40 m: %d of 5 hit" % far_hits, far_hits == 5)
	ok("crouching Jim, 8 cm past: %d left" % shot(0, 0.38, 0.6, "scope", 9.0, true), shot(0, 0.38, 0.6, "scope", 9.0, true) == 0)
	ok("teammates don't attract bullets", shot(0, 0.35, 1.0, "scope", 9.0, false, 0) == 150)
	# Not scoped in: aim a hair past him from the hip many times; every hit must be one the straight line made.
	sv.players.clear(); var me := add(1, 0, 3, SPOT); step(50); (me.brain as Still).btn = PlayerCmd.ABILITY; step(2); (me.brain as Still).btn = 0; step(5); ok("from the hip: not bending, exploding %s" % Loadout.bullets_explode(me.state, d[3]), not Loadout.bullets_bend(me.state, d[3]) and Loadout.bullets_explode(me.state, d[3]))
	(me.brain as Still).btn = PlayerCmd.AIM; step(40); ok("at the scope: bending", Loadout.bullets_bend(me.state, d[3])); (me.brain as Still).btn = PlayerCmd.AIM | PlayerCmd.SLOT_LOW; step(60); ok("pistol out: not", not Loadout.bullets_bend(me.state, d[3]))
	# Cover: a board one meter in front of him hides the side the bullet passes.
	var wall := StaticBody3D.new(); wall.collision_layer = GameConst.LAYER_WORLD; var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(0.05, 3.0, 0.28); cs.shape = bx; wall.add_child(cs); sv.map.add_child(wall); wall.global_position = SPOT + Vector3(8.0, 1.5, 0.19)
	for i in 4: await physics_frame
	ok("behind a board, 8 cm past: %d of 150" % shot(0, 0.38, 1.0), shot(0, 0.38, 1.0) == 150); ok("the other side of the board is open: %d" % shot(0, -0.38, 1.0), shot(0, -0.38, 1.0) == 0)
	wall.free(); for i in 4: await physics_frame
	# Two people: the one that's hit directly counts, not the one the bullet only passes.
	sv.players.clear(); me = add(1, 0, 3, SPOT); var near := add(2, 1, 0, SPOT + Vector3(6, 0, 0.36)); var back := add(3, 1, 0, SPOT + Vector3(12, 0, 0)); var b: Still = me.brain; step(50); b.btn = PlayerCmd.ABILITY; step(2); b.btn = PlayerCmd.AIM; step(50)
	near.state.pos = SPOT + Vector3(6, 0, 0.36); back.state.pos = SPOT + Vector3(12, 0, 0); var g := back.state.pos + Vector3(0, 1.0, 0) - me.state.eye(); b.yaw = atan2(-g.x, -g.z); b.pitch = atan2(g.y, Vector2(g.x, g.z).length()); step(2); var had := me.state.loaded(); b.btn |= PlayerCmd.FIRE; while me.state.loaded() == had: step()
	ok("aimed at the one behind: front %d, behind %d" % [near.health if near.alive else 0, back.health if back.alive else 0], not back.alive)
	# How long one takes, with 15 people around.
	var feet := PackedVector3Array(); var sizes: Array[ClassDef] = []; var downs := PackedFloat32Array(); for i in 8: feet.append(SPOT + Vector3(5 + i * 3, 0, (i % 3) * 1.4 - 1.0)); sizes.append(d[i % 4]); downs.append(0.0)
	var t0 := Time.get_ticks_usec(); for k in 2000: Ballistics.bend(SPOT + Vector3(0, 1.6, 0), Vector3(1, 0, (k % 40) * 0.004 - 0.08).normalized(), 100.0, feet, sizes, downs, 0.1, 0.04, func(_a: Vector3, _b: Vector3) -> bool: return false)
	printerr("one bend takes %.0f us" % ((Time.get_ticks_usec() - t0) / 2000.0)); printerr("failed: ", fails); sv.stop(); quit()
