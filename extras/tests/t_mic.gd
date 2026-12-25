extends Node
# What goes out with the microphone always on: --in=a.wav (16 kHz mono 16 bit) [--out=b.wav] [--filter=0]
# Runs recordings through the same code as a real microphone, as if it had 48000 samples a second.
func _ready() -> void:
	var a := {}; for q in OS.get_cmdline_user_args(): a[q.get_slice("=", 0).trim_prefix("--")] = q.substr(q.find("=") + 1)
	Settings.values["noise_filter"] = a.get("filter", "1") == "1"
	for file: String in String(a["in"]).split(","):
		var raw := FileAccess.get_file_as_bytes(file).slice(44); var n := raw.size() / 2; var m := VoiceMic.new(); m._open = true; m._rate = 48000; m._block = 1920; m._side = 480; m._margin = 160; m._flow.resize(VoiceCode.LEAD * 2)
		var wide := PackedVector2Array(); wide.resize(n * 3)
		for i in n:
			var v := raw.decode_s16(i * 2) / 32768.0; var w := raw.decode_s16(mini(i + 1, n - 1) * 2) / 32768.0
			for k in 3: wide[i * 3 + k] = Vector2.ONE * lerpf(v, w, k / 3.0)
		var out := StreamPeerBuffer.new(); var sent := 0; var opened := 0; var was := false; var pieces := 0; var t := 0; var bad := 0; var times: Array[String] = []; var which := PackedInt32Array()
		for at in range(0, wide.size() - 1920, 1920):
			m._raw.append_array(wide.slice(at, at + 1920)); var began := Time.get_ticks_usec(); var got := m.listen(true, true); t += Time.get_ticks_usec() - began; pieces += 1; sent += got.size(); for q in got.size(): which.append(pieces - got.size() + q)
			if m.speaking and not was: opened += 1; times.append("%.1f" % (at / 48000.0))
			was = m.speaking
			for d in got:
				var s := VoiceCode.unpack(d); if s.size() != VoiceCode.PIECE: bad += 1
				for v in s: out.put_16(clampi(int(v.x * 32767.0), -32767, 32767))
			if got.is_empty(): for k in 640: out.put_16(0)
		print("%s: %d of %d pieces sent, opened %d times at %s, broken %d, %.2f ms each" % [file.get_file(), sent, pieces, opened, times, bad, t / 1000.0 / pieces])
		if a.has("out"): FileAccess.open(a["out"] + "_" + file.get_file() + ".txt", FileAccess.WRITE).store_string("\n".join(Array(which).map(func(q: int) -> String: return str(q))))
		if a.has("out"): var h := FileAccess.get_file_as_bytes(file).slice(0, 44); h.encode_u32(40, out.data_array.size()); h.encode_u32(4, 36 + out.data_array.size()); var o := FileAccess.open(a["out"] + "_" + file.get_file(), FileAccess.WRITE); o.store_buffer(h + out.data_array); o.close()
	get_tree().quit()
