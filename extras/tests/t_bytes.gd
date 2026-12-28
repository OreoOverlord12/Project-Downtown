extends Node
# How much the host sends to one player in a full bot match, by kind of message (it also runs in 0.7.4): --secs=90 [--map=creekside --size=12]
class Count extends GameServer:
	var by := {}; var on := false
	func _send(p: Player, ch: int, b: StreamPeerBuffer, sure := true) -> void:
		if on and not p.is_bot: var k := b.data_array[0]; by[k] = by.get(k, 0) + b.data_array.size(); by["n%d" % k] = by.get("n%d" % k, 0) + 1
		super(p, ch, b, sure)
func ticks(n: int) -> void: for i in n: await get_tree().physics_frame
func _ready() -> void:
	var secs := 90; for q in OS.get_cmdline_user_args(): if q.begins_with("--secs="): secs = int(q.get_slice("=", 1))
	InputSetup.apply(); Settings.values["voice"] = 0; var sv := Count.new(); add_child(sv); var o := GameServer.Options.new(); o.use_internet = false; o.bots = true; o.bot_fill = 6; o.port = 25731 + randi() % 200; o.score_limit = 0; o.time_limit_minutes = 0
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--map="): var m := MapList.of(q.get_slice("=", 1)); o.map_path = m.path; o.team_size = m.most; o.bot_fill = m.usual
		if q.begins_with("--size="): o.bot_fill = int(q.get_slice("=", 1))
	sv.start(o); await ticks(20)
	var c := GameClient.new(); add_child(c); c.join("127.0.0.1", o.port, "One", 0); while c.status != GameClient.Status.PLAYING: await ticks(1)
	c.deploy(0); await ticks(120); sv.on = true; var sent: int = sv._host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA); await ticks(secs * 60); sent = int(sv._host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)); var names := Protocol.S.keys(); var total := 0
	for k in sv.by: if k is int: total += sv.by[k]
	print("BYTES everything on the wire, positions included: ", snappedf(sent * 8.0 / 1000 / secs, 0.1), " kbit/s for one player")
	print("BYTES total ", snappedf(total * 8.0 / 1000 / secs, 0.1), " kbit/s"); for k in sv.by: if k is int and sv.by[k] * 8.0 / 1000 / secs > 0.005: print("BYTES   ", names[k - 1], " ", snappedf(sv.by[k] * 8.0 / 1000 / secs, 0.01), " kbit/s, ", sv.by["n%d" % k], " messages")
	c.leave(); sv.stop(); get_tree().quit()
