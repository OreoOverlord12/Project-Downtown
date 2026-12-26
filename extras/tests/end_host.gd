extends Node
# A match with no bots that ends after a few seconds, several times in a row.
var sv: GameServer; var last := -1; var ends := 0
func _ready() -> void:
	sv = GameServer.new(); add_child(sv); var o := GameServer.Options.new(); o.port = int(OS.get_environment("PORT")); o.use_internet = false; o.bots = false; o.score_limit = 0
	await sv.start(o)
func _physics_process(_d: float) -> void:
	if sv == null or sv.players.size() < 2: return
	for p: GameServer.Player in sv.players.values(): p.state.ability_cd = 0
	if sv.phase != last:
		last = sv.phase
		if last == Protocol.Phase.PLAYING: sv.phase_end_tick = sv.tick + 15 * 60; sv._match_dirty = true
		else: ends += 1; printerr("HOST match ", ends, " over")
