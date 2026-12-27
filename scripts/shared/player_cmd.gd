class_name PlayerCmd
extends RefCounted
## One tick (1/60 s) of one player's input. Values are stored exactly as they travel
## over the network, so the player's own game and the server compute identical results.

const JUMP := 1
const FIRE := 2
const AIM := 4
const ABILITY := 8
const RELOAD := 16
const SPRINT := 32
const CROUCH := 64
const SLOT_LOW := 128 ## these two together: what the player wants in their hands, see want()
const GRENADE := 256 ## the quick throw
const SLOT_HIGH := 512
const SLOTS := SLOT_LOW | SLOT_HIGH
const ALL := 1023

const BYTES := 12

var seq := 0
var move_x := 0 ## -127 (left) .. 127 (right)
var move_y := 0 ## -127 (back) .. 127 (forward)
var buttons := 0
var yaw_q := 0 ## 0..65535 for a full turn
var pitch_q := 0 ## -32767..32767 for straight down..up
var view_q := 0 ## which moment of the match was on screen, in 1/16 ticks


func set_look(yaw: float, pitch: float) -> void:
	yaw_q = roundi(fposmod(yaw, TAU) / TAU * 65536.0) & 0xFFFF
	pitch_q = clampi(roundi(pitch / (PI * 0.5) * 32767.0), -32767, 32767)


func yaw() -> float:
	return yaw_q * TAU / 65536.0


func pitch() -> float:
	return pitch_q * (PI * 0.5) / 32767.0


## One of GameConst.Slot.
func want() -> int:
	return wanted(buttons)


static func wanted(p_buttons: int) -> int:
	return (1 if p_buttons & SLOT_LOW else 0) | (2 if p_buttons & SLOT_HIGH else 0)


## The buttons that ask for this slot.
static func slot(which: int) -> int:
	return (SLOT_LOW if which & 1 else 0) | (SLOT_HIGH if which & 2 else 0)


func set_view_tick(t: float) -> void:
	view_q = maxi(0, roundi(t * 16.0))


func view_tick() -> float:
	return view_q / 16.0


func aim_dir() -> Vector3:
	return dir_from_angles(yaw(), pitch())


static func dir_from_angles(p_yaw: float, p_pitch: float) -> Vector3:
	var cp := cos(p_pitch)
	return Vector3(-sin(p_yaw) * cp, sin(p_pitch), -cos(p_yaw) * cp)


func write(b: StreamPeerBuffer) -> void:
	b.put_8(move_x)
	b.put_8(move_y)
	b.put_u16(buttons)
	b.put_u16(yaw_q)
	b.put_16(pitch_q)
	b.put_u32(view_q)


func read(b: StreamPeerBuffer) -> void:
	move_x = maxi(-127, b.get_8())
	move_y = maxi(-127, b.get_8())
	buttons = b.get_u16() & ALL
	yaw_q = b.get_u16()
	pitch_q = maxi(-32767, b.get_16())
	view_q = b.get_u32()


func copy_from(o: PlayerCmd) -> void:
	seq = o.seq
	move_x = o.move_x
	move_y = o.move_y
	buttons = o.buttons
	yaw_q = o.yaw_q
	pitch_q = o.pitch_q
	view_q = o.view_q
