extends SceneTree
# The footbridges of Creekside with the host's own code: what it takes to bring one down, who falls, how bots get across
# afterwards, a new match, and the next host.
#   godot --headless --path . --script res://extras/tests/t_bridge.gd
class Still extends BotBrain:
	var want := PlayerCmd.new(); var yaw := 0.0; var fwd := 0; var btn := 0
	func on_spawn(_y: float) -> void: pass
	func on_hurt(_b: GameServer.Player) -> void: pass
	func think() -> PlayerCmd: want.buttons = btn; want.move_x = 0; want.move_y = fwd; want.set_look(yaw, 0.0); return want
var sv: GameServer; var fails := 0; var checks := 0
func ok(what: String, good: bool, note: Variant = "") -> void:
	checks += 1; if not good: fails += 1
	print("  ", "ok   " if good else "FAIL ", what, "  ", note)
func _initialize() -> void: run.call_deferred()
func step(n := 1) -> void: for i in n: sv._physics_process(1.0 / 60)
func clear() -> void:
	sv.players.clear(); sv.grenades.clear(); sv.mines.clear(); sv.blazes.clear(); sv.drops.clear(); sv.scores.assign([0, 0]); sv.phase = Protocol.Phase.PLAYING; sv.phase_end_tick = 0; sv.wreck.reset(); sv.car_fires.reset()
func add(id: int, team: int, cls: int, at: Vector3) -> GameServer.Player:
	var p := GameServer.Player.new(); p.id = id; p.is_bot = true; p.team = team; p.class_index = cls; p.next_class = cls; p.brain = Still.new(sv, p, 0); p.name = "x%d" % id; p.deployed = true; sv._wait_anew(p); sv.players[id] = p; sv._spawn(p)
	p.gear = Gear.new(); p.gear.put(cls, 0, 0, 0, 0); p.kit = p.gear.outfit(sv.defs[cls], cls); p.state.reset(at, p.kit, team); p.protect_until = 0; p.health = p.kit.health; return p
func bridges() -> Array: return sv.world.props.filter(func(p: SimWorld.Prop) -> bool: return p.def.bridge)
func long(way: PackedVector3Array) -> float:
	var sum := 0.0
	for i in range(1, way.size()): sum += way[i].distance_to(way[i - 1])
	return sum
func ends(b: SimWorld.Prop, out := 1.6) -> Array[Vector3]: return [b.place * Vector3(b.bounds.position.x - out, 0.05, 0), b.place * Vector3(b.bounds.end.x + out, 0.05, 0)]
func run() -> void:
	sv = GameServer.new(); get_root().add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.bots = false; o.port = 24000 + randi() % 700; o.score_limit = 0; o.time_limit_minutes = 0; o.map_path = "res://maps/creekside.tscn"; await sv.start(o); sv.set_physics_process(false)
	for i in 8: await physics_frame
	step(30)
	for f: Callable in [t_there, t_hits, t_bullets, t_fall, t_ways, t_match, t_next_host]: print(f.get_method().trim_prefix("t_")); clear(); f.call()
	print("%d checks, %d failed" % [checks, fails]); quit(fails)
func t_there() -> void:
	var list := bridges(); ok("four footbridges", list.size() == 4, list.size())
	for b: SimWorld.Prop in list:
		var e := ends(b); ok("bridge %d: a person can stand on it" % b.id, sv.world.ray_floor(b.place * Vector3(0, 1.0, 0), b.place * Vector3(0, -3, 0)) and sv.world.ray_prop == b.id, b.bounds.size.snapped(Vector3.ONE * 0.1))
		ok("   and nobody shoots through its boards from the side", sv.world.ray(b.place * Vector3(b.bounds.end.x * 0.8, 1.6, 8), b.place * Vector3(b.bounds.end.x * 0.8, 1.6, -8), sv.tick) and sv.world.ray_prop == b.id, e[0].snapped(Vector3.ONE * 0.1))
func t_hits() -> void:
	var nade := load("res://weapons/grenade.tres") as GrenadeDef; var impact := load("res://weapons/nade_impact.tres") as GrenadeDef; var list := {"grenade": [nade.damage, nade.radius], "impact grenade": [impact.damage, impact.radius]}
	for d in sv.defs:
		if d.ability_type == ClassDef.Ability.RC_CAR: list["toy car"] = [d.ability_power, d.ability_range]
		if d.primary.kind == WeaponDef.Kind.LAUNCH: list["launcher"] = [d.primary.shell.damage, d.primary.shell.radius]
	for name_: String in list:
		var counts := []
		for off: float in [0.0, 5.0]:
			sv.wreck.reset(); var b: SimWorld.Prop = bridges()[0]; var n := 0; var stages := []
			while not b.broken and n < 60: n += 1; sv.wreck.blast(b.place * Vector3(off, 0.2, 0.2), list[name_][1], list[name_][0], null); stages.append(Breakable.stage(b.damage, true))
			counts.append(n); if off == 0.0: print("     ", name_, " ", list[name_], ": damage shows after each hit: ", stages)
		ok("%s: 6 direct hits (7 for the weaker impact grenade)" % name_, counts[0] in ([6] if name_ != "impact grenade" else [7]) and counts[1] == counts[0], counts)
	sv.wreck.reset(); var b: SimWorld.Prop = bridges()[1]; var n := 0
	while not b.broken and n < 60: n += 1; sv.wreck.blast(b.place * Vector3(0, 0.3, 3.5), nade.radius, nade.damage, null)
	ok("a grenade that lands 2.5 m beside it does less", n > 7 and n < 20, n)
	sv.wreck.reset(); var ground := b.place * Vector3(b.bounds.end.x + 9.0, 0.2, 0); n = 0
	for i in 5: sv.wreck.blast(ground, nade.radius, nade.damage, null)
	ok("one 9 m away does nothing", b.damage == 0.0, b.damage)
func t_bullets() -> void:
	var b: SimWorld.Prop = bridges()[2]
	for d in sv.defs:
		b.damage = 0.0; var g := d.primary; if g.kind != WeaponDef.Kind.BULLETS: continue
		for i in g.magazine * maxi(g.pellets, 1): sv.wreck.bullet(b.id, g.damage, Vector3.RIGHT, null)
		ok("%s: a whole magazine does little" % d.display_name, b.damage < 0.10 and b.damage > 0.0, snappedf(b.damage, 0.001))
	b.damage = 0.0; var n := 0
	while not b.broken and n < 9999: n += 1; sv.wreck.hit(b, 100.0, Breakable.Cause.BAT, Vector3.RIGHT, null)
	ok("a sledgehammer takes half a minute", n >= 15 and n <= 40, n)
func t_fall() -> void:
	for b: SimWorld.Prop in bridges():
		clear(); var on: Array[GameServer.Player] = []
		for i in 4: on.append(add(100 + i, i % 2, i % sv.defs.size(), b.place * Vector3(lerpf(b.bounds.position.x + 2.6, b.bounds.end.x - 2.6, i / 3.0), 0.2, 0.0)))
		step(40); ok("bridge %d: four people stand on it" % b.id, on.all(func(p: GameServer.Player) -> bool: return p.state.on_ground and (b.to_local * p.state.pos).y > 0.05), on.map(func(p: GameServer.Player) -> float: return snappedf((b.to_local * p.state.pos).y, 0.01)))
		sv.wreck.hit(b, 99999.0, Breakable.Cause.BLAST, Vector3.RIGHT, null); step(90)
		ok("   it's gone: all of them are down", b.broken and on.all(func(p: GameServer.Player) -> bool: return (b.to_local * p.state.pos).y < -0.4), on.map(func(p: GameServer.Player) -> float: return snappedf(p.state.pos.y, 0.01)))
		var swims := on.filter(func(p: GameServer.Player) -> bool: return Movement.swims(p.state, sv.world)).size(); ok("   those in the middle swim", swims >= 2, swims)
		# out again by themselves, straight to the nearer end
		for p in on: var q := b.to_local * p.state.pos; var way := b.place.basis * Vector3(1 if q.x > 0 else -1, 0, 0); (p.brain as Still).yaw = atan2(-way.x, -way.z); (p.brain as Still).fwd = 127
		step(420); ok("   and get out of the creek by themselves", on.all(func(p: GameServer.Player) -> bool: return p.state.pos.y > -0.03), on.map(func(p: GameServer.Player) -> float: return snappedf(p.state.pos.y, 0.01)))
		ok("   nobody walks on air", not sv.world.ray_floor(b.place * Vector3(0, 1.0, 0), b.place * Vector3(0, -0.5, 0)))
func t_ways() -> void:
	for b: SimWorld.Prop in bridges():
		for team in 2:
			var e := ends(b, 2.0); var way := sv.nav.path(team, e[0], e[1]); var straight := e[0].distance_to(e[1])
			ok("bridge %d, team %d: the way leads over it" % [b.id, team], not way.is_empty() and way[-1].distance_to(e[1]) < 1.0 and long(way) < straight + 1.5, [snappedf(long(way), 0.1), snappedf(straight, 0.1)])
			ok("   also for a toy car", long(sv.nav.path(team, e[0], e[1], true)) < straight + 1.5)
			var before := sv.nav.version; sv.wreck.hit(b, 99999.0, Breakable.Cause.BLAST, Vector3.RIGHT, null); way = sv.nav.path(team, e[0], e[1]); var dry := sv.nav.path(team, e[0], e[1], true)
			ok("   without it there's another one", not way.is_empty() and way[-1].distance_to(e[1]) < 1.0 and long(way) > straight + 1.0 and sv.nav.version != before, snappedf(long(way), 0.1)); ok("   and a dry one that's longer", long(dry) > straight + 15.0 and dry[-1].distance_to(e[1]) < 1.0, snappedf(long(dry), 0.1))
			ok("   where it was, nobody can stand", sv.nav.ground(team, b.place * Vector3(0, 0.12, 0)) == Vector3.INF); sv.wreck.reset(); ok("   again one can", sv.nav.ground(team, b.place * Vector3(0, 0.12, 0)) != Vector3.INF)
func t_match() -> void:
	for b: SimWorld.Prop in bridges(): sv.wreck.hit(b, 99999.0, Breakable.Cause.BLAST, Vector3.RIGHT, null)
	var b := sv.wreck.everything(); b.seek(1); ok("somebody who joins later hears about it", b.get_u16() == 4)
	sv.wreck.reset(); ok("a new match brings all of them back", bridges().all(func(p: SimWorld.Prop) -> bool: return not p.broken and p.damage == 0.0))
func t_next_host() -> void:
	var list := bridges(); sv.wreck.hit(list[1], 99999.0, Breakable.Cause.BLAST, Vector3.RIGHT, null); sv.wreck.hit(list[2], 500.0, Breakable.Cause.BLAST, Vector3.RIGHT, null); var bits := Wear.gone(sv.world); var hurt := Wear.hurt(sv.world, sv.tick)
	var t := sv._make_baton(); print("     bytes for what's broken: ", bits.size(), "  hurt: ", hurt.size() / 3)
	sv.wreck.reset(); sv.wreck.take_over(bits, hurt); ok("the next host knows which one is gone, and which one is hurt", list[1].broken and not list[0].broken and absf(list[2].damage - 500.0 / 1050.0) < 0.01, list[2].damage)
	var e := ends(list[1], 2.0); ok("and bots don't walk there", long(sv.nav.path(0, e[0], e[1])) > e[0].distance_to(e[1]) + 1.0)
