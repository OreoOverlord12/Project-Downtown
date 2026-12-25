extends Node
# Who gets to hear whom: real connections, one server and four players in one program. Works without a screen.
var sv: GameServer; var cl: Array[GameClient] = []; var fails := 0
class Ear extends VoiceChat:
	var got: Array = []
	func hear(id: int, number: int, data: PackedByteArray) -> void: got.append([id, number, data.size()]); super(id, number, data)
func ok(what: String, good: bool) -> void:
	print("  ", "ok   " if good else "FAIL ", what); if not good: fails += 1
func ticks(n: int) -> void: for i in n: await get_tree().physics_frame
func srv(i: int) -> GameServer.Player: return sv.players[cl[i].my_id]
func clear() -> void: for c in cl: (c.voice as Ear).got.clear()
func got(i: int) -> int: return (cl[i].voice as Ear).got.size()
var fix: Array[Vector3] = [Vector3(-52, 0.05, 0), Vector3(-42, 0.05, 0), Vector3(43, 0.05, 0), Vector3(53, 0.05, 0)]; var hold := true
func _physics_process(_d: float) -> void:
	if hold and cl.size() == 4 and sv != null:
		for i in 4: if sv.players.has(cl[i].my_id) and srv(i).alive: srv(i).state.pos = fix[i]; srv(i).state.vel = Vector3.ZERO; srv(i).health = 100; srv(i).protect_until = sv.tick + 100
func say(i: int, n: int, size := VoiceCode.BYTES) -> void:
	for k in n: var d := PackedByteArray(); d.resize(size); d.fill(k); cl[i].send_voice(k, d)
func _ready() -> void:
	InputSetup.apply(); Settings.values["voice"] = 1; sv = GameServer.new(); add_child(sv); var o := GameServer.Options.new(); o.local_only = true; o.bots = false; o.bot_fill = 0; o.port = 25610; o.score_limit = 0; o.time_limit_minutes = 0; sv.start(o); await ticks(10)
	for i in 4:
		GameClient._secret = "player %d" % i # otherwise the server thinks it's the same person coming back
		var c := GameClient.new(); c.voice = Ear.new(); add_child(c); c.join("127.0.0.1", 25610, ["Ann", "Ben", "Cat", "Dan"][i], 0); cl.append(c); c.input_override = func(_g: GameClient, k: PlayerCmd) -> void: k.buttons = 0
		for k in 600: await ticks(1); if c.status == GameClient.Status.PLAYING: break
	for i in 600: await ticks(1); if cl.all(func(c: GameClient) -> bool: return c.status == GameClient.Status.PLAYING): break
	ok("all four are in", sv.human_count() == 4); say(0, 5); await ticks(20); ok("nobody hears somebody who's still picking a class", got(1) + got(2) + got(3) == 0)
	for i in 3: cl[i].deploy(0)
	for i in 900: await ticks(1); if range(3).all(func(q: int) -> bool: return cl[q].alive): break
	await ticks(30); clear(); say(0, 5); await ticks(20); ok("10 m away hears it: %d of 5" % got(1), got(1) == 5); ok("95 m away as well: %d" % got(2), got(2) == 5); ok("who's still picking a class doesn't: %d" % got(3), got(3) == 0); ok("and I don't hear myself", got(0) == 0)
	cl[3].deploy(0); for i in 900: await ticks(1); if cl[3].alive: break
	await ticks(30); clear(); say(0, 5); await ticks(20); ok("105 m away doesn't: %d" % got(3), got(3) == 0); var first: Array = (cl[1].voice as Ear).got[0]; ok("it says who it was and arrives whole: %s" % [first], first == [cl[0].my_id, 0, VoiceCode.BYTES])
	await ticks(60); clear(); say(3, 4); await ticks(20); ok("the other way round: %d %d %d" % [got(0), got(1), got(2)], got(0) == 0 and got(1) == 4 and got(2) == 4)
	Settings.values["voice"] = 0; cl[1].voice._tell_server(); Settings.values["voice"] = 1; await ticks(3); clear(); cl[1].want_voices(false); await ticks(10); say(0, 5); await ticks(20); ok("switched off: hears nothing", got(1) == 0 and got(2) == 5); cl[1].want_voices(true); await ticks(60)
	clear(); say(0, 400); await ticks(30); var many := got(1); ok("a flood is cut down: %d of 400" % many, many >= 10 and many <= 30); await ticks(60)
	clear(); for size: int in [0, 1, 100, 271, 273, 1200]: say(0, 2, size)
	await ticks(20); ok("pieces of the wrong size go nowhere", got(1) == 0)
	fix[1] = Vector3(53, 0.05, 0); await ticks(20); clear(); var piece := PackedByteArray(); piece.resize(3 + VoiceCode.BYTES); sv._on_voice(srv(0), piece); srv(1).state.car_on = true; srv(1).state.car_pos = Vector3(-45, 0.1, 0); sv._on_voice(srv(0), piece); srv(1).state.car_on = false; await ticks(10); ok("whoever drives an RC car also listens from there: %d" % got(1), got(1) == 1); fix[1] = Vector3(-42, 0.05, 0); await ticks(60)
	hold = false; sv._kill(srv(0), srv(3), 0 as Protocol.Kill, Vector3.ZERO); await ticks(10); clear(); say(0, 3); await ticks(15); ok("you can still curse for a moment after you died: %d" % got(1), got(1) == 3 and not srv(0).alive); hold = true
	# muting: neither voice nor text
	var heard: Array[String] = []; cl[1].chat.connect(func(who: String, _t: int, _o: bool, text: String) -> void: heard.append(who + ": " + text)); cl[0].say_chat("hello", false); await ticks(15); ok("text arrives: %s" % [heard], heard.size() == 1)
	for k in 4: cl[1].roster[cl[k].my_id].stat_code = "CODE%d" % k
	VoiceChat.muted[VoiceChat.key_of(cl[1].roster[cl[0].my_id])] = true; cl[0].say_chat("are you there", false); await ticks(15); ok("muted: no text", heard.size() == 1); ok("muted: is_muted", cl[1].voice.is_muted(cl[0].my_id) and not cl[1].voice.is_muted(cl[2].my_id)); VoiceChat.muted.clear()
	cl[2]._disconnect(); await ticks(60); say(0, 3); await ticks(20); ok("somebody left: nothing breaks", sv.human_count() == 3)
	# only the closest five get through at the same time
	var ear := GameServer.Player.new(); var let := []
	for i in 8: var q := GameServer.Player.new(); q.id = 100 + i; sv._has_ear_for(ear, q, 80.0 - i * 10.0, 1000)
	for i in 8: var q := GameServer.Player.new(); q.id = 100 + i; let.append(int(sv._has_ear_for(ear, q, 80.0 - i * 10.0, 1040)))
	ok("only the closest five at once: %s" % [let], let == [0, 0, 0, 1, 1, 1, 1, 1]); var late := GameServer.Player.new(); late.id = 100; ok("and the others again once it's quiet", sv._has_ear_for(ear, late, 80.0, 2000))
	print("failed: ", fails); sv.stop(); get_tree().quit()
