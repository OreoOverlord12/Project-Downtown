extends Node
## Plays sounds and music. All of it was made for this game (see audio/README.txt).

const FOLDER := "res://audio/"
const VOICES_3D := 28
const VOICES_2D := 10

var _streams := {}
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_2d: Array[AudioStreamPlayer] = []
var _next_3d := 0
var _next_2d := 0
var _silent := false
var _music: Array[AudioStreamPlayer] = [] ## two, so one tune can fade into the other
var _tune := ""
var _fade: Array[float] = [0.0, 0.0]
var _on := 0
const WORLD := &"World"
var _bus := 0
var _deaf: AudioEffectLowPassFilter
var _dull := 0.0
var _ringing: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_silent = DisplayServer.get_name() == "headless"
	if _silent:
		return
	# Everything but the ringing in the ears goes through here, so it can be muffled.
	AudioServer.add_bus()
	_bus = AudioServer.bus_count - 1
	AudioServer.set_bus_name(_bus, WORLD)
	AudioServer.set_bus_send(_bus, &"Master")
	_deaf = AudioEffectLowPassFilter.new()
	AudioServer.add_bus_effect(_bus, _deaf)
	AudioServer.set_bus_effect_enabled(_bus, 0, false)
	_ringing = AudioStreamPlayer.new()
	add_child(_ringing)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		m.bus = WORLD
		add_child(m)
		_music.append(m)
	for i in VOICES_2D:
		var p := AudioStreamPlayer.new()
		p.bus = WORLD
		add_child(p)
		_pool_2d.append(p)
	for i in VOICES_3D:
		var p := AudioStreamPlayer3D.new()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.unit_size = 9.0
		p.max_distance = 90.0
		p.attenuation_filter_cutoff_hz = 9000.0
		p.attenuation_filter_db = -14.0
		p.bus = WORLD
		add_child(p)
		_pool_3d.append(p)


## Where the sounds of the match go.
func world_bus() -> StringName:
	return &"Master" if _silent else WORLD


## After a concussion grenade: everything sounds far away, and the ears ring. 1 = as bad as it
## gets, 0 = all is well again.
func muffle(amount: float) -> void:
	if _silent or amount == _dull:
		return
	if _dull <= 0.0 and amount > 0.0:
		_ringing.stream = _get_stream("ringing")
		_ringing.volume_db = -9.0 + linear_to_db(maxf(Settings.num("effects_volume"), 0.0001))
		if _ringing.stream != null:
			_ringing.play()
	_dull = amount
	AudioServer.set_bus_effect_enabled(_bus, 0, amount > 0.0)
	_deaf.cutoff_hz = 20000.0 * pow(0.022, clampf(amount, 0.0, 1.0))
	AudioServer.set_bus_volume_db(_bus, -9.0 * amount)
	if amount <= 0.0:
		_ringing.stop()


func _get_stream(sound: String) -> AudioStream:
	if not _streams.has(sound):
		var path := FOLDER + sound + ".wav"
		_streams[sound] = load(path) if ResourceLoader.exists(path) else null
	return _streams[sound]


## For those who play it themselves.
func stream_of(sound: String) -> AudioStream:
	return null if _silent else _get_stream(sound)


## Loads everything up front so nothing hitches mid-fight.
func preload_all() -> void:
	if _silent:
		return
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".wav"):
			_get_stream(file.get_basename())


## Which tune plays now: "menu", "match", or "" for none. Fades over by itself.
func music(tune: String) -> void:
	if tune == _tune or _silent:
		return
	_tune = tune
	_on = 1 - _on
	var p := _music[_on]
	var path := FOLDER + "music_" + tune + ".ogg"
	p.stream = load(path) if tune != "" and ResourceLoader.exists(path) else null
	if p.stream is AudioStreamOggVorbis:
		(p.stream as AudioStreamOggVorbis).loop = true
	_fade[_on] = 0.0
	if p.stream != null and Settings.num("music") > 0.0:
		p.volume_db = -80.0
		p.play()


const MUSIC_LEVEL := {"menu": -4.0, "match": -12.5} ## dB, so that steps and shots stay easy to hear


func _process(dt: float) -> void:
	if _silent:
		return
	var want := Settings.num("music")
	for i in 2:
		var p := _music[i]
		_fade[i] = move_toward(_fade[i], 1.0 if i == _on else 0.0, dt / 1.6)
		if p.stream == null:
			continue
		if _fade[i] <= 0.0 and i != _on:
			p.stop()
			p.stream = null
			continue
		if want <= 0.001:
			if p.playing:
				p.stop()
			continue
		if not p.playing:
			p.play()
		var level: float = MUSIC_LEVEL.get(p.stream.resource_path.get_file().get_basename().trim_prefix("music_"), -12.0)
		p.volume_db = level + linear_to_db(maxf(want * want * _fade[i], 0.00001)) + 4.4


## A sound that goes on without a seam, like a motor or the street.
func looping(sound: String) -> AudioStream:
	if _silent:
		return null
	var stream := _get_stream(sound) as AudioStreamWAV
	if stream != null:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	return stream


## A sound in your own head: menus, hit markers, your own gun.
func play(sound: String, volume_db := 0.0, pitch := 1.0, vary := 0.0) -> void:
	if _silent:
		return
	var stream := _get_stream(sound)
	if stream == null:
		return
	var p := _pool_2d[_next_2d]
	_next_2d = (_next_2d + 1) % _pool_2d.size()
	p.stream = stream
	p.volume_db = volume_db + linear_to_db(maxf(Settings.num("effects_volume"), 0.0001))
	p.pitch_scale = pitch * randf_range(1.0 - vary, 1.0 + vary)
	p.play()


## A sound somewhere in the world.
func play_at(sound: String, where: Vector3, volume_db := 0.0, pitch := 1.0, vary := 0.05) -> void:
	if _silent:
		return
	var stream := _get_stream(sound)
	if stream == null:
		return
	var p := _pool_3d[_next_3d]
	for i in _pool_3d.size():
		var q := _pool_3d[(_next_3d + i) % _pool_3d.size()]
		if not q.playing:
			p = q
			_next_3d = (_next_3d + i) % _pool_3d.size()
			break
	_next_3d = (_next_3d + 1) % _pool_3d.size()
	p.stream = stream
	p.volume_db = volume_db + linear_to_db(maxf(Settings.num("effects_volume"), 0.0001))
	p.pitch_scale = pitch * randf_range(1.0 - vary, 1.0 + vary)
	p.global_position = where
	p.play()
