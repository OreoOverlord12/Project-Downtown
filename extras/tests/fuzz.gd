extends SceneTree
func _initialize() -> void: go.call_deferred()
func go() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 6
	var h := ENetConnection.new(); h.create_host(4, 5); var pr := h.connect_to_host("127.0.0.1", 25200, 5, 1)
	for i in 100:
		var e := h.service(10)
		if e[0] == ENetConnection.EVENT_CONNECT: break
	var map: GameMap = load(GameConst.CITY).instantiate(); get_root().add_child(map)
	var b := Wire.message(Protocol.C.HELLO); b.put_u16(GameConst.PROTOCOL_VERSION); b.put_u32(map.fingerprint()); Wire.put_text(b, "Fuzz\u202e[b]<x>\n"); Wire.put_text(b, ""); b.put_u8(200); b.put_u8(231); b.put_u8(222); for q in [255, 9, 3, 200, 1, 7, 7, 255, 0, 3, 9, 250, 8, 1, 2]: b.put_u8(q) # sights
	for q in [255, 7, 200, 3, 9, 238]: b.put_u8(q) # guns
	pr.send(0, b.data_array, 1)
	print("map ", map.fingerprint(), " state ", pr.get_state())
	var sent := 0; var alive_msgs := 0
	for f in 900:
		for k in 12:
			var n := rng.randi_range(1, 200); var d := PackedByteArray(); d.resize(n)
			for i in n: d[i] = rng.randi() & 255
			if rng.randf() < 0.7: d[0] = rng.randi_range(0, 28)
			if d[0] == 8 or d[0] == 5: d[0] = 2
			pr.send(rng.randi_range(0, 4), d, 1 if rng.randf() < 0.2 else 0); sent += 1
		var talk := PackedByteArray(); talk.resize(275); for i in 275: talk[i] = rng.randi() & 255
		talk[0] = 12; talk.encode_u16(1, f); pr.send(4, talk, 0)
		# plausible input with extreme values
		var c := Wire.message(Protocol.C.INPUT); c.put_u32(f * 3 + 5); c.put_u16(1); c.put_u8(3)
		for i in 3 * PlayerCmd.BYTES: c.put_u8([0, 255, 127, 128][rng.randi() % 4])
		pr.send(3, c.data_array, 0)
		for i in 20:
			var e := h.service(0)
			if e[0] == ENetConnection.EVENT_RECEIVE: pr.get_packet(); alive_msgs += 1
			elif e[0] == ENetConnection.EVENT_NONE: break
		await create_timer(0.008).timeout
	print("fuzz sent ", sent, " garbage messages; server kept talking: ", alive_msgs, " messages back; state ", pr.get_state())
	pr.peer_disconnect_now(); h.flush(); quit()
