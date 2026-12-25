class_name NoiseFilter
extends RefCounted
## Takes the noise of the room out of a microphone, and tells whether somebody is talking.
##
## Fans, hum and hiss go on all the time and speech doesn't, so for every pitch the quietest moment
## of the last two seconds is the noise. Whatever doesn't stand out from it gets turned down.
## Vowels repeat themselves 70 to 400 times a second, and clicks of a keyboard or a mouse don't:
## that's how speech is told apart from other sudden sounds.
##
## It works on pieces of 40 ms (VoiceCode.PIECE samples), and the result comes out 12 ms later.

const SIZE := 512 ## samples looked at together; has to be a power of two
const BINS := SIZE / 2 + 1
const HOP := VoiceCode.PIECE / 2 ## there are two looks per piece
const OVER := SIZE - HOP ## where two neighboring looks fade into each other
const QUIETEST := 0.05 ## how much of the noise stays; none at all sounds like a broken line
const WINDOW := 25 ## looks; the noise is the least of the last four windows
const TOO_LOW := 3 ## the lowest pitches, under about 80 Hz: rumble, never speech

var voiced := 0.0 ## how sure it is that the last piece has a vowel in it, 0 to 1
var _wave := PackedFloat32Array() ## how each look fades in and out
var _turns := PackedVector2Array()
var _order := PackedInt32Array()
var _x := PackedVector2Array()
var _old := PackedFloat32Array() ## the end of the last piece, which the next look needs again
var _tail := PackedFloat32Array() ## the fading end of the last look
var _smooth := PackedFloat32Array() ## per pitch: how loud lately
var _least := PackedFloat32Array() ## the quietest of that in this window
var _lows: Array[PackedFloat32Array] = [] ## and in the windows before
var _noise := PackedFloat32Array()
var _before := PackedFloat32Array() ## how loud the cleaned sound was the last time, for each pitch
var _looks := 0
var _slow := PackedFloat32Array() ## the last cleaned sound at a quarter of the speed, for finding vowels


func _init() -> void:
	_wave.resize(SIZE)
	for i in SIZE:
		var k := 1.0
		if i < OVER:
			k = (i + 0.5) / OVER
		elif i >= SIZE - OVER:
			k = (SIZE - i - 0.5) / OVER
		_wave[i] = sin(k * PI * 0.5)
	_turns.resize(SIZE >> 1)
	for i in SIZE >> 1:
		_turns[i] = Vector2.from_angle(-TAU * i / SIZE)
	_order.resize(SIZE)
	var bits := roundi(log(SIZE) / log(2.0))
	for i in SIZE:
		var r := 0
		for b in bits:
			r |= ((i >> b) & 1) << (bits - 1 - b)
		_order[i] = r
	_x.resize(SIZE)
	_old.resize(OVER)
	_tail.resize(OVER)
	for a: PackedFloat32Array in [_smooth, _least, _noise, _before]:
		a.resize(BINS)
	_least.fill(1e9)
	_slow.resize(PAST + VoiceCode.PIECE / DOWN)


## One piece in, one piece out.
func clean(piece: PackedFloat32Array) -> PackedFloat32Array:
	var all := _old + piece
	_old = piece.slice(VoiceCode.PIECE - OVER)
	# Two real sounds fit into one calculation: one goes in as the real part, one as the other.
	for i in SIZE:
		var w := _wave[i]
		_x[_order[i]] = Vector2(all[i] * w, all[i + HOP] * w)
	_transform()
	_shape()
	_transform()
	# Fade the looks into each other.
	var out := PackedFloat32Array()
	out.resize(VoiceCode.PIECE)
	for i in HOP:
		var w := _wave[i] / SIZE
		out[i] = _x[i].x * w
		out[i + HOP] = _x[i].y * w
	for i in OVER:
		var w := _wave[HOP + i] / SIZE
		out[i] += _tail[i]
		out[HOP + i] += _x[HOP + i].x * w
		_tail[i] = _x[HOP + i].y * w
	_find_vowel(out)
	return out


## The two sounds in _x, split into their pitches. Turns each pitch down by what's noise in it, and
## puts them back in the order and direction that makes the next _transform() undo the first one.
func _shape() -> void:
	var gains: Array[PackedFloat32Array] = []
	for look in 2:
		var gain := PackedFloat32Array()
		gain.resize(BINS)
		_looks += 1
		var settled := _looks > 4
		for k in BINS:
			var a := _x[k]
			var b := _x[(SIZE - k) & (SIZE - 1)]
			var re := a.x + b.x if look == 0 else a.y + b.y
			var im := a.y - b.y if look == 0 else b.x - a.x
			var power := (re * re + im * im) * 0.25 + 1e-9
			var s := _smooth[k] * 0.75 + power * 0.25 if settled else maxf(_smooth[k], power)
			_smooth[k] = s
			if s < _least[k]:
				_least[k] = s
			if not settled or s < _noise[k]:
				_noise[k] = s
			var noise := _noise[k] * 3.2 # the quietest moment is quieter than the usual noise
			var stands_out := 0.85 * _before[k] / noise + 0.15 * maxf(power / noise - 1.0, 0.0)
			var g := stands_out / (1.0 + stands_out)
			_before[k] = g * g * power
			gain[k] = maxf(g, QUIETEST) if k >= TOO_LOW else 0.02
		gains.append(gain)
		if _looks % WINDOW == 0:
			_lows.append(_least.duplicate())
			if _lows.size() > 4:
				_lows.pop_front()
			_least.fill(1e9)
			_noise = _lows[0].duplicate()
			for low: PackedFloat32Array in _lows:
				for k in BINS:
					if low[k] < _noise[k]:
						_noise[k] = low[k]
	# Back together: the inverse is the same calculation with everything mirrored.
	var done := PackedVector2Array()
	done.resize(SIZE)
	for k in BINS:
		var a := _x[k]
		var m := (SIZE - k) & (SIZE - 1)
		var b := _x[m]
		var one := Vector2(a.x + b.x, a.y - b.y) * 0.5 * gains[0][k]
		var two := Vector2(a.y + b.y, b.x - a.x) * 0.5 * gains[1][k]
		done[_order[m]] = Vector2(one.x - two.y, one.y + two.x)
		done[_order[k]] = Vector2(one.x + two.y, two.x - one.y)
	_x = done


## Fourier transform of _x, which has to be in the order of _order already.
func _transform() -> void:
	var half := 1
	while half < SIZE:
		var step := (SIZE >> 1) / half
		var whole := half << 1
		for k in half:
			var w := _turns[k * step]
			for i in range(k, SIZE, whole):
				var b := _x[i + half]
				var a := _x[i]
				var t := Vector2(w.x * b.x - w.y * b.y, w.x * b.y + w.y * b.x)
				_x[i] = a + t
				_x[i + half] = a - t
		half = whole


const DOWN := 4
const PAST := 60 ## samples at a quarter of the speed: the longest repeat to look for


## A vowel looks the same again a moment later. How much, at the best distance?
func _find_vowel(sound: PackedFloat32Array) -> void:
	var n := VoiceCode.PIECE / DOWN
	var s := _slow.slice(n)
	s.resize(PAST + n)
	for i in n:
		var j := i * DOWN
		s[PAST + i] = sound[j] + sound[j + 1] + sound[j + 2] + sound[j + 3]
	_slow = s
	var own := 1e-7
	for i in range(PAST, PAST + n):
		own += s[i] * s[i]
	var best := 0.0
	# 4000 samples a second: a distance of 10 is 400 Hz, one of 57 is 70 Hz.
	for far in range(10, 58):
		var both := 0.0
		var past := 1e-7
		for i in range(PAST, PAST + n, 2):
			var q := s[i - far]
			both += s[i] * q
			past += q * q
		if both > 0.0:
			best = maxf(best, both / sqrt(own * 0.5 * past))
	# A click is over at once, while a vowel stays about as loud for the whole piece.
	var parts: Array[float] = [0.0, 0.0, 0.0, 0.0]
	for i in n:
		parts[i * 4 / n] += s[PAST + i] * s[PAST + i]
	var even: float = parts.min() / (parts.max() + 1e-7)
	voiced = clampf(best, 0.0, 1.0) * smoothstep(0.02, 0.10, even)
