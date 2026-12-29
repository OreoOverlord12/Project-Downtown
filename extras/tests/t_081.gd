extends SceneTree
# Every number that was agreed on for 0.8.1, checked with the host's own code: the four slots, everything that swings, the
# sawed-off, a grenade in the hand, the concussion grenade, and what the host does with things that aren't unlocked.
class Still extends BotBrain:
	var want := PlayerCmd.new(); var yaw := 0.0; var pitch := 0.0; var btn := 0; var fwd := 0; var side := 0; var slot := 0
	func on_spawn(_y: float) -> void: pass
	func on_hurt(_b: GameServer.Player) -> void: pass
	func think() -> PlayerCmd: want.buttons = btn | PlayerCmd.slot(slot); want.move_x = side; want.move_y = fwd; want.set_look(yaw, pitch); return want
class Ears extends GameServer: ## hears what the host tells everybody
	var said: Array[PackedByteArray] = []
	func _broadcast(ch: int, b: StreamPeerBuffer) -> void: said.append(b.data_array.duplicate()); super(ch, b)
var sv: Ears; var fails := 0; var checks := 0
const SPOT := Vector3(-24, 0.05, 0.5); const F := PlayerCmd.FIRE; const G := PlayerCmd.GRENADE; const A := PlayerCmd.AIM
func ok(what: String, good: bool, note: Variant = "") -> void:
	checks += 1; if not good: fails += 1
	print("  ", "ok   " if good else "FAIL ", what, "  ", note)
func near(a: float, b: float, off := 0.03) -> bool: return absf(a - b) <= off
func _initialize() -> void: run.call_deferred()
func step(n := 1) -> void: for i in n: sv._physics_process(1.0 / 60)
func clear() -> void:
	sv.players.clear(); sv.grenades.clear(); sv.mines.clear(); sv.blazes.clear(); sv.drops.clear(); sv.said.clear(); sv.scores.assign([0, 0]); sv.phase = Protocol.Phase.PLAYING; sv.phase_end_tick = 0
	for d in sv.world.doors: d.broken = false; d.open = false; sv.world.set_door_glass(d, false)
	for p in sv.world.panes: sv.world.set_pane(p, false)
func add(id: int, team: int, cls: int, at: Vector3, second := 0, nade := 0, melee := 0) -> GameServer.Player:
	var p := GameServer.Player.new(); p.id = id; p.is_bot = true; p.team = team; p.class_index = cls; p.next_class = cls; p.brain = Still.new(sv, p, 0); p.name = "x%d" % id; p.deployed = true; sv._wait_anew(p); sv.players[id] = p; sv._spawn(p)
	p.gear = Gear.new(); p.gear.put(cls, 0, second, nade, melee); p.kit = p.gear.outfit(sv.defs[cls], cls); var cd := p.state.ability_cd; p.state.reset(at, p.kit, team); p.state.ability_cd = cd; p.protect_until = 0; p.health = p.kit.health; return p
func br(p: GameServer.Player) -> Still: return p.brain as Still
func aim(p: GameServer.Player, at: Vector3) -> void: var g := at - p.state.eye(); br(p).yaw = atan2(-g.x, -g.z); br(p).pitch = atan2(g.y, Vector2(g.x, g.z).length())
func tap(p: GameServer.Player, b: int, n := 2) -> void: var had := br(p).btn; br(p).btn = had | b; step(n); br(p).btn = had
## Somebody big to hit, who never goes down.
func tough(id: int, at: Vector3, cls := 0, hp := 9000) -> GameServer.Player:
	var o := add(id, 1, cls, at); o.kit = o.kit.duplicate(); o.kit.health = hp; o.kit._carry(0, 0, 0); o.health = hp; return o
func run() -> void:
	sv = Ears.new(); get_root().add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.bots = false; o.port = 24000 + randi() % 700; o.score_limit = 0; o.time_limit_minutes = 0; await sv.start(o); sv.set_physics_process(false)
	for i in 6: await physics_frame
	step(30)
	for f: Callable in [t_numbers, t_slots, t_swings, t_reach, t_things, t_stubby, t_hand, t_cancel, t_claymore, t_specials, t_daze, t_locked, t_messages, t_bots]: print(f.get_method().trim_prefix("t_")); clear(); f.call()
	print("%d checks, %d failed" % [checks, fails]); quit(fails)

func t_numbers() -> void:
	var d := sv.defs; var m: Array[WeaponDef] = d[0].melees
	ok("fists, brass knuckles, the bat and the hammer, for everybody", d.all(func(c: ClassDef) -> bool: return c.melees.map(func(g: WeaponDef) -> String: return g.model) == ["fists", "knuckles", "bat", "sledge"]))
	ok("the bat is no second weapon any more", d.all(func(c: ClassDef) -> bool: return not c.secondaries.any(func(g: WeaponDef) -> bool: return g.kind == WeaponDef.Kind.SWING)))
	ok("everybody can take the sawed-off", d.all(func(c: ClassDef) -> bool: return c.secondaries.any(func(g: WeaponDef) -> bool: return g.model == "sawedoff")))
	ok("fists 15 every 0.3 s", m[0].damage == 15 and near(m[0].fire_interval, 0.3, 0.001)); ok("knuckles 25 every 0.4 s", m[1].damage == 25 and near(m[1].fire_interval, 0.4, 0.001)); ok("the bat as before: 50 every 0.8 s", m[2].damage == 50 and near(m[2].fire_interval, 0.8, 0.001)); ok("the hammer 100 every 1.5 s, and it lands after 0.4 s", m[3].damage == 100 and near(m[3].fire_interval, 1.5, 0.001) and m[3].swing_ticks() == 24)
	ok("bat and hammer reach farther than fists", minf(m[2].max_range, m[3].max_range) > maxf(m[0].max_range, m[1].max_range), [m[0].max_range, m[1].max_range, m[2].max_range, m[3].max_range])
	for c in d: for list: Array in [c.primaries, c.secondaries, c.melees]: for g: WeaponDef in list: if g.type_name == "" or g.display_name == "" or g.display_name == g.type_name: ok("%s has a name and says what it is" % g.model, false, [g.display_name, g.type_name])
	var names := {}; for c in d: for list: Array in [c.primaries, c.secondaries, c.melees]: for g: WeaponDef in list: names[g.model] = g.display_name
	var other := names.values(); other.sort(); var once := {}; for x: String in other: once[x] = true
	ok("%d weapons, all with names of their own" % names.size(), once.size() == names.size() and names.size() == 20, names)

func t_slots() -> void:
	var a := add(1, 0, 0, SPOT, 2, 0, 1); step(20); var s := a.state
	for row: Array in [[1, "second"], [2, "melee"], [0, "main"], [2, "melee"], [1, "second"]]: br(a).slot = row[0]; step(2); ok("key %d: the %s one" % [row[0] + 1, row[1]], s.slot == row[0]); step(60)
	br(a).slot = 2; step(60); ok("a melee weapon needs no bullets", s.loaded() == 1 and a.kit.weapon(2).model == "knuckles"); tap(a, PlayerCmd.RELOAD); ok("and nothing to load", s.reload_t == 0)
	br(a).btn = A; step(30); ok("nothing to aim with", s.aim_t == 0); br(a).btn = 0
	br(a).slot = 1; step(60); br(a).btn = F; step(3); br(a).btn = 0; ok("Stubby shot once", s.pistol_ammo == 1 and s.ammo == a.kit.primary.magazine); br(a).slot = 2; step(5); br(a).slot = 1; step(40); ok("and is as empty as before after switching", s.pistol_ammo == 1)

func t_swings() -> void:
	for row: Array in [[0, 15, 23, 18], [1, 25, 38, 24], [2, 50, 75, 48], [3, 100, 120, 90]]: # damage, to the head, ticks from one to the next
		for head: bool in [false, true]:
			clear(); var a := add(1, 0, 0, SPOT, 0, 0, row[0]); var o := tough(2, SPOT + Vector3(1.3, 0, 0)); br(a).slot = 2; aim(a, o.state.pos + Vector3(0, 1.0 if not head else o.kit.height(0.0) - 0.15, 0)); step(60); var g := a.kit.melee; br(a).btn = F; step(1); var at_once := 9000 - o.health; br(a).btn = 0; step(g.swing_ticks()); var one := 9000 - o.health
			ok("%s %s: %d" % [g.display_name, "to the head" if head else "to the body", row[2] if head else row[1]], one == (row[2] if head else row[1]), one); ok("   lands %s" % ("at once" if g.swing_time == 0.0 else "after 0.4 s"), at_once == (one if g.swing_time == 0.0 else 0), at_once)
		clear(); var a := add(1, 0, 0, SPOT, 0, 0, row[0]); var o := tough(2, SPOT + Vector3(1.3, 0, 0)); br(a).slot = 2; aim(a, o.state.pos + Vector3(0, 1.0, 0)); step(60); br(a).btn = F; var hits: Array[int] = []; var was := o.health
		for i in 400: step(1); o.state.pos = SPOT + Vector3(1.3, 0, 0); o.state.vel = Vector3.ZERO; if o.health < was: hits.append(i); was = o.health
		var gaps := {}; for k in range(1, hits.size()): gaps[hits[k] - hits[k - 1]] = true
		ok("   holding the button: every %d ticks" % row[3], gaps.keys() == [row[3]], gaps.keys())
	clear(); var a := add(1, 0, 0, SPOT, 0, 0, 3); var o := tough(2, SPOT + Vector3(1.3, 0, 0)); br(a).slot = 2; aim(a, o.state.pos + Vector3(0, 1.0, 0)); step(60); tap(a, F); step(10); br(a).slot = 0; step(60); ok("putting the hammer away stops the swing", o.health == 9000)
	clear(); a = add(1, 0, 0, SPOT, 0, 0, 3); o = tough(2, SPOT + Vector3(1.3, 0, 0)); br(a).slot = 2; aim(a, o.state.pos + Vector3(0, 1.0, 0)); step(60); tap(a, F); step(8); o.state.pos = SPOT + Vector3(5.0, 0, 0); step(40); ok("whoever steps back in time isn't hit", o.health == 9000)
	clear(); a = add(1, 0, 0, SPOT, 0, 0, 0); var kills := 0; o = add(2, 1, 0, SPOT + Vector3(1.3, 0, 0)); br(a).slot = 2; aim(a, o.state.pos + Vector3(0, 1.0, 0)); step(60); br(a).btn = F; var t := 0
	while o.alive and t < 600: step(1); o.state.pos = SPOT + Vector3(1.3, 0, 0); t += 1; aim(a, o.state.pos + Vector3(0, 1.0, 0))
	ok("fists need 10 hits for Jim, 2.7 s", not o.alive and near(t / 60.0, 2.7, 0.1), t / 60.0); ok("counted as a melee kill", sv.kill_log.size() > 0 and a.kills == 1)
	clear(); a = add(1, 0, 0, SPOT, 0, 0, 2); var mate := add(2, 0, 1, SPOT + Vector3(1.3, 0, 0)); br(a).slot = 2; aim(a, mate.state.pos + Vector3(0, 1.0, 0)); step(60); tap(a, F); step(20); ok("teammates aren't hurt", mate.health == mate.kit.health)
	clear(); a = add(1, 0, 0, SPOT, 0, 0, 2); var two := [tough(2, SPOT + Vector3(1.3, 0, -0.45)), tough(3, SPOT + Vector3(1.3, 0, 0.45))]; br(a).slot = 2; aim(a, SPOT + Vector3(1.3, 1.0, 0)); step(60); tap(a, F); step(3); ok("the bat hits both", two[0].health == 8950 and two[1].health == 8950, [two[0].health, two[1].health])
	clear(); a = add(1, 0, 0, SPOT, 0, 0, 0); two = [tough(2, SPOT + Vector3(1.0, 0, -0.75)), tough(3, SPOT + Vector3(1.0, 0, 0.75))]; br(a).slot = 2; aim(a, SPOT + Vector3(1.0, 1.0, 0)); step(60); tap(a, F); step(3); ok("a fist doesn't go sideways", two[0].health == 9000 and two[1].health == 9000, [two[0].health, two[1].health])

func t_reach() -> void:
	for k in 4:
		var g := sv.defs[0].melees[k]; var far := 0.0
		for i in 40:
			clear(); var gap := 1.0 + i * 0.05; var a := add(1, 0, 0, SPOT, 0, 0, k); var o := tough(2, SPOT + Vector3(gap, 0, 0)); br(a).slot = 2; aim(a, o.state.pos + Vector3(0, 1.45, 0)); step(45); tap(a, F); step(30); if o.health < 9000: far = gap
		ok("%s reaches %.1f m, measured between two people" % [g.display_name, g.max_range], near(far, g.max_range + sv.defs[0].body_radius, 0.12), far)

## How many swings and seconds until something is in pieces. -1: it never was.
func smash(k: int, at: Vector3, middle: Vector3, gone: Callable) -> Array:
	clear(); var a := add(1, 0, 0, at, 0, 0, k); br(a).slot = 2; aim(a, middle); step(60); br(a).btn = F; var t := 0; var n := 0; var cd := 0
	while not gone.call() and t < 3000: step(1); t += 1; a.state.pos = at; a.state.vel = Vector3.ZERO; n += int(a.state.melee_cd > cd); cd = a.state.melee_cd
	return [n, snappedf(t / 60.0, 0.1)] if t < 3000 else [-1, 99.0]
func t_things() -> void:
	var w := sv.world; var m := sv.defs[0].melees
	for kind: String in ["fence", "crate", "wardrobe", "dumpster"]:
		var p: SimWorld.Prop = null; var from := Vector3.ZERO
		for q in w.props:
			if q.def.name != kind or p != null: continue
			for i in 8:
				var way := Vector3(sin(i * PI / 4), 0, cos(i * PI / 4)); var at := Vector3(q.middle.x, q.place.origin.y + 0.05, q.middle.z)
				for far: float in [0.9, 1.2, 1.5, 1.8]: if p == null and w.ray_world(at + way * far + Vector3(0, 1.6, 0), q.middle) and w.ray_prop == q.id and (at + way * far + Vector3(0, 1.6, 0)).distance_to(w.ray_pos) < 1.45: p = q; from = at + way * far
		if p == null: ok("a %s to hit" % kind, false); continue
		var took: Array = []; for k in 4: sv._new_match(); step(2); took.append(smash(k, from, p.middle, func() -> bool: return p.broken))
		ok("%s: the hammer is the fastest, fists the slowest" % kind, took[3][1] < took[2][1] and took[2][1] < took[1][1] and took[1][1] <= took[0][1] and took[3][0] > 0, "swings and seconds: %s" % [took])
	for metal in 2:
		var door: SimWorld.Door = null
		for q in w.doors: if door == null and not q.glass and q.keeps_out < 0 and (q.style == MapDoor.Style.METAL) == (metal == 1): door = q
		if door == null: print("     no such door ", metal); continue
		var n := (Basis(Vector3.UP, door.yaw) * Vector3(0, 0, 1)); var took: Array = []
		for k in 4: sv._new_match(); step(2); took.append(smash(k, door.pos + n * 1.15 + Vector3(0, 0.05, 0), door.pos + Vector3(0, 1.1, 0), func() -> bool: return door.broken))
		ok("%s door: so too" % ("metal" if metal else "wooden"), took[3][1] < took[2][1] and took[2][1] < took[1][1] and took[1][1] <= took[0][1] and took[3][0] > 0, "swings and seconds: %s" % [took])
	ok("they are for things", m[3].against_things > m[2].against_things or m[3].damage > m[2].damage, m.map(func(g: WeaponDef) -> float: return g.against_things)); sv._new_match(); step(2)

func t_stubby() -> void:
	var g := sv.defs[0].secondaries[2]; ok("it is Stubby", g.model == "sawedoff" and g.magazine == 2 and g.pellets == 18)
	for row: Array in [[1.0, 70, 90], [3.0, 40, 90], [5.0, 12, 60], [7.0, 4, 45], [10.0, 0, 28], [15.0, 0, 11], [25.0, 0, 5]]: # meters, and the average has to be in here
		var sum := 0; var most := 0
		for i in 30:
			clear(); var a := add(1, 0, 0, SPOT, 2); var o := tough(2, SPOT + Vector3(row[0], 0, 0)); br(a).slot = 1; aim(a, o.state.pos + Vector3(0, 1.1, 0)); sv.tick += i * 7; step(45 + i % 9); tap(a, F); step(3); sum += 9000 - o.health; most = maxi(most, 9000 - o.health)
		ok("%2d m: %d on average, %d at most" % [row[0], sum / 30, most], sum / 30 >= row[1] and sum / 30 <= row[2])
	ok("one shot never gets somebody with full health", g.damage * g.pellets * g.headshot_multiplier < 110)
	for cls in 5:
		clear(); var a := add(1, 0, 0, SPOT, 2); var o := add(2, 1, cls, SPOT + Vector3(0.9, 0, 0)); br(a).slot = 1; aim(a, o.state.pos + Vector3(0, 1.0, 0)); step(60); tap(a, F); step(20); var after := o.health; o.state.pos = SPOT + Vector3(0.9, 0, 0); aim(a, o.state.pos + Vector3(0, 1.0, 0)); step(1); tap(a, F); step(3)
		ok("two shots up close: %s %s" % [o.kit.display_name, "is still there" if o.alive else "is gone"], o.alive == (cls == 1) and after > 0, [o.kit.health, after, o.health])
	clear(); var a := add(1, 0, 0, SPOT, 2); br(a).slot = 1; step(60); tap(a, F); step(20); tap(a, F); var t := 0; while a.state.pistol_ammo < 2 and t < 400: step(1); t += 1
	ok("both barrels again after about 2 s", near(t / 60.0, 1.9, 0.35), t / 60.0)

## Throws one out of the hand, with the button down for this many ticks, and gives back how fast it flew and how far it came.
func lob(ticks: int, pitch := 0.0) -> Array:
	clear(); var at := Vector3(0, 0.05, -32); var a := add(1, 0, 0, at); br(a).yaw = -PI / 2; br(a).pitch = pitch; br(a).slot = 3; step(40); br(a).btn = F; step(ticks); br(a).btn = 0; var g: Grenade = null; var wait := 0
	while g == null and wait < 60: step(1); wait += 1; if not sv.grenades.is_empty(): g = sv.grenades[0]
	if g == null: return [0.0, 0.0, wait, null]
	var fuse := g.fuse - g.age; var speed := (g.vel - Vector3(0, Grenade.LOB - g.gravity * g.age / 60.0, 0)).length(); while not sv.grenades.is_empty(): step(1)
	return [speed, g.pos.x - at.x, wait, fuse]
func t_hand() -> void:
	clear(); var a := add(1, 0, 0, SPOT); step(20); var s := a.state; br(a).slot = 3; step(2); ok("key 4 takes it out", s.holding and s.picked and s.slot == 0 and s.grenades == 1); ok("everybody sees that", s.shown_flags() & Protocol.F_HOLDING != 0); step(40); ok("and nothing happens by itself", s.holding and sv.grenades.is_empty())
	tap(a, PlayerCmd.RELOAD); ok("the gun stays away", s.reload_t == 0 and s.loaded() == 25); br(a).btn = F; step(2); var early := s.pulled(); step(70); ok("holding the button pulls it back: %.2f after a moment, all the way after 1.2 s" % early, early < 0.05 and s.pulled() == 1.0); ok("others see that too", (s.shown_flags() >> Protocol.F_PULL_SHIFT) & Protocol.F_PULL_BITS == 15); step(120); ok("it doesn't go off in the hand", s.holding and s.pulled() == 1.0 and a.health == 150)
	br(a).btn = 0; step(7); ok("letting go throws it", sv.grenades.size() == 1 and s.grenades == 0); step(30); ok("then the gun comes back, although the key still says 4", not s.holding and s.slot == 0 and s.used_up); step(30); br(a).btn = F; step(3); br(a).btn = 0; ok("and shoots", s.ammo == 24); br(a).slot = 0; step(2); br(a).slot = 3; step(2); ok("no second one yet", not s.holding and s.used_up); br(a).slot = 0; step(31 * 60); br(a).slot = 3; step(3); ok("a new one after 30 s", s.holding)
	var click := lob(2); var third := lob(24); var half := lob(36); var full := lob(90); var quick := sv.defs[0].grenades[0].throw_speed
	ok("a click only lobs it: %.1f m/s, %.1f m far" % [click[0], click[1]], near(click[0], 8.0, 0.5) and click[1] < 10.5, click); ok("the longer the harder: %.1f, %.1f, %.1f m/s" % [third[0], half[0], full[0]], click[0] < third[0] and third[0] < half[0] and half[0] < full[0]); ok("all the way back it's a quarter harder than the quick throw", near(full[0] / quick, 1.25, 0.03), full[0] / quick); ok("and flies farther: %.1f m" % full[1], full[1] > half[1] and half[1] > click[1], [click[1], third[1], half[1], full[1]])
	clear(); a = add(1, 0, 0, Vector3(0, 0.05, -32)); br(a).yaw = -PI / 2; step(20); tap(a, G); var g: Grenade = null; var wait := 0
	while g == null and wait < 60: step(1); wait += 1; if not sv.grenades.is_empty(): g = sv.grenades[0]
	ok("the quick throw is as strong as it was", near((g.vel - Vector3(0, Grenade.LOB - g.gravity * g.age / 60.0, 0)).length(), 20.25, 0.2)); ok("the fuse starts when it leaves the hand", click[3] == full[3] and click[3] >= 88, [click[3], full[3]])
	clear(); a = add(1, 0, 0, SPOT); br(a).slot = 3; step(4); br(a).btn = F; step(1); br(a).btn = 0; step(3); ok("clicked too early: it waits until it's out", sv.grenades.is_empty()); step(20); ok("and flies then", sv.grenades.size() == 1)
	clear(); a = add(1, 0, 0, SPOT); br(a).slot = 3; step(40); tap(a, G); step(8); ok("the key for the quick throw works from the hand too", sv.grenades.size() == 1); g = sv.grenades[0]; ok("as strong as always", near(Vector2(g.vel.x, g.vel.z).length(), 20.25, 0.4), Vector2(g.vel.x, g.vel.z).length())

func t_cancel() -> void:
	clear(); var a := add(1, 0, 0, SPOT, 0, 0, 2); var s := a.state; br(a).slot = 3; step(40); br(a).btn = F; step(30); br(a).btn = F | A; step(2); ok("aiming calls it off", s.pull_t == 0 and s.holding and s.grenades == 1); br(a).btn = F; step(20); ok("the button that is still down doesn't start again", s.pull_t == 0); br(a).btn = 0; step(5); ok("nothing flew", sv.grenades.is_empty()); br(a).btn = F; step(10); ok("a new press does", s.pull_t > 0)
	br(a).slot = 1; step(2); ok("another weapon calls it off as well", s.slot == 1 and not s.holding and s.pull_t == 0 and s.grenades == 1); br(a).btn = 0; step(60); ok("and nothing flew", sv.grenades.is_empty()); br(a).slot = 3; step(40); br(a).slot = 1; step(2); ok("back to the one that was there before", s.slot == 1 and not s.holding); br(a).slot = 3; step(20); br(a).slot = 2; step(3); ok("or right to the bat", s.slot == 2 and not s.holding)
	clear(); a = add(1, 0, 0, SPOT); s = a.state; br(a).slot = 3; step(40); br(a).btn = F; step(30); a.protect_until = 0; sv._damage(a, 500, null, Protocol.Kill.FALL, SPOT, 0, Vector3.ZERO); step(5); ok("who dies with one in the hand drops nothing", not a.alive and sv.grenades.is_empty())
	clear(); a = add(1, 0, 0, SPOT); s = a.state; s.ammo = 7; step(2); tap(a, PlayerCmd.RELOAD); step(20); var left := s.ammo; ok("loading", s.reload_t > 0 and left == 7); br(a).slot = 3; step(4); ok("taking it out stops a reload", s.reload_t == 0 and s.holding, left); br(a).slot = 0; step(60); ok("and nothing got lost by it", s.ammo == 7 and s.reload_t == 0); tap(a, PlayerCmd.RELOAD); step(3 * 60); ok("it can be loaded again after that", s.ammo == 25)

func t_claymore() -> void:
	clear(); var a := add(1, 0, 0, SPOT, 0, 1); var s := a.state; br(a).pitch = -0.7; br(a).slot = 3; step(20); ok("key 4 takes the claymore out too", s.holding and s.picked); tap(a, F); step(3); ok("a click puts it down", sv.mines.size() == 1 and s.grenades == 0 and not s.holding); step(40); ok("the gun is back", s.slot == 0 and s.throw_t == 0 and s.draw_t == 0)
	clear(); a = add(1, 0, 0, SPOT, 0, 1); s = a.state; br(a).pitch = -0.7; step(5); tap(a, G); step(3); ok("the old way: G takes it out", s.holding and not s.picked); tap(a, G); step(2); ok("and puts it away", not s.holding and s.grenades == 1); step(30); tap(a, G); step(10); tap(a, F); step(2); ok("or a click puts it down", sv.mines.size() == 1)
	clear(); a = add(1, 0, 0, SPOT, 0, 1); s = a.state; br(a).pitch = -0.7; br(a).slot = 3; step(20); br(a).slot = 2; step(3); ok("another weapon puts it away", not s.holding and s.slot == 2 and s.grenades == 1)

func t_specials() -> void:
	clear(); var bob := add(1, 0, 1, SPOT); bob.state.ability_cd = 0; br(bob).slot = 3; step(40); tap(bob, PlayerCmd.ABILITY); ok("Bob dashes: the grenade goes away", bob.state.charging and not bob.state.holding); step(90); ok("and comes back after it", bob.state.holding and bob.state.grenades == 1)
	clear(); bob = add(1, 0, 1, SPOT, 0, 0, 3); bob.state.ability_cd = 0; br(bob).slot = 2; step(60); br(bob).btn = F; step(5); br(bob).btn = PlayerCmd.ABILITY; step(3); ok("no hammer while dashing", bob.state.charging and bob.state.swing_t == 0); br(bob).btn = 0; step(90); ok("it's still in the hands", bob.state.slot == 2)
	clear(); var tucker := add(1, 0, 2, SPOT); tucker.state.ability_cd = 0; br(tucker).slot = 3; step(40); tap(tucker, PlayerCmd.ABILITY); step(3); ok("Tucker's copies don't cost him the grenade in his hand", tucker.state.holding and sv.players.size() > 1); step(30)
	var copies: Array = sv.players.values().filter(func(p: GameServer.Player) -> bool: return p.decoy_of == 1); ok("copies carry the same", copies.size() > 0 and copies.all(func(p: GameServer.Player) -> bool: return p.weak_def.melee.damage < sv.defs[2].melee.damage)); clear()
	var james := add(1, 0, 3, SPOT); james.state.ability_cd = 0; br(james).slot = 3; step(40); tap(james, PlayerCmd.ABILITY); step(3); ok("Hellfire brings the gun back", not james.state.holding and james.state.slot == 0 and james.state.ability_t > 0)
	clear(); var jim := add(1, 0, 0, SPOT); jim.state.ability_cd = 0; br(jim).slot = 3; step(40); tap(jim, PlayerCmd.ABILITY); step(3); ok("Jim drives: the grenade goes away", jim.state.car_on and not jim.state.holding); tap(jim, PlayerCmd.ABILITY); step(90); ok("and is back when the hands are free", jim.state.holding)
	clear(); var carl := add(1, 0, 4, SPOT); carl.state.ability_cd = 0; br(carl).slot = 3; step(40); tap(carl, PlayerCmd.ABILITY); step(16); ok("Carl throws the bottle", sv.grenades.size() == 1 and sv.grenades[0].kind == GrenadeDef.Kind.MOLOTOV, sv.grenades.size()); ok("as hard as always", near(Vector2(sv.grenades[0].vel.x, sv.grenades[0].vel.z).length(), carl.kit.ability_throws.throw_speed, 1.0)); step(60); ok("and has his grenade again after it", carl.state.holding and carl.state.grenades == 1)

func t_daze() -> void:
	var n := sv.defs[0].grenades[2]; ok("4 seconds, 7 meters", near(n.lasts, 4.0) and near(n.radius, 7.0)); clear(); var a := add(1, 0, 0, SPOT, 0, 2); var foe := add(2, 1, 0, SPOT + Vector3(3, 0, 0)); var far := add(3, 1, 0, SPOT + Vector3(9.8, 0, 0)); var mate := add(4, 0, 1, SPOT + Vector3(3, 0, 1.2))
	var bang := func(at: Vector3) -> void: var g := Grenade.new(); g.set_def(n); g.owner = 1; g.team = 0; g.pos = at; g.age = g.fuse; sv._go_off(g, a)
	bang.call(SPOT + Vector3(1.8, 0.4, 0)); ok("who is close is dazed for 4 s", foe.dazed_until - sv.tick == 240, foe.dazed_until - sv.tick); ok("not farther away", far.dazed_until <= sv.tick); ok("teammates neither", mate.dazed_until <= sv.tick); ok("but the thrower is", a.dazed_until > sv.tick)
	clear(); a = add(1, 0, 0, Vector3(0, 0.05, -32), 0, 2); foe = add(2, 1, 0, Vector3(3, 0.05, -32)); br(foe).yaw = PI * 0.3; bang.call(Vector3(6, 0.5, -32)); ok("looking away doesn't help", foe.dazed_until > sv.tick)
	var w := sv.world; var found := false
	for i in 400: # somewhere with a wall in between
		var at := Vector3(randf_range(-50, 50), 0.4, randf_range(-25, 25)); var there := at + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
		if at.distance_to(there) < 2.0 or not w.ray_world(at, there + Vector3(0, 1.0, 0)) or not w.ray_world(at, there + Vector3(0, 0.2, 0)) or not w.ray_world(at, there + Vector3(0, 1.7, 0)) or not w.ray_floor(there + Vector3(0, 0.5, 0), there - Vector3(0, 0.8, 0)): continue
		clear(); a = add(1, 0, 0, SPOT, 0, 2); foe = add(2, 1, 0, there - Vector3(0, 0.35, 0)); if w.ray_world(at, foe.state.eye()) and w.ray_world(at, foe.state.pos + Vector3(0, 0.9, 0)) and w.ray_world(at, foe.state.pos + Vector3(0, 0.1, 0)): found = true; bang.call(at); break
	ok("not through a wall", found and foe.dazed_until <= sv.tick)

func t_locked() -> void:
	clear(); var g := Gear.new(); g.classes_open = 1; for i in 5: g.put(i, 1, 2, 3, 3); g.mains_open[i] = 1; g.seconds_open[i] = 1; g.melees_open[i] = 0b0101; g.nades_open[i] = 0b0011
	var b := StreamPeerBuffer.new(); g.write(b); ok("%d bytes for all of it" % Gear.BYTES, b.data_array.size() == Gear.BYTES); b.seek(0); var r := Gear.read(b); ok("read the way it was written", r.same(g) and r.melees_open == g.melees_open and r.nades_open == g.nades_open and r.mains_open == g.mains_open and r.seconds_open == g.seconds_open and r.classes_open == 1)
	var kit := r.outfit(sv.defs[0], 0); ok("the host hands out only what is unlocked", [kit.primary.model, kit.secondary.model, kit.melee.model, kit.grenade.model] == ["rifle", "pistol", "fists", "grenade"], [kit.primary.model, kit.secondary.model, kit.melee.model, kit.grenade.model]); r.melees[0] = 2; r.nades[0] = 1; kit = r.outfit(sv.defs[0], 0); ok("and that then", kit.melee.model == "bat" and kit.grenade.model == "claymore")
	for i in 5: for main in 3: for second in 4: for melee in 4: for nade in 5: for slot in 4:
		var c := Gear.pack(i, main, second, melee, nade, slot); if Gear.class_of(c) != i or Gear.slot_of(c) != slot or Gear.guns_of(c) != main + second * 4 + melee * 16 or c > 0x3FFF: ok("one number for everything", false, [i, main, second, melee, nade, slot]); return
	ok("one number for everything", true); var bots := {}; for k in 400: var x := sv._bot_gear(k % 5).outfit(sv.defs[k % 5], k % 5); bots[x.melee.model] = true; bots[x.secondary.model] = true; bots[x.grenade.model] = true
	ok("bots use everything", bots.size() == 4 + 4 + 5, bots.keys())

func t_messages() -> void:
	clear(); var a := add(1, 0, 0, SPOT, 0, 0, 1); var o := add(2, 1, 0, SPOT + Vector3(1.3, 0, 0)); br(a).slot = 2; aim(a, o.state.pos + Vector3(0, 1.0, 0)); step(60); br(a).btn = F; var t := 0
	while o.alive and t < 600: step(1); o.state.pos = SPOT + Vector3(1.3, 0, 0); t += 1
	var told := false
	for data in sv.said:
		var r := Wire.reader(data); if r.get_u8() != Protocol.S.DEATH: continue
		var v := r.get_u8(); var k := r.get_u8(); var cause := r.get_u8(); var code := r.get_u16(); Wire.get_vec3(r); Wire.get_vel(r); var how := r.get_u8(); told = true
		ok("the message about it: who, whom, with what", v == 2 and k == 1 and cause == Protocol.Kill.MELEE and Gear.slot_of(code) == 2 and Gear.unpack(code, sv.defs).weapon(2).model == "knuckles" and how & Protocol.HOW_MELEE != 0 and (how >> Protocol.HOW_GUN_SHIFT) & 3 == 1 and how & Protocol.HOW_PISTOL == 0, [cause, code, how]); ok("for the logbook that's melee", LogStats.what_did_it(cause, how) == LogStats.What.MELEE)
	ok("everybody was told", told); var s := PlayerState.new(); a.state.holding = true; a.state.pull_t = 40; a.state.picked = true; a.state.used_up = true; a.state.swing_t = 7; a.state.melee_cd = 33; a.state.slot = 2; var b := StreamPeerBuffer.new(); a.state.write(b); b.seek(0); s.read(b); s.team = a.state.team; ok("the player's own state arrives as it is", s.matches(a.state) and s.slot == 2 and s.pull_t == 40 and s.used_up and s.picked and s.swing_t == 7 and s.melee_cd == 33, s.difference(a.state))
	var c := PlayerCmd.new(); for k in 4: c.buttons = PlayerCmd.slot(k) | F | G | A; var bb := StreamPeerBuffer.new(); c.write(bb); bb.seek(0); var d := PlayerCmd.new(); d.read(bb); if d.want() != k or not d.buttons & G or not d.buttons & F: ok("slot %d in the buttons" % k, false)
	ok("all four slots fit into the buttons", true)

func t_bots() -> void:
	clear(); var a := add(1, 0, 0, SPOT); a.brain = BotBrain.new(sv, a, 2); a.state.ammo = 0; a.state.pistol_ammo = 0; var o := tough(2, SPOT + Vector3(1.6, 0, 0), 1); (a.brain as BotBrain).on_spawn(-PI / 2); var used := {}
	for i in 240: step(1); a.state.ammo = 0; a.state.pistol_ammo = 0; a.health = 150; o.state.pos = SPOT + Vector3(1.6, 0, 0); used[a.state.slot] = true
	ok("a bot without bullets uses its fists", used.has(2) and o.health < 9000, [used.keys(), 9000 - o.health])
	var hurt := [0, 0]
	for blind in 2:
		for i in 12:
			clear(); a = add(1, 0, 0, SPOT); a.brain = BotBrain.new(sv, a, 2); o = tough(2, SPOT + Vector3(9, 0, 0), 1); (a.brain as BotBrain).on_spawn(-PI / 2); if blind: sv._daze(a, 240)
			for k in 200: step(1); a.health = 150; o.state.pos = SPOT + Vector3(9, 0, 0)
			hurt[blind] += 9000 - o.health
	ok("a blinded bot hits next to nothing: %d instead of %d" % [hurt[1] / 12, hurt[0] / 12], hurt[0] > 600 and hurt[1] < hurt[0] * 0.3)
