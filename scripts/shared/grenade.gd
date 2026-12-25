class_name Grenade
extends RefCounted
## A grenade on its way. Where it goes only depends on how it was thrown, so the server just has
## to tell everybody that it was thrown and when it blows up. Each game works out the rest itself.

const RADIUS := 0.06
const GRAVITY := 17.0
const LOB := 2.6 ## thrown a little higher than where you look
const CARRY := 0.6 ## how much of your own speed goes into the throw

var id := 0 ## given by the server, 0 while only we know about it
var owner := 0
var team := 0
var seq := 0 ## which of the owner's inputs threw it
var thrown_at := 0 ## server tick
var pos := Vector3.ZERO
var before := Vector3.ZERO ## one tick earlier, to draw it in between
var vel := Vector3.ZERO
var age := 0
var fuse := 150
var resting := false
var bump := 0.0 ## how hard it hit something this tick, for the sound


## Leaves the hand of somebody who looks where "c" says.
static func throw(s: PlayerState, c: PlayerCmd, g: GrenadeDef, w: SimWorld, tick: float) -> Grenade:
	var n := Grenade.new()
	var eye := s.eye()
	var dir := c.aim_dir()
	var start := eye + dir * 0.45 + Vector3(-cos(c.yaw()), 0.0, sin(c.yaw())) * 0.12
	if w.ray_sight(eye, start + (start - eye).normalized() * 0.12, tick):
		start = eye + (w.ray_pos - eye) * 0.5
	n.pos = start
	n.before = start
	n.vel = dir * g.throw_speed + Vector3(0.0, LOB, 0.0) + Vector3(s.vel.x, 0.0, s.vel.z) * CARRY
	n.fuse = g.fuse_ticks()
	return n


func is_over() -> bool:
	return age >= fuse


## One tick further. Windows don't stop it: the server breaks them as it flies through.
func step(w: SimWorld, tick: float) -> void:
	before = pos
	bump = 0.0
	age += 1
	if resting:
		return
	vel.y -= GRAVITY * GameConst.DT
	var time := GameConst.DT
	for i in 3:
		var motion := vel * time
		var length := motion.length()
		if length < 0.00001:
			break
		var dir := motion / length
		if not w.ray_sight(pos, pos + dir * (length + RADIUS), tick):
			pos += motion
			break
		var n := w.ray_normal
		var into := -vel.dot(n)
		if into <= 0.0:
			pos += motion
			break
		var reach := maxf(pos.distance_to(w.ray_pos) - RADIUS, 0.0)
		time *= 1.0 - clampf(reach / length, 0.0, 1.0)
		pos = w.ray_pos + n * RADIUS
		bump = maxf(bump, into)
		vel = (vel + n * into) * 0.72 + n * into * 0.36
		if n.y > 0.7 and vel.length_squared() < 1.2:
			resting = true
			vel = Vector3.ZERO
			return
