class_name Protocol
extends RefCounted
## Names for every kind of network message.

enum C { ## sent by players
	HELLO = 1,
	INPUT,
	DEPLOY, ## picked a class and pressed Deploy, and from which spawn (0: the server picks)
	CHOOSE_TEAM,
	RESPAWN,
	LET_IN, ## host only: open the router for a friend's address
	RESTART, ## host only: start a new match
	CLOSE_SERVER, ## host only
	LOOK, ## skin color, the number on the shirt, sights and guns
	CHOOSING, ## opened (1) or closed (0) the class screen; nobody respawns while it's open
	CHAT, ## wrote something, to everybody (0) or the own team (1)
	VOICE, ## 40 ms of talking, see VoiceCode
	VOICES, ## wants to hear others (1) or not (0)
	CARD, ## how the others can reach us directly, see Neighbors
	LINKS, ## how good our connection to everybody else is
	MOVE_READY, ## connected to the next host (1), or can't be the next host (0)
	GUESTS, ## to the next host's server, from their own game: who will come over
	BATON, ## the same: how the match stands
	VOTE, ## for the next map: which one on the list
	MARK, ## "look there", for the own squad
}

enum S { ## sent by the server
	WELCOME = 1,
	REJECT,
	ROSTER,
	MATCH,
	SNAPSHOT,
	DEATH,
	HIT,
	HURT,
	HEAL,
	BLAST, ## something went off, see Bang
	DOOR,
	DECOY, ## somebody sent out a copy of themselves
	DECOY_END,
	SLAM, ## Bob ran into someone
	PACK, ## a health pack is there or gone, and where
	HOST_INFO,
	BYE,
	PANE, ## a window got hit, or broke
	PANES, ## all windows that aren't like new, for someone who just joined or a new match
	SPECIAL, ## somebody used their ability
	DROP, ## a little first aid kit lies on the floor for a few seconds
	DROP_TAKEN,
	GRENADE, ## somebody threw one
	ASSIST, ## a teammate finished somebody you had just hurt
	CHAT,
	VOICE, ## somebody nearby is talking
	CARDS, ## how to reach everybody else directly
	HEIRS, ## who takes over if the host leaves, best first
	BATON, ## for those: how the match stands
	MOVE, ## see Move
	MINE, ## somebody put down a claymore
	MINE_NEWS, ## somebody walked in front of it (1), or it's gone without a bang (0)
	FIRE, ## the floor burns
	DAZE, ## a concussion grenade got you
	PROP, ## fences, lamps, crates and so on got hit, or broke
	PROPS, ## all of those that aren't like new, for someone who just joined or a new match
	VEHICLES, ## parked cars, the truck and the bus: what state each is in, see CarState
	PLACE, ## the very first message, before anybody says hello: which map this is. Later on: load this one, the next match is there
	MARK, ## somebody in our squad points at a spot
	BALLOT, ## after a match: the maps to vote on, and how many votes each one has
}

## A host says this to somebody who wants in at the wrong moment. The game looks again by itself then.
const MOVING := "The match is moving to another host. Try again soon."

## The match goes to another host: the number of the next one comes along.
enum Move {
	PREPARE, ## the host is leaving; get ready, but keep playing
	NOW, ## everybody goes over
	GONE, ## the host is gone without a warning
	ELSEWHERE, ## the others have gone on without this host; follow them with the game code
}

## What went off, in a BLAST message
enum Bang { CAR_BROKE, CAR, HELLFIRE, GRENADE, SHELL, CLAYMORE, CONCUSSION, PING, BOTTLE, VEHICLE }

## A parked car, the truck or the bus
enum CarState { WHOLE, SMOKING, BURNING, FLARING, WRECK }

enum Phase { PLAYING, ENDED }

# What other players are doing, in a snapshot
const F_ALIVE := 1
const F_GROUND := 2
const F_RELOAD := 4
const F_AIM := 8
const F_SPRINT := 16
const F_PROTECTED := 32
const F_PISTOL := 64
const F_CHARGE := 128
const F_CAR := 256 ## holding the controller, with the car's position added
const F_HELLFIRE := 512
const F_SLIDE := 1024
const F_MELEE := 2048
const F_CROUCH_SHIFT := 12 ## how far down they are, 0..15, in four bits
const F_CROUCH_BITS := 15
const F_HOLDING := 65536 ## a grenade in the hand, or a claymore in both
const F_BURNING := 131072
const F_MARKED := 262144 ## found by a ping grenade
const F_DAZED := 524288
const F_PULL_SHIFT := 20 ## how far that grenade is pulled back, 0..15, in four bits
const F_PULL_BITS := 15
const F_MORE_SHIFT := 16 ## these last ones travel in a byte of their own

# How somebody died
enum Kill { GUN, PISTOL, HEADSHOT, CAR, CHARGE, FALL, SWITCHED, HELLFIRE, GRENADE, LAUNCHER, FIRE, CLAYMORE, MELEE, VEHICLE }

# More about a death, for the logbook
const HOW_HEAD := 1
const HOW_PISTOL := 2 ## with the second weapon
const HOW_HELLFIRE := 4
const HOW_DECOY := 8 ## one of Tucker's copies did it
const HOW_LATE := 16 ## they did it to themselves, but somebody had hurt them just before
const HOW_GUN_SHIFT := 5 ## which of the class's guns, in two bits
const HOW_MELEE := 128 ## with the melee weapon. Up to 0.8.0 the bat was a second weapon

# Flags in a HIT message
const HIT_HEAD := 1
const HIT_KILL := 2
const HIT_BLOCKED := 4
const HIT_CAR := 8
const HIT_SPLASH := 16
const HIT_DECOY := 32 ## that kill was only a copy
const HIT_ARMOR := 64 ## most of it bounced off Bob while he was charging
const HIT_FIRE := 128

const NO_NUMBER := 255 ## nothing on the shirt
const CHAT_LENGTH := 120 ## longest message somebody can write

# States in a DOOR message
enum DoorState { CLOSED, OPEN, BROKEN }
