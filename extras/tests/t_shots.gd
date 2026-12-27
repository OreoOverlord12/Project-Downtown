extends SceneTree
# How many body and head shots does everybody take, really? Uses the server's own shooting code.
class Still extends BotBrain:
	var want := PlayerCmd.new(); var yaw := 0.0; var pitch := 0.0; var fire := false; var slot1 := false
	func on_spawn(_y: float) -> void: pass
	func on_hurt(_b: GameServer.Player) -> void: pass
	func think() -> PlayerCmd: want.buttons = PlayerCmd.AIM | (PlayerCmd.FIRE if fire else 0) | (PlayerCmd.SLOT_LOW if slot1 else 0); want.move_x = 0; want.move_y = 0; want.set_look(yaw, pitch); return want
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var sv := GameServer.new(); get_root().add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.bots = false; o.port = 24700 + randi() % 90; o.score_limit = 0; o.time_limit_minutes = 0
	await sv.start(o); sv.set_physics_process(false)
	for i in 5: await physics_frame
	for g in 5:
		var gun: WeaponDef = [sv.defs[0].primary, sv.defs[1].primary, sv.defs[2].primary, sv.defs[3].primary, sv.defs[0].secondary][g]; var txt := "%-16s" % gun.display_name
		for victim in 4:
			txt += " | %s:" % sv.defs[victim].display_name
			for part in ["body", "head"]:
				for dist: float in [4.0, 40.0]:
					var counts: Array[int] = []
					for round in (9 if gun.pellets > 1 else 3):
						sv.players.clear(); var ps: Array[GameServer.Player] = []
						for k in 2:
							var p := GameServer.Player.new(); p.id = k + 1; p.is_bot = true; p.team = k; p.class_index = (g if g < 4 else 0) if k == 0 else victim; p.next_class = p.class_index; p.brain = Still.new(sv, p, 0); p.name = "x%d" % k; p.deployed = true; sv.players[p.id] = p; ps.append(p); sv._spawn(p); p.gear = Gear.new(); p.kit = p.gear.outfit(sv.defs[p.class_index], p.class_index); p.state.reset(p.state.pos, p.kit, p.team); p.state.slides = false; p.protect_until = 0; p.state.ability_cd = 60000
						ps[0].state.pos = Vector3(-24, 0.05, 0.5); ps[1].state.pos = Vector3(-24 + dist, 0.05, 0.5); ps[1].spawn_yaw = 0
						if g == 4: ps[0].state.slot = 1; ps[0].state.pistol_ammo = 12
						for t in 30: sv._physics_process(1.0 / 60)
						var d := sv.defs[victim]; var aim := ps[1].state.pos + Vector3(0, d.height(0) - d.head_radius if part == "head" else d.height(0) * 0.6, 0) - ps[0].state.eye(); var b: Still = ps[0].brain; b.yaw = atan2(-aim.x, -aim.z); b.pitch = atan2(aim.y, Vector2(aim.x, aim.z).length()); var n := 0; var guard := 0
						while ps[1].alive and n < 40 and guard < 3000:
							guard += 1; b.want.buttons = 0; b.fire = guard % 2 == 0; b.slot1 = g == 4
							ps[0].state.ammo = mini(5, gun.magazine); ps[0].state.pistol_ammo = 5; ps[0].state.reload_t = 0; ps[0].state.heat = 0
							var had := ps[0].state.loaded(); sv._physics_process(1.0 / 60)
							if ps[0].state.loaded() < had: n += 1
						counts.append(n)
					counts.sort(); txt += " %s@%.0f=%d" % [part, dist, counts[counts.size() / 2]]
		print(txt)
	quit()
