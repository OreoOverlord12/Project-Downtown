extends Node
# A real player as Carl, who throws a Molotov in the last moment of the match (LATE ticks after the end).
var cl: GameClient; var me := OS.get_environment("WHO"); var ended := 0; var threw := 0; var beat := 0; var shown := -9; var seen := 0
func _ready() -> void:
	InputSetup.apply(); cl = GameClient.new(); cl.map_path = GameConst.CITY; add_child(cl)
	cl.joined.connect(func() -> void: cl.deploy(4))
	cl.closed.connect(func(r: String) -> void: printerr(me, " closed ", r); get_tree().quit())
	cl.input_override = drive
	get_tree().create_timer(5.0).timeout.connect(func() -> void: printerr(me, " class ", cl.class_index, " cooldown ", cl.state.ability_cd))
	await get_tree().process_frame
	cl.join("127.0.0.1", int(OS.get_environment("PORT")), me, 4)
func drive(c: GameClient, cmd: PlayerCmd) -> void:
	if not c.alive: return
	c.pitch = 0.3
	var near := c.phase == Protocol.Phase.PLAYING and c.phase_end_tick > 0 and c.phase_end_tick - c._last_snapshot < 12 or c.phase == Protocol.Phase.ENDED and ended < 60
	if near and c.state.ability_cd == 0 and c.seq % 20 < 10: cmd.buttons |= PlayerCmd.ABILITY
func _process(_d: float) -> void:
	if cl.status != GameClient.Status.PLAYING: return
	if cl.phase == Protocol.Phase.ENDED:
		ended += 1
		if cl.seconds_left() != shown:
			shown = cl.seconds_left(); printerr(me, " New match in ", shown, "   others' things in the air: ", cl.grenades._views.filter(func(v: Variant) -> bool: return not v.mine).size())
	elif ended > 0:
		ended = 0; shown = -9; seen += 1; printerr(me, " NEW MATCH STARTED, number ", seen)
