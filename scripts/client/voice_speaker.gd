class_name VoiceSpeaker
extends RefCounted
## Plays one person's voice out of the pieces that arrive over the internet, some a bit early,
## some a bit late, and some not at all.

const WAIT := 0.06 ## seconds of sound collected before it starts, so late pieces leave no holes
const MOST_WAIT := 0.24
const TOO_MUCH := 0.20 ## this much more than that waiting to be played means it lags behind
const ROOM := 1.0

var loud := 0.0 ## right now, 0 to 1
var silent_for := 99.0 ## seconds since the last piece came in
var _player: Node ## an AudioStreamPlayer, or a 3D one
var _play: AudioStreamGeneratorPlayback
var _room := 0
var _next := -1
var _last := PackedVector2Array() ## the piece that was added last
var _new: Array[Array] = [] ## pieces that came in since the last frame: number and sound
var _wait := WAIT


func _init(player: Node) -> void:
	_player = player
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = VoiceCode.RATE
	stream.buffer_length = ROOM
	player.set("stream", stream)


## Call every frame.
func update(dt: float) -> void:
	silent_for += dt
	for i in _new.size():
		_add(_new[i][0], _new[i][1], _new.size() - i - 1)
	_new.clear()
	if silent_for > 0.12:
		loud = move_toward(loud, 0.0, dt * 6.0)
	if silent_for > 3.0 and _play != null:
		_player.call("stop")
		_play = null


## How many samples are still waiting to be played.
func waiting() -> int:
	return _room - _play.get_frames_available() if _play != null else 0


## "number" counts up with every piece, so missing ones get noticed.
func hear(number: int, data: PackedByteArray) -> void:
	var sound := VoiceCode.unpack(data)
	if not sound.is_empty() and _new.size() < 8:
		_new.append([number, sound])


func _add(number: int, sound: PackedVector2Array, more: int) -> void:
	var missing := (number - _next) & 0xffff if _next >= 0 else 0
	if missing > 0x8000:
		return # too late, its moment is over
	if _play == null:
		_player.call("play")
		_play = _player.call("get_stream_playback") as AudioStreamGeneratorPlayback
		if _play == null:
			return
		_room = _play.get_frames_available()
	var left := waiting()
	if left <= 0:
		if silent_for < 0.4:
			_wait = minf(_wait + 0.04, MOST_WAIT) # it ran dry in the middle of talking: collect more
		else:
			_wait = move_toward(_wait, WAIT, 0.02)
		_silence(roundi(_wait * VoiceCode.RATE) - more * VoiceCode.PIECE)
		_ease_in(sound)
	elif missing > 0 and missing <= 5:
		_patch()
		_silence((missing - 1) * VoiceCode.PIECE)
		_ease_in(sound)
	elif left > roundi((_wait + TOO_MUCH) * VoiceCode.RATE):
		_next = (number + 1) & 0xffff
		silent_for = 0.0
		return
	if _play.can_push_buffer(sound.size()):
		_play.push_buffer(sound)
	_last = sound
	_next = (number + 1) & 0xffff
	silent_for = 0.0
	var sum := 0.0
	for i in range(0, sound.size(), 8):
		sum += sound[i].x * sound[i].x
	loud = clampf(sqrt(sum / (sound.size() / 8.0)) * 5.0, 0.0, 1.0)


## One piece got lost on the way. The one before it, played backwards and fading out, joins up
## without a click, and hardly anybody notices.
func _patch() -> void:
	var fill := PackedVector2Array()
	var n := _last.size()
	fill.resize(VoiceCode.PIECE)
	for i in n:
		fill[i] = _last[n - 1 - i] * (1.0 - float(i) / n)
	if _play.can_push_buffer(fill.size()):
		_play.push_buffer(fill)


func _silence(samples: int) -> void:
	if samples > 0 and _play.can_push_buffer(samples):
		var none := PackedVector2Array()
		none.resize(samples)
		_play.push_buffer(none)


## No click where a sound starts out of nothing.
func _ease_in(sound: PackedVector2Array) -> void:
	for i in 48:
		sound[i] *= i / 48.0
