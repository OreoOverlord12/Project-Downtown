class_name GameConst
extends RefCounted
## Numbers shared by the server and every player's game.
## Anything in here must be the same on both sides, so change it and re-export for everyone.

## Bump this whenever the network messages change, so old and new versions refuse to mix.
const PROTOCOL_VERSION := 27
## What the game tells others. A beta and a normal version never play together, even if nothing about
## the messages has changed.
static var NET_VERSION := PROTOCOL_VERSION + (30000 if About.is_beta() else 0)
const LOOKS := 6 ## skin colors

## What somebody can have in their hands, with the keys 1 to 4.
enum Slot { MAIN, SECOND, MELEE, GRENADE }

const TICK_RATE := 60
const DT := 1.0 / 60.0

## The server sends a world update every this many ticks (2 = 30 per second).
const SNAPSHOT_EVERY := 2

const DEFAULT_PORT := 24777
const LAN_PORT := 24778
const MAX_HUMANS := 32
const MAX_TEAM := 16 ## on the biggest map, see MapList

## Each input packet repeats this many recent inputs, so lost packets don't lose inputs.
const CMD_REDUNDANCY := 10

## How far back in time the server will rewind players when checking a shot (36 ticks = 0.6 s).
## This is what lets a player with 250+ ms ping hit what they see on screen.
const MAX_REWIND_TICKS := 36

# --- Player body used for movement (the same for every class, like most class shooters) ---
const HULL_RADIUS := 0.38
const HULL_HEIGHT := 1.8
const HULL_CROUCHED := 1.2
const EYE_HEIGHT := 1.62
const EYE_CROUCHED := 1.02
const CROUCH_TICKS := 10 ## how long it takes to get all the way down

# --- Movement feel ---
const GRAVITY := 19.0
const JUMP_SPEED := 6.6
const GROUND_ACCEL := 10.0
const GROUND_FRICTION := 9.0
const STOP_SPEED := 2.0
const AIR_ACCEL := 2.2
const MAX_FALL_SPEED := 40.0
const STEP_HEIGHT := 0.45
## Steepest walkable slope. 0.60 is about 53 degrees.
const MIN_GROUND_Y := 0.60
const COYOTE_TICKS := 6
const JUMP_BUFFER_TICKS := 8
const CROUCH_SPEED := 0.52 ## fraction of walking speed

# --- Sliding: crouching while sprinting ---
const SLIDE_TICKS := 60 ## how long a slide lasts
const SLIDE_BOOST := 1.18 ## how fast it starts, as a fraction of sprinting speed
const SLIDE_PAUSE := 45 ## ticks after it until the next one
const SLIDE_LEAST := 14 ## ticks; letting go of crouch ends it early, but not earlier than this
const TAPER_TICKS := 26 ## after letting go of sprint, the speed fades this long
const SLIDE_WINDOW := 60 ## and this long a slide can still begin
const SLIDE_WINDOW_STILL := 30 ## the same for somebody who has already stopped
const SLIDE_STEER := 0.012 ## how far it can be steered per tick, in radians (about 40 degrees a second)

# --- Water: a map can have one level of it, see GameMap.water, and pools that stand higher ---
const WADE_FROM := 0.25 ## meters of water that nobody cares about
const WADE_SPEED := 0.55 ## what's left of the speed right before the feet lose the ground
const FLOAT := 1.30 ## how deep the feet hang while swimming: the eyes are 32 cm above the water then
const SWIM_SPEED := 0.55 ## as a fraction of walking speed
const WET := 0.45 ## deep enough to put out flames, to drown a toy car, and too deep to crouch
const WATER_DRAG := 34.0 ## how quickly it stops somebody who falls into it, or jumps out of it
const CLIMB_OUT := 0.60 ## this far above the water people still pull themselves up, onto the edge of a pool for example

# --- Trampolines ---
const BOUNCE_KEEPS := 0.72 ## what is left of the speed with every bounce
const BOUNCE_JUMP := 3.6 ## what holding jump adds to it
const BOUNCE_MOST := 10.6 ## 3 m above the mat
const BOUNCE_LEAST := 2.4 ## slower than this, people come to rest

# --- Accuracy (multiplied with each gun's own spread) ---
const SPREAD_SPRINT := 2.0
const SPREAD_AIR := 1.8
const SPREAD_MOVE := 1.2
const SPREAD_CROUCH := 0.62

# --- Collision layers ---
const LAYER_WORLD := 1
## Doors: they stop bullets and sight, but people push straight through them.
const LAYER_DOOR := 2
## Invisible edges of the map: they stop players but not bullets.
const LAYER_CLIP := 4
## Keeps the other team out of each team's house. First: stops red. Second: stops blue.
const LAYER_NO_TEAM: Array[int] = [8, 16]
## Window glass: stops people and bullets until it breaks, but not sight.
const LAYER_GLASS := 32
## Glass doors: the same, but people push through them like through any other door.
const LAYER_GLASS_DOOR := 64
## Not a hit box at all: the inside of a bush. It only slows RC cars down.
const LAYER_BUSH := 128
## Breakable things that Bob runs right through. The heavier ones are in LAYER_WORLD.
const LAYER_LIGHT := 256
## Things that broke a moment ago. For somebody with a slow connection they're still standing.
const LAYER_GONE := 512
## Walls, floors, houses: whatever never breaks is in here as well, on top of LAYER_WORLD.
const LAYER_FIXED := 1024
## Parts of breakable things that only bullets and bats can hit: the head of a streetlight, the face of a
## sign, the back of a chair. Nobody bumps into them, and they don't hide anybody.
const LAYER_PART := 2048
## Like LAYER_CLIP, but it belongs to something that Bob runs right through, like the room below a table.
const LAYER_CLIP_LIGHT := 4096
## Chain-link: sight goes through and most of a bullet too, but nothing that is thrown.
const LAYER_MESH := 8192
const LAYER_SOLID := LAYER_WORLD | LAYER_LIGHT

# --- Match ---
const RESPAWN_TICKS := 240
## Dying doesn't reset a special: what's left of its cooldown goes on in the next life, minus this.
const DEATH_DISCOUNT := 300
const KILL_HASTE := 3 * TICK_RATE ## every kill takes this many ticks off what is left until your special
const SPAWN_PROTECT_TICKS := 120
const MATCH_END_TICKS := 720
const VOTE_TICKS := 900 ## the same when there's a vote on the next map
const VOTE_CHOICES := 4 ## maps to choose from, at most
const SPAWN_RADAR := 0.10 ## enemies this close to a spawn show on the maps of that team, as a part of the map's width
const MARK_SECONDS := 10.0 ## how long a squad mark stays
const SQUAD_SIZE := 8 ## friends who play together: a whole team on the smallest map
const HEALTH_PACK_TICKS := 3600 ## until a health pack is back, in another room
const DROP_HEAL := 35 ## the little first aid kit that somebody leaves behind when they get killed
const DROP_TICKS := 300 ## how long it lies there
const VOICE_REACH := 100.0 ## meters; who is further away doesn't get to hear you
const MOST_VOICES := 5 ## how many people somebody can hear at once: the closest ones
const ASSIST_TICKS := 600 ## hurting somebody this long before a teammate gets them is an assist
const DOOR_STAY_OPEN_TICKS := 150
const DOOR_REPAIR_TICKS := 2700
const DOOR_SWING_TICKS := 16

# --- Teams ---
const TEAM_RED := 0
const TEAM_BLUE := 1
## Everybody sees their own team in blue and the other one in red, whichever team that is for
## the server. This is the team of whoever is looking at this screen.
static var my_side := TEAM_BLUE
const TEAM_COLORS: Array[Color] = [Color(0.86, 0.27, 0.22), Color(0.20, 0.47, 0.90)] ## in menus
const CLOTH_COLORS: Array[Color] = [Color(0.72, 0.17, 0.14), Color(0.14, 0.35, 0.70)] ## on clothes and guns


## The team shown in red (0) or blue (1) on this screen. Works both ways around.
static func on_screen(team: int) -> int:
	return TEAM_BLUE if team == my_side else TEAM_RED


static func team_color(team: int) -> Color:
	return TEAM_COLORS[on_screen(team)]


static func cloth_color(team: int) -> Color:
	return CLOTH_COLORS[on_screen(team)]


# --- Network channels ---
const CH_CONTROL := 0
const CH_EVENTS := 1
const CH_SNAPSHOT := 2
const CH_INPUT := 3
const CH_VOICE := 4
const CHANNELS := 5

const CITY := "res://maps/city.tscn"


static func other_team(team: int) -> int:
	return 1 - team


static func class_paths() -> Array[String]:
	return [
		"res://classes/jim.tres",
		"res://classes/bob.tres",
		"res://classes/tucker.tres",
		"res://classes/james.tres",
		"res://classes/carl.tres",
	]


## How far down someone is, from 0 (standing) to 1 (fully crouched), eased.
static func crouch_amount(ticks: int) -> float:
	return smoothstep(0.0, 1.0, float(ticks) / CROUCH_TICKS)


static func eye_height(crouch_ticks: int) -> float:
	return lerpf(EYE_HEIGHT, EYE_CROUCHED, crouch_amount(crouch_ticks))
