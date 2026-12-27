class_name MatchTally
extends RefCounted
## Follows one match for the pay: what the host says about our own kills, assists, damage and time. When
## it's over, or when we leave, Progress pays for it.
##
## The host's numbers count, not what we see on our own screen. They come with every list of players, so
## when the match ends, or the connection does, we always have them already.

enum End {
	OVER, ## it was decided while we were there
	LEFT, ## we didn't want to stay: pays for kills, assists and damage
	CUT_OFF, ## the host vanished, or started again: that also pays for the time
}

const NOTE_EVERY := 20000 ## milliseconds between two notes for the case that the game goes down

var key := "" ## the same for everybody in this match, and after it moved to another host
var endless := false
var report: Progress.Report ## what it paid

var _facts := MatchPay.Facts.new() ## what the host said last
var _before := MatchPay.Facts.new() ## from an earlier visit that the host doesn't remember
var _combat: Dictionary[String, float] = {} ## character -> what its kills, assists and damage are worth
var _seconds: Dictionary[String, float] = {}
var _in_team: Array[float] = [0.0, 0.0]
var _noted_at := 0
var _paid_blocks := 0


func _init(p_key: String, p_endless: bool) -> void:
	key = p_key
	endless = p_endless
	_noted_at = Time.get_ticks_msec()


## The latest list of players. "body" is the character we play.
func saw(kills: int, assists: int, damage: int, played: int, team: int, body: String) -> void:
	if kills == 0 and assists == 0 and damage == 0 and played == 0 and _facts.played > 0.0:
		_before = total() # back in the same match as somebody new
		_facts = MatchPay.Facts.new()
	var worth := (kills - _facts.kills) * Catalog.PAY_KILL + (assists - _facts.assists) * Catalog.PAY_ASSIST + (damage - _facts.damage) / float(Catalog.DAMAGE_FOR_ONE)
	var time := played - _facts.played
	_combat[body] = _combat.get(body, 0.0) + maxf(worth, 0.0)
	_seconds[body] = _seconds.get(body, 0.0) + maxf(time, 0.0)
	_in_team[team & 1] += maxf(time, 0.0)
	_facts.kills = kills
	_facts.assists = assists
	_facts.damage = damage
	_facts.played = played
	if report == null and time > 0.0 and Time.get_ticks_msec() - _noted_at > NOTE_EVERY:
		_noted_at = Time.get_ticks_msec()
		Progress.note_open_match(key, total(), shares())


## Everything we did in this match so far.
func total() -> MatchPay.Facts:
	var f := _facts.copy()
	f.kills += _before.kills
	f.assists += _before.assists
	f.damage += _before.damage
	f.played += _before.played
	f.endless = endless
	return f


## "winner" is the team, or -1 for a tie.
func settle(how: End, winner := -1) -> Progress.Report:
	var f := total()
	f.finished = how == End.OVER and not endless
	f.cut_off = how == End.CUT_OFF and not endless
	# Changing over to the winners at the last moment doesn't make anybody one of them.
	f.won = f.finished and winner >= 0 and _in_team[winner] >= _in_team[1 - winner] and _in_team[winner] > 0.0
	report = Progress.settle(key, f, shares(f))
	Progress.close_open_match()
	return report


## In a match without a limit every few minutes count as one match. True when it's time again.
func block_is_full() -> bool:
	if not endless or MatchPay.matches_in(total()) <= _paid_blocks:
		return false
	_paid_blocks = MatchPay.matches_in(total())
	return true


## character -> [what it earned, seconds]
func shares(f := total()) -> Dictionary:
	var pay := MatchPay.work_out(f)
	var all := 0.0
	for body in _seconds:
		all += _seconds[body]
	var out := {}
	for body in _seconds:
		out[body] = [_combat[body] + (pay.finished + pay.win) * (_seconds[body] / all if all > 0.0 else 0.0), _seconds[body]]
	return out
