extends Node
# The surroundings of a map for three minutes, while somebody walks across it: what plays, how often, how loud.   --map=creekside
func _ready() -> void:
	var which := "creekside"; for a in OS.get_cmdline_user_args(): if a.begins_with("--map="): which = a.trim_prefix("--map=")
	var map: GameMap = load("res://maps/%s.tscn" % which).instantiate(); add_child(map); await get_tree().physics_frame; await get_tree().physics_frame
	var w := SimWorld.new(); w.setup(get_viewport().find_world_3d()); map.add_doors(w); map.add_windows(w); map.add_props(w)
	var s := MapSounds.new(); add_child(s); s.setup(map, w); print("background ", map.background, " creek ", map.creek.size(), " fords ", s._fords.size())
	var cam := AudioListener3D.new(); add_child(cam); cam.make_current(); var heard := {}; var was := {}; var t := 0.0
	var road: Array[Vector3] = [Vector3(-30, 1.7, -25), Vector3(-22, 1.7, -10), Vector3(-5, 1.7, -4), Vector3(14, 1.7, 14), Vector3(24, 1.7, 33), Vector3(60, 1.7, 30)]
	while t < 180.0:
		var k := t / 180.0 * (road.size() - 1); var at := road[int(k)].lerp(road[mini(int(k) + 1, road.size() - 1)], fmod(k, 1.0)); cam.global_position = at
		if int(t) == 90 and t - int(t) < 0.05: s.startle(at)
		s.update(at, 0.05); t += 0.05
		for p in s.find_children("*", "AudioStreamPlayer3D", true, false) + s.find_children("*", "AudioStreamPlayer", true, false):
			if p.playing and not was.get(p, false): var n: String = p.stream.resource_path.get_file() if p.stream != null else "?"; heard[n] = heard.get(n, 0) + 1
			was[p] = p.playing
		if fmod(t, 15.0) < 0.05: print("%5.0f s at %5.1f %5.1f indoors %s  all around %.1f dB  creek %s %.1f dB, %.1f m away" % [t, at.x, at.z, s.indoors, s._all_around.volume_db, s._creek.playing if s._creek != null else false, s._creek.volume_db if s._creek != null else 0.0, at.distance_to(s._creek_at)])
		if fmod(t, 0.5) < 0.05: await get_tree().process_frame
		for p in s._singers: if p.voice.playing and _r.randf() < 0.02: p.voice.stop() # time runs faster here than the sound
		for p in s._others: if p.playing and _r.randf() < 0.02: p.stop()
	print(heard); w.cleanup(); get_tree().quit()
var _r := RandomNumberGenerator.new()
