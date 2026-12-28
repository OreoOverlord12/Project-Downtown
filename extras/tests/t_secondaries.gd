extends SceneTree
# Bot matches with secondaries only: no primaries, melee, grenades or specials. How does each secondary do?
# Testing only. --secs=900 --size=10 --seed=1 --old=1 (the Stubby as it was in 0.9.0) --out=/tmp/sec/a

class OnlyGun extends BotBrain:
	func think() -> PlayerCmd:
		_next_throw = 1 << 30
		var c := super()
		c.buttons &= ~(PlayerCmd.ABILITY | PlayerCmd.GRENADE | PlayerCmd.SLOTS)
		c.buttons |= PlayerCmd.slot(GameConst.Slot.SECOND)
		return c


class Watch extends GameServer:
	var tally := {} ## gun -> [kills, deaths, ticks alive, kills' meters, shots]
	var turn := {} ## class -> how many bots of it have been given a gun
	var other := 0 ## kills by anything but the secondary; should stay 0
	var offset := 0 ## so that over many runs every class gets every gun

	func row(name: String) -> Array:
		if not tally.has(name):
			tally[name] = [0, 0, 0, 0.0, 0]
		return tally[name]

	func _bot_gear(class_index: int) -> Gear:
		var n := int(turn.get(class_index, class_index + offset))
		turn[class_index] = n + 1
		var g := Gear.new()
		g.put(class_index, 0, n % defs[class_index].secondaries.size(), 0, 0)
		return g

	func _add_bot(id: int, team: int, class_index: int) -> Player:
		var p := super(id, team, class_index)
		p.brain = OnlyGun.new(self, p, opts.bot_skill)
		return p

	func _broadcast(ch: int, b: StreamPeerBuffer) -> void:
		var r := Wire.reader(b.data_array)
		if r.get_u8() == Protocol.S.DEATH:
			var v := r.get_u8()
			var k := r.get_u8()
			var cause := r.get_u8()
			var vp: Player = players.get(v)
			var kp: Player = players.get(k)
			if vp != null and cause != Protocol.Kill.SWITCHED:
				row(def_of(vp).secondary.display_name)[1] += 1
				if kp != null and kp != vp:
					if cause in [Protocol.Kill.GUN, Protocol.Kill.PISTOL, Protocol.Kill.HEADSHOT]:
						var kr := row(def_of(kp).secondary.display_name)
						kr[0] += 1
						kr[3] += kp.state.pos.distance_to(vp.state.pos)
					else:
						other += 1
		super(ch, b)

	func _send_snapshots() -> void:
		for p: Player in players.values():
			if p.alive and p.decoy_of == 0 and phase == Protocol.Phase.PLAYING:
				row(def_of(p).secondary.display_name)[2] += 2
		super()


var args := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	run.call_deferred()


func run() -> void:
	var sv := Watch.new()
	get_root().add_child(sv)
	var o := GameServer.Options.new()
	o.local_only = true
	o.port = int(args.get("port", "24911"))
	o.bot_skill = 1
	o.bot_fill = int(args.get("size", "10"))
	o.score_limit = 50
	o.time_limit_minutes = 15
	sv.offset = int(args.get("seed", "1"))
	seed(int(args.get("seed", "1")))
	await sv.start(o)
	sv.set_physics_process(false)
	if args.get("old", "0") == "1":
		for d: ClassDef in sv.defs:
			for g: WeaponDef in d.secondaries:
				if g.model == "sawedoff":
					g.hip_spread = 7.0
					g.aim_spread = 5.5
					g.falloff_from = 8.0
					g.falloff_full = 16.0
					g.falloff = 0.33
	for i in 5:
		await physics_frame
	for i in int(args.get("secs", "900")) * 60:
		sv._physics_process(1.0 / 60)
	var out: String = args.get("out", "/tmp/sec/a")
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var f := FileAccess.open(out + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"tally": sv.tally, "other": sv.other}))
	f.close()
	print("done ", sv.tally, " other ", sv.other)
	sv.stop()
	sv.queue_free()
	await process_frame
	quit()
