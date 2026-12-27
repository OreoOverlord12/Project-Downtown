extends Node
# Reloading by the piece: how long it takes, how many casings come out and how many rounds go in, on your own screen and
# for everybody else, and what happens when somebody stops halfway.
var fails := 0; var n := 0
func ok(what: String, yes: bool) -> void: n += 1; fails += int(not yes); print("  ok   " if yes else "  FAIL ", what)
func _ready() -> void:
	var defs := ClassDef.load_all(); var w := SimWorld.new(); var cam := Camera3D.new(); add_child(cam)
	for row: Array in [["revolver", 0, 0, 1, 1, [1.0, 1.3, 1.6, 1.9, 2.2, 2.5]], ["double", 1, 1, 0, 0, [1.6, 2.1]], ["launcher", 4, 0, 0, 0, [3.0]]]:
		var d := defs[row[1]].outfit(row[2], row[3], 0); var slot: int = row[4]; var g := d.weapon(slot); var name_: String = row[0]
		for shots in range(1, g.magazine + 1):
			var vm := ViewModel.new(); cam.add_child(vm); vm.set_weapon(row[1], d, g, 0, 1, 0); var mine := [0]; vm.case_out.connect(func(_a: Vector3, _b: Vector3, m: String, _s: float) -> void: mine[0] += int(m == name_))
			var them := CharacterModel.create(row[1], d, 1, 0, 5, PackedByteArray()); add_child(them); var seen := [0]; them.case_out.connect(func(_a: Vector3, _b: Vector3, m: String) -> void: seen[0] += int(m == name_)); var pose := CharacterModel.Pose.new(); pose.on_ground = true
			var s := PlayerState.new(); s.reset(Vector3.ZERO, d, 0); s.slot = slot; s.draw_t = 0; s.on_ground = true; var c := PlayerCmd.new(); var hold := PlayerCmd.SLOT_LOW if slot == 1 else 0; s.buttons = hold; var fired := 0; var went_in := 0; var ticks := 0; var most_in := 0; var t := 0
			pose.flags = Protocol.F_PISTOL if slot == 1 else 0; them.animate(0.5, pose, 3.0) # it's already in their hands
			while t < 1200:
				var ev := SimEvents.new(); c.buttons = hold
				if fired < shots: c.buttons |= PlayerCmd.FIRE if t % 2 == 0 else 0
				elif s.reload_t == 0 and ticks == 0: c.buttons |= PlayerCmd.RELOAD if t % 2 == 0 else 0
				Loadout.step(s, c, d, w, t, ev); s.buttons = c.buttons; t += 1
				if ev.fired: fired += 1; vm.fire(1.0, g.fire_interval); them.fire()
				if ev.shell_in: went_in += 1
				if s.reload_t > 0: ticks += 1; most_in = maxi(most_in, vm.weapon.holes.count(WeaponModel.FULL) + vm.weapon._done)
				vm.update(1.0 / 60, s, g, Vector2.ZERO); pose.flags = (Protocol.F_RELOAD if s.reload_t > 0 else 0) | (Protocol.F_PISTOL if slot == 1 else 0); them.animate(1.0 / 60, pose, 3.0)
				if ticks > 0 and s.reload_t == 0: break
			var want: float = row[5][shots - 1]
			ok("%s, %d fired: %.2f s, %d casings out (others see %d), %d in it" % [name_, shots, ticks / 60.0, mine[0], seen[0], s.loaded()], absf(ticks / 60.0 - want) < 0.03 and mine[0] == shots and seen[0] == shots and s.loaded() == g.magazine and vm.weapon.holes.count(WeaponModel.FULL) == g.magazine and most_in == g.magazine and (not g.one_at_a_time or went_in == shots))
			vm.free(); them.free()
	# Stopping halfway: five fired, a click after two went in.
	var d := defs[0].outfit(0, 1, 0); var g := d.weapon(1); var s := PlayerState.new(); s.reset(Vector3.ZERO, d, 0); s.slot = 1; s.draw_t = 0; s.set_loaded(1); s.buttons = PlayerCmd.SLOT_LOW; var c := PlayerCmd.new(); var shot_at := -1; var clicked := -1
	for t in 300:
		var ev := SimEvents.new(); c.buttons = PlayerCmd.SLOT_LOW | (PlayerCmd.RELOAD if t == 1 else 0)
		if clicked < 0 and s.loaded() == 3: c.buttons |= PlayerCmd.FIRE; clicked = t
		Loadout.step(s, c, d, w, t, ev); s.buttons = c.buttons
		if ev.fired: shot_at = t; break
	ok("a click after two rounds: fires %.2f s later, %d left" % [(shot_at - clicked) / 60.0, s.loaded()], shot_at > 0 and shot_at - clicked <= 16 and s.loaded() == 2)
	ok("Info: revolver %s, double barrel %s, launcher %s, shotgun %s" % [info(g), info(defs[1].primaries[1]), info(defs[4].primaries[0]), info(defs[1].primaries[0])], info(g) == "1-2.5 s" and info(defs[4].primaries[0]) == "3 s" and info(defs[1].primaries[0]) == "0.5 s per shell")
	print(n, " checks, failed: ", fails); get_tree().quit(fails)
func info(g: WeaponDef) -> String:
	for q: Array in ClassInfo.gun(g): if q[0] == "Reload": return q[1]
	return ""
