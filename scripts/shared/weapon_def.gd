class_name WeaponDef
extends Resource
## One gun. Open weapons/rifle.tres (and the others) in Godot and change the numbers in the
## Inspector. The host's numbers are sent to everyone who joins.

enum Kind {
	BULLETS,
	SWING, ## fists and what you hit people with: hits what's right in front, needs no bullets
	LAUNCH, ## Carl's launcher: shoots a round that flies in an arc, see "shell"
}

@export var display_name := "Gun"
## What it is, in a few words: "Medium SMG". Shows below the name.
@export var type_name := ""
@export var kind := Kind.BULLETS

@export_group("Damage")
## Damage per bullet or pellet, up close.
@export_range(0.0, 500.0, 0.1) var damage := 38.0
## Damage is multiplied by this on a head shot. 1 means heads take normal damage.
@export_range(1.0, 5.0, 0.05) var headshot_multiplier := 2.0
@export_range(1, 40, 1) var pellets := 1
## Bullets stop here (meters). Longer than anything you can see on the map. For something that
## swings: how far it reaches.
@export_range(1.0, 300.0, 0.1) var max_range := 140.0
## Damage drops with distance: nothing is lost up to the first number of meters...
@export_range(0.0, 300.0, 1.0) var falloff_from := 55.0
## ...and from the second one on, this much of it is gone. 0.15 means 15% less. 0 means none.
@export_range(1.0, 300.0, 1.0) var falloff_full := 100.0
@export_range(0.0, 1.0, 0.01) var falloff := 0.0
## How strong James's Hellfire makes the bullets of this gun. 1 = all of the damage written in his file.
@export_range(0.0, 1.0, 0.01) var hellfire := 1.0
## Launcher only: what it shoots.
@export var shell: GrenadeDef
## How many shots break a window.
@export_range(1, 30, 1) var window_shots := 3
## How well bullets get through thin things, like fences and doors. Every thing takes some of it, and
## the damage goes down along with it: see Breakable. 0 means nothing gets through.
@export_range(0.0, 10.0, 0.05) var pierce := 1.0
## How many shots set off Jim's RC car.
@export_range(1, 30, 1) var car_shots := 1

@export_group("Firing")
## On: hold to keep shooting. Off: one shot per click.
@export var automatic := true
## Seconds between shots.
@export_range(0.03, 5.0, 0.01) var fire_interval := 0.1
## Swinging only: seconds from the click until it lands. 0 means at once.
@export_range(0.0, 2.0, 0.01) var swing_time := 0.0
## Swinging only: how much harder it is on doors, fences and furniture than on people.
@export_range(0.1, 10.0, 0.1) var against_things := 1.0
## Swinging only: how far to both sides it hits, in radians. 0.5 is about 30 degrees.
@export_range(0.0, 1.2, 0.05) var swing_width := 0.5
@export_range(1, 200, 1) var magazine := 30
## Seconds to change the magazine. For guns that load one shell at a time: seconds per shell.
@export_range(0.1, 10.0, 0.05) var reload_time := 1.8
## Puts in one shell after another, only as many as are missing. Shooting stops it early.
@export var one_at_a_time := false
## For those guns: seconds to open the gun before the first shell, and to close it again.
@export_range(0.0, 2.0, 0.01) var open_time := 0.22
@export_range(0.0, 2.0, 0.01) var close_time := 0.16
## Gets pumped at the end if it was completely empty.
@export var pumped := false
## For the other guns: every round that is still in it saves this many seconds.
@export_range(0.0, 2.0, 0.05) var round_saves := 0.0
## Seconds to pull the gun out after switching to it.
@export_range(0.05, 3.0, 0.05) var draw_time := 0.45

@export_group("Accuracy")
## How far shots can stray when shooting from the hip, in degrees.
@export_range(0.0, 15.0, 0.005) var hip_spread := 2.0
## The same while aiming down the sights.
@export_range(0.0, 15.0, 0.005) var aim_spread := 0.3
## Shotguns: how far apart the pellets fly, in degrees from the middle. That's up to the barrel, so it's always the same. The two
## numbers above, and moving, jumping or crouching, only change where that middle goes.
@export_range(0.0, 15.0, 0.005) var pattern := 0.0
## Extra spread added by every shot, which fades when you stop shooting.
@export_range(0.0, 3.0, 0.01) var bloom := 0.12
@export_range(0.0, 10.0, 0.1) var bloom_limit := 1.2

@export_group("Aiming")
## Seconds to bring the sights up.
@export_range(0.05, 1.5, 0.01) var aim_time := 0.2
## Field of view while aiming. Smaller zooms in more.
@export_range(10.0, 110.0, 1.0) var aim_fov := 70.0
## Walking speed while aiming, as a fraction of normal.
@export_range(0.1, 1.0, 0.05) var aim_speed := 0.6
## Shows a full scope picture instead of the gun's own sights.
@export var scope := false

@export_group("Recoil")
## Degrees the aim climbs with every shot. It stays up while you keep shooting and settles
## when you let go.
@export_range(0.0, 10.0, 0.01) var kick_up := 0.4
## How much the aim drifts left and right during a long burst.
@export_range(0.0, 10.0, 0.01) var kick_side := 0.15

@export_group("Carrying")
## How fast you move with it in your hands, times the class's own speed. Light things are faster.
@export_range(0.9, 1.1, 0.01) var move_speed := 1.0

@export_group("Looks")
## Which model and sound to use, like "rifle". The models are in the "models" folder.
@export var model := "rifle"


## How much of the damage is left this many meters away, from 0 to 1.
func strength_at(meters: float) -> float:
	return 1.0 - falloff * clampf((meters - falloff_from) / maxf(falloff_full - falloff_from, 0.01), 0.0, 1.0)


## How long until the next shot, after "before" others from the same magazine. The game counts in
## 60ths of a second, so a gun whose speed falls in between takes turns: 3, 3, 4, 3, 3...
func fire_ticks(before := 0) -> int:
	var each := fire_interval * GameConst.TICK_RATE
	return maxi(1, roundi((before + 1) * each) - roundi(before * each))


func swing_ticks() -> int:
	return roundi(swing_time * GameConst.TICK_RATE)


func reload_ticks() -> int:
	return maxi(1, roundi(reload_time * GameConst.TICK_RATE))


## A whole reload with this many rounds still in the gun. Not for loading one at a time.
func whole_ticks(loaded: int) -> int:
	return maxi(1, roundi((reload_time - round_saves * loaded) * GameConst.TICK_RATE))


## Loading shells one at a time starts with tipping the gun over, and ends with bringing it
## back up, or with a pump if it was completely empty.
func tip_ticks() -> int:
	return roundi(open_time * GameConst.TICK_RATE)


func close_ticks(pump: bool) -> int:
	return roundi((0.42 if pump else close_time) * GameConst.TICK_RATE)


func draw_ticks() -> int:
	return maxi(1, roundi(draw_time * GameConst.TICK_RATE))


func aim_ticks() -> int:
	return clampi(roundi(aim_time * GameConst.TICK_RATE), 1, 250)

