class_name VoiceMic
extends RefCounted
## Listens to the microphone and turns it into small pieces of speech. On the way everybody ends
## up about equally loud, and it notices whether somebody is really talking or it's just noise.

const GOAL := 0.14 ## how loud speech should come out (average, 1 = the most there is)
const MOST_GAIN := 14.0
const LEAST := 0.0022 ## quieter than this is never speech
const STAND_OUT := 2.6 ## speech is this much louder than the room
const START := 2 ## pieces in a row that have to be loud, so a click of the mouse isn't speech
const VOWEL := 0.60 ## with the noise filter, two of the last three pieces need a vowel this clear
const KEEP := 4 ## pieces from just before the speech that go out as well, so no word loses its start
const HOLD := 14 ## pieces that still count after it gets quiet, so words keep their endings
const WINDOW := 20 ## pieces; the noise of the room is the quietest moment of the last few windows
const MOST_WAITING := 0.24 ## seconds; after a hiccup, older sound than this is dropped

var level := 0.0 ## how loud it is right now, 0 to 1, for a meter
var speaking := false
var _open := false
var _rate := 0
var _block := 0 ## one piece, counted in the microphone's own samples
var _side := 0 ## what's needed before and after it to convert it cleanly
var _margin := 0 ## the same in finished samples
var _raw := PackedVector2Array()
var _noise := 0.01 ## how loud it is when nobody talks
var _lows: Array[float] = [0.02, 0.02, 0.02, 0.02] ## the quietest moment of each window, newest last
var _window := 0
var _voice := 0.05 ## how loud it is when somebody does
var _gain := 2.0
var _hold := 0
var _run := 0
var _filter := NoiseFilter.new()
var _flow := PackedFloat32Array() ## the finished sound; its end belongs to the next piece as well
var _vowels := 0 ## one bit for each of the last pieces
var _kept: Array[PackedByteArray] = [] ## what came just before the speech, so no word loses its start


static func names() -> PackedStringArray:
	return AudioServer.get_input_device_list()


## Starts listening. Returns false if there's no microphone, or the computer doesn't allow it.
func open() -> bool:
	if _open:
		return true
	var wanted := Settings.text("microphone")
	AudioServer.input_device = wanted if wanted in names() else "Default"
	if AudioServer.set_input_device_active(true) != OK:
		return false
	_rate = roundi(AudioServer.get_input_mix_rate())
	var parts := 100 if _rate % 100 == 0 else 50
	if _rate < 8000 or _rate % parts != 0:
		AudioServer.set_input_device_active(false)
		return false
	@warning_ignore("integer_division")
	_block = _rate / 25
	@warning_ignore("integer_division")
	_side = _rate / parts
	@warning_ignore("integer_division")
	_margin = VoiceCode.RATE / parts
	_open = true
	_raw.clear()
	_kept.clear()
	_hold = 0
	_run = 0
	_vowels = 0
	_filter = NoiseFilter.new()
	_flow.clear()
	_flow.resize(VoiceCode.LEAD * 2)
	speaking = false
	return true


func close() -> void:
	if _open:
		AudioServer.set_input_device_active(false)
	_open = false
	_raw.clear()
	_kept.clear()
	level = 0.0
	speaking = false


func is_open() -> bool:
	return _open


## Call every frame while the microphone is open. Returns the pieces that should go out now: all of
## them while "on", or, if "by_itself", just the parts where somebody speaks.
func listen(on: bool, by_itself := false) -> Array[PackedByteArray]:
	var out: Array[PackedByteArray] = []
	if not _open:
		return out
	var ready := AudioServer.get_input_frames_available()
	if ready > 0:
		_raw.append_array(AudioServer.get_input_frames(ready))
	var most := roundi(MOST_WAITING * _rate)
	if _raw.size() > most:
		_raw = _raw.slice(_raw.size() - most)
	var whole := _block + _side * 2
	while _raw.size() >= whole:
		var data := _make(_raw.slice(0, whole))
		_raw = _raw.slice(_block)
		if by_itself and not speaking:
			_kept.append(data)
			if _kept.size() > (KEEP if Settings.flag("noise_filter") else START):
				_kept.pop_front()
		elif by_itself or on:
			out.append_array(_kept)
			_kept.clear()
			out.append(data)
	return out


func _make(raw: PackedVector2Array) -> PackedByteArray:
	var x := convert_rate(raw, VoiceCode.PIECE + _margin * 2).slice(_margin, _margin + VoiceCode.PIECE)
	var filtered := Settings.flag("noise_filter")
	var room := 0.0
	if filtered:
		_measure_room(_loudness(x))
		room = _noise
		x = _filter.clean(x)
	_flow.append_array(x)
	# How loud is it?
	var loud := _loudness(x)
	if filtered:
		_notice_vowels(loud, room)
	else:
		_notice_loudness(loud)
	speaking = _hold > 0
	# Quiet microphones get louder, loud ones quieter, a little at a time and never too much.
	var goal := clampf(GOAL / maxf(_voice, 0.001), 0.5, MOST_GAIN)
	var gain := _gain
	_gain = lerpf(_gain, goal, 0.12)
	level = clampf(maxf(loud * _gain * 3.0, level - 0.12), 0.0, 1.0)
	var pcm := PackedByteArray()
	pcm.resize(VoiceCode.WHOLE * 2)
	var step := (_gain - gain) / VoiceCode.WHOLE
	for i in VoiceCode.WHOLE:
		var v := _flow[i] * gain
		gain += step
		# Sudden loud bits get pressed down gently instead of crackling.
		if v > 0.5:
			v = 0.95 - 0.45 * exp((0.5 - v) / 0.45)
		elif v < -0.5:
			v = 0.45 * exp((0.5 + v) / 0.45) - 0.95
		pcm.encode_s16(i * 2, int(v * 32767.0))
	_flow = _flow.slice(VoiceCode.PIECE)
	return VoiceCode.pack(pcm)


## With the noise filter: it's speech once there are vowels in it.
func _notice_vowels(loud: float, room: float) -> void:
	var clear := _filter.voiced > VOWEL and loud > maxf(LEAST * 0.6, room * 0.80)
	_vowels = (_vowels << 1 | int(clear)) & 7
	if _vowels in [3, 5, 6, 7] or (_hold > 0 and clear):
		_hold = HOLD
		_voice = lerpf(_voice, loud, 0.20 if loud > _voice else 0.03)
	elif _hold > 0:
		_hold -= 1


## Without it: whatever is louder than the room for a moment.
func _notice_loudness(loud: float) -> void:
	_measure_room(loud)
	_run = _run + 1 if loud > maxf(_noise * STAND_OUT, LEAST) else 0
	if _run >= START or (_run > 0 and _hold > 0):
		_hold = HOLD
		_voice = lerpf(_voice, loud, 0.20 if loud > _voice else 0.03)
	elif _hold > 0:
		_hold -= 1


static func _loudness(sound: PackedFloat32Array) -> float:
	var sum := 0.0
	for v in sound:
		sum += v * v
	return sqrt(sum / sound.size())


func _measure_room(loud: float) -> void:
	# People leave little gaps when they talk, so the quietest moment is the noise of the room.
	_lows[-1] = minf(_lows[-1], loud)
	_window += 1
	if _window >= WINDOW:
		_window = 0
		_lows.pop_front()
		_lows.append(loud)
	_noise = minf(_lows.min(), 0.05)


## Makes "count" samples in one channel out of a recording with any number of samples per second.
## Pictures get resized the same way, so Godot's own fast picture code does the work.
static func convert_rate(raw: PackedVector2Array, count: int) -> PackedFloat32Array:
	var strip := Image.create_from_data(raw.size(), 1, false, Image.FORMAT_RGF, raw.to_byte_array())
	if raw.size() != count:
		strip.resize(count, 1, Image.INTERPOLATE_LANCZOS)
	var both := strip.get_data().to_float32_array()
	var out := PackedFloat32Array()
	out.resize(count)
	for i in count:
		out[i] = (both[i * 2] + both[i * 2 + 1]) * 0.5
	return out
