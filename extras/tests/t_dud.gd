extends Node
# Somebody else's round hits a wall and the host never says that it went off, as after a match. Before 0.7.1 the game froze here, so run it with a time limit.
func _ready() -> void:
	var sv := GameServer.new(); add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.bots = false; o.port = 24700 + randi() % 90; await sv.start(o); sv.set_physics_process(false); for i in 5: await get_tree().physics_frame
	var defs := ClassDef.load_all(); var carl := defs[4]; var fx := Effects.new(); add_child(fx)
	for what in ["molotov", "launcher"]:
		var gv := GrenadeViews.new(); add_child(gv); gv.setup(sv.world, fx)
		var g := Grenade.new(); g.set_def(carl.ability_throws if what == "molotov" else carl.secondaries[0].shell); g.id = 5; g.owner = 9; g.team = 1; g.thrown_at = 1000.0; g.pos = Vector3(-24, 1.6, 0.5); g.before = g.pos; g.vel = Vector3(12, 2, 0)
		gv.on_thrown(g, 1, Color.RED); printerr(what, ": time limit ", g.fuse, " ticks")
		for t in range(1000, 1900, 2):
			if t % 60 == 0: printerr("   ", (t - 1000) / 60.0, " s, age ", g.age, " burst ", g.burst, " still there: ", gv._views.size())
			gv.update(1.0 / 30, t, 0.0)
		printerr(what, " OK, gone: ", gv._views.is_empty())
	get_tree().quit()
