class_name SimEvents
extends RefCounted
## Things that happened during one simulated tick of one player. The server turns these
## into damage; the player's own game turns them into sounds and flashes.

var jumped := false
var landed := 0.0 ## fall speed, 0 if we didn't land
var slid := false ## a slide began

var fired := false
var spread := 0.0 ## of that shot, in degrees
var dry_fire := false
var reload_started := false
var reload_finished := false
var shell_in := false ## one more shell went into Bob's shotgun
var pumped := false
var switched := false

var throw_started := false
var thrown := false ## the grenade leaves the hand
var no_grenade := false

var ability_denied := false
var charge_started := false
var charge_ended := false
var charge_crashed := false
var decoy := false
var hellfire := false
var car_started := false
var car_boom := false
var car_bump := 0.0


func clear() -> void:
	jumped = false
	landed = 0.0
	slid = false
	fired = false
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
	ability_denied = false
	charge_started = false
	charge_ended = false
	charge_crashed = false
	decoy = false
	hellfire = false
	car_started = false
	car_boom = false
	car_bump = 0.0
