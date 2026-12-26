extends SceneTree
# How long does a bot need to kill somebody who strafes in the open? Works on old versions too.
class Dummy extends BotBrain:
	var r := RandomNumberGenerator.new()
	var dir := 1.0
	var until := 0
	var cmd := PlayerCmd.new()
	var home := Vector3.ZERO
	func on_spawn(_y: float) -> void: pass
	func on_hurt(_b: GameServer.Player) -> void: pass
	func think() -> PlayerCmd:
		if server.tick >= until:
			dir = [-1.0, 1.0][r.randi() % 2]; until = server.tick + r.randi_range(20, 70)
			if (me.state.pos - home).z > 2.0: dir = -1.0
			if (me.state.pos - home).z < -2.0: dir = 1.0
		var want := Vector3(0, 0, dir)
		var l := want.rotated(Vector3.UP, -PI * 0.5)
		cmd.move_x = clampi(roundi(l.x * 127), -127, 127); cmd.move_y = clampi(roundi(-l.z * 127), -127, 127)
		cmd.buttons = 0
		cmd.set_look(PI * 0.5, 0)
		return cmd
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var sv := GameServer.new()
	get_root().add_child(sv)
	var o := GameServer.Options.new()
	o.local_only = true; o.bots = false; o.port = 24700 + randi() % 80; o.score_limit = 0; o.time_limit_minutes = 0; o.map_path = "res://maps/city.tscn"
	await sv.start(o)
	sv.set_physics_process(false)
	for i in 5: await physics_frame
	for skill in 3:
		for cls in 4:
			var txt := "skill %d %-7s" % [skill, sv.defs[cls].display_name]
			for dist: float in [8.0, 18.0, 35.0]:
				if cls == 1 and dist > 20.0: continue
				var times: Array[float] = []; var fail := 0
				for round in 24:
					sv.players.clear()
					var ps: Array = []
					for k in 2:
						var p := GameServer.Player.new()
						p.id = k + 1; p.is_bot = true; p.team = k; p.class_index = cls if k == 0 else 0; p.next_class = p.class_index
						p.brain = BotBrain.new(sv, p, skill) if k == 0 else Dummy.new(sv, p, 0)
						p.name = "x%d" % k
						sv.players[p.id] = p
						ps.append(p)
						sv._spawn(p); p.gear = Gear.new(); p.kit = p.gear.outfit(sv.defs[p.class_index], p.class_index); p.state.reset(p.state.pos, p.kit, p.team); p.state.slides = false
						p.protect_until = 0
						p.state.pos = Vector3(-dist * 0.5 if k == 0 else dist * 0.5, 0.1, 0.0) + Vector3(-8, 0, 0)
						p.state.ability_cd = 60000
						if k == 1: p.brain.home = p.state.pos
						p.next_class = p.class_index
					ps[0].brain._yaw = -PI * 0.5
					var t := 0
					while ps[1].alive and t < 60 * 20:
						sv._physics_process(1.0 / 60)
						ps[0].health = 1000
						if absf(ps[0].state.pos.x - ps[1].state.pos.x) < dist - 3.0: ps[0].state.pos.x = ps[1].state.pos.x - dist
						t += 1
					if ps[1].alive: fail += 1
					times.append(t / 60.0)
				times.sort()
				txt += "  %2.0f m: %5.1f s (quick %.1f)%s" % [dist, times[times.size() / 2], times[2], "" if fail == 0 else " never %d" % fail]
			print(txt)
	quit()
