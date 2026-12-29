class_name SimEvents
extends RefCounted
## Things that happened during one simulated tick of one player. The server turns these
## into damage; the player's own game turns them into sounds and flashes.

var jumped := false
var landed := 0.0 ## fall speed, 0 if we didn't land
var slid := false ## a slide began
var bounced := 0.0 ## off a trampoline, this fast upwards

var fired := false ## a shot, or a swing began
var struck := false ## that swing lands now
var spread := 0.0 ## of that shot, in degrees
var dry_fire := false
var reload_started := false
var reload_finished := false
var shell_in := false ## one more shell went into Bob's shotgun
var pumped := false
var switched := false

var throw_started := false
var thrown := false ## the grenade, or Carl's Molotov, leaves the hand
var no_grenade := false
var grenade_back := false ## there is a new one
var pull_started := false ## the hand with the grenade goes back
var pull_ended := false ## and comes forward again without a throw
var mine_placed := false
var mine_at := Transform3D.IDENTITY ## where it stands: looks along -z
var no_spot := false ## it can't stand there

var ability_denied := false
var charge_started := false
var charge_ended := false
var charge_crashed := false
var refilled := false ## the dash put a shell into the empty shotgun
var decoy := false
var hellfire := false
var car_started := false
var car_boom := false
var car_bump := 0.0
var car_drowned := false ## it drove into deep water
var car_at := Vector3.ZERO ## there


func clear() -> void:
	jumped = false
	landed = 0.0
	slid = false
	bounced = 0.0
	fired = false
	struck = false
	spread = 0.0
	dry_fire = false
	reload_started = false
	reload_finished = false
	shell_in = false
	pumped = false
	switched = false
	throw_started = false
	thrown = false
	no_grenade = false
	grenade_back = false
	pull_started = false
	pull_ended = false
	mine_placed = false
	no_spot = false
	ability_denied = false
	charge_started = false
	charge_ended = false
	charge_crashed = false
	refilled = false
	decoy = false
	hellfire = false
	car_started = false
	car_boom = false
	car_bump = 0.0
	car_drowned = false
