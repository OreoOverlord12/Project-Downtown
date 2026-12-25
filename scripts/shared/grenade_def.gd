class_name GrenadeDef
extends Resource
## The grenade everybody carries. Open weapons/grenade.tres in Godot and change the numbers in
## the Inspector. The host's numbers are sent to everyone who joins.

## How many you get every time you spawn.
@export_range(0, 9, 1) var count := 1
## Seconds from the throw to the bang.
@export_range(0.5, 10.0, 0.1) var fuse := 2.5
## How hard it's thrown, in meters per second.
@export_range(5.0, 40.0, 0.5) var throw_speed := 17.0
## Damage right next to the bang. At the edge of the blast it's 30% of this. Your own does half
## as much to you, and none to your team.
@export_range(0.0, 500.0, 1.0) var damage := 175.0
## Blast radius in meters.
@export_range(0.5, 15.0, 0.1) var radius := 5.0
## How hard people get thrown around.
@export_range(0.0, 20.0, 0.1) var push := 8.0


func fuse_ticks() -> int:
	return maxi(1, roundi(fuse * GameConst.TICK_RATE))
