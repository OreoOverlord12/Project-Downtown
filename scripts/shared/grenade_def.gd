class_name GrenadeDef
extends Resource
## Something to throw or to put down: the grenades to choose from, Carl's Molotov, and the round
## his launcher shoots. Open the files in "weapons" in Godot and change the numbers in the
## Inspector. The host's numbers are sent to everyone who joins.

enum Kind {
	NORMAL,
	CLAYMORE, ## a mine: gets put on the floor or a wall, and goes off when an enemy walks in front of it
	CONCUSSION, ## blurs the sight of everybody near it
	PING, ## shows where enemies are
	MOLOTOV, ## sets the floor on fire where it lands
	SHELL, ## goes off when it hits something
	IMPACT, ## a grenade that goes off the moment it touches something
}

@export var display_name := "Grenade"
## A few words for the Weapons page.
@export_multiline var text := ""
@export var kind := Kind.NORMAL
## Which model to use, like "grenade". The models are in the "models" folder.
@export var model := "grenade"

@export_group("Carrying")
## How many you have after every spawn, and at most.
@export_range(0, 9, 1) var count := 1
## Seconds after using one until you get it back.
@export_range(0.0, 240.0, 0.5) var again := 15.0

@export_group("Flying")
## Seconds from the throw to the bang. Claymore: goes off by itself after this long.
@export_range(0.5, 60.0, 0.1) var fuse := 1.5
## How hard it's thrown, in meters per second.
@export_range(5.0, 90.0, 0.25) var throw_speed := 20.25
## Held in the hand, with the key for it: how hard a click throws it, and how hard it flies when it was
## pulled back all the way. In between, the longer the harder.
@export_range(1.0, 90.0, 0.05) var lob_speed := 8.0
@export_range(1.0, 90.0, 0.05) var full_speed := 25.3
## How fast it drops. 17 for things thrown by hand.
@export_range(0.0, 60.0, 0.5) var gravity := 17.0

@export_group("Bang")
## Damage right next to the bang. At the edge of the blast it's 30% of this. Your own does half
## as much to you, and none to your team. Fire: damage per second while standing in it.
@export_range(0.0, 500.0, 1.0) var damage := 175.0
## Blast radius in meters. Fire: how far it spreads. Ping: how far it finds enemies, even behind walls.
@export_range(0.5, 40.0, 0.1) var radius := 5.0
## How hard people get thrown around.
@export_range(0.0, 20.0, 0.1) var push := 8.0
## Seconds that it lasts: the blur, the markers above heads, or the fire.
@export_range(0.0, 60.0, 0.1) var lasts := 0.0
## Claymore: how far in front of it somebody sets it off, in meters.
@export_range(0.0, 20.0, 0.1) var reach := 0.0
## Fire: how many seconds people keep burning after they get out of it, and the damage per second.
@export_range(0.0, 20.0, 0.1) var burn_time := 0.0
@export_range(0.0, 200.0, 1.0) var burn_damage := 0.0


func fuse_ticks() -> int:
	return maxi(1, roundi(fuse * GameConst.TICK_RATE))


func again_ticks() -> int:
	return roundi(again * GameConst.TICK_RATE)


func lasts_ticks() -> int:
	return roundi(lasts * GameConst.TICK_RATE)


## "pulled" is how far it was pulled back, from 0 to 1.
func speed_at(pulled: float) -> float:
	return lerpf(lob_speed, full_speed, clampf(pulled, 0.0, 1.0))


## Pulled back this many ticks, it flies as hard as the quick throw.
func quick_pull() -> int:
	return clampi(roundi((throw_speed - lob_speed) / maxf(full_speed - lob_speed, 0.01) * Loadout.PULL_TICKS), 1, Loadout.PULL_TICKS)


## Does it go off when it touches something? The others bounce.
func bursts() -> bool:
	return kind == Kind.MOLOTOV or kind == Kind.SHELL or kind == Kind.IMPACT
