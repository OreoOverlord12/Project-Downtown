class_name ViewClock
extends RefCounted
## Decides which moment of the match to show for other players.
##
## Updates from the server never arrive perfectly evenly, least of all from the other side
## of the world. Showing other players a tiny moment in the past gives late updates time to
## arrive, so everyone moves smoothly. The delay adjusts itself to the connection.

const WINDOW := 100

var ready := false
var delay := 0.08 ## seconds of safety margin, for the network display
var jitter := 0.0

var _offsets := PackedFloat64Array()
var _next := 0
var _want := 0.0
var _shown := 0.0
var _last_update := 0.0


static func now() -> float:
	return Time.get_ticks_usec() / 1000000.0


func reset() -> void:
	ready = false
	_offsets.clear()
	_next = 0


func on_snapshot(tick: int) -> void:
	var offset := tick * GameConst.DT - now()
	if _offsets.size() < WINDOW:
		_offsets.append(offset)
	else:
		_offsets[_next] = offset
		_next = (_next + 1) % WINDOW
	var sorted := _offsets.duplicate()
	sorted.sort()
	var n := sorted.size()
	var fastest := sorted[n - 1]
	jitter = fastest - sorted[floori((n - 1) * 0.04)]
	var target := clampf(2.0 * GameConst.SNAPSHOT_EVERY * GameConst.DT + jitter + 0.004, 0.06, 0.3)
	# Grow quickly when the connection gets worse, shrink slowly when it gets better.
	delay = move_toward(delay, target, 0.004 if target > delay else 0.0006)
	_want = fastest - delay
	if not ready:
		ready = true
		delay = target
		_want = fastest - delay
		_shown = _want
		_last_update = now()


## The moment to show right now, in server ticks (with a fraction).
func view_tick() -> float:
	var t := now()
	var dt := t - _last_update
	_last_update = t
	var error := _want - _shown
	if absf(error) > 0.4:
		_shown = _want
	else:
		# Speed time up or down by at most 5%, which nobody can see.
		_shown += clampf(error * dt * 3.0, -0.05 * dt, 0.05 * dt)
	return (t + _shown) * GameConst.TICK_RATE
