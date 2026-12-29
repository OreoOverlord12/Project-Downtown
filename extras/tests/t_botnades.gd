extends Node
# --guess=0.17 tries another number than usual.
# How good are bots with grenades? Bot matches as fast as the PC can: throws, damage and kills. --map= --size= --secs= --skill= --seed=
class Watch extends GameServer:
	var kills_by := {}; var thrown := 0; var last := 1
	func _kill(o: Player, by: Player, cause: Protocol.Kill, push: Vector3) -> void: kills_by[cause] = int(kills_by.get(cause, 0)) + 1; super(o, by, cause, push)
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + k + "="): return a.get_slice("=", 1)
	return d
func _ready() -> void:
	seed(int(arg("seed", "1"))); var sv := Watch.new(); add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.port = 24000 + OS.get_process_id() % 900; o.map_path = MapList.of(arg("map", "city")).path; o.team_size = int(arg("size", "8")); o.bot_fill = o.team_size; o.score_limit = 0; o.time_limit_minutes = 0; o.bot_skill = int(arg("skill", "1"))
	for i in 3: if arg("guess", "") != "": BotBrain.THROW_GUESS[i] = float(arg("guess", "0"))
	await sv.start(o); sv.set_physics_process(false); var seen := {}
	for i in int(float(arg("secs", "300")) * 60.0):
		sv._physics_process(1.0 / 60.0)
		for g in sv.grenades: if g.kind == GrenadeDef.Kind.NORMAL and not seen.has(g.get_instance_id()): seen[g.get_instance_id()] = true; sv.thrown += 1
		if i % 600 == 0: await get_tree().process_frame
	var all := 0; for k: int in sv.kills_by: all += sv.kills_by[k]
	var n := int(sv.kills_by.get(Protocol.Kill.GRENADE, 0)); print("skill %d: %d plain grenades, %d kills with them (%.0f%% of %d), %.2f each" % [o.bot_skill, sv.thrown, n, 100.0 * n / maxf(all, 1), all, float(n) / maxf(sv.thrown, 1)]); get_tree().quit()
