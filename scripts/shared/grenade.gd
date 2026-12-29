class_name Grenade
extends RefCounted
## Something thrown or shot that flies in an arc: grenades, Carl's Molotov, the round of his
## launcher. Where it goes only depends on how it was thrown, so the server just has to tell
## everybody that it was thrown and when it blows up. Each game works out the rest itself.

const RADIUS := 0.06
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
var kind := GrenadeDef.Kind.NORMAL
var gravity := 17.0
var bursts := false ## goes off when it touches something
var burst := false ## it just did
var wall := Vector3.UP ## the way that spot faces
var resting := false
var def: GrenadeDef
var late := 0.0 ## on the server: how many ticks behind the thrower saw everybody else
var touched := 0 ## on the server: the player it hit
var bump := 0.0 ## how hard it hit something this tick, for the sound


## Leaves the hand or the barrel of somebody who looks where "c" says, and flies in direction "dir".
static func throw(s: PlayerState, c: PlayerCmd, g: GrenadeDef, w: SimWorld, tick: float, dir: Vector3) -> Grenade:
	var n := Grenade.new()
	var eye := s.eye()
	var side := Vector3(-cos(c.yaw()), 0.0, sin(c.yaw())) * 0.12 # out of the left hand
	var shot := g.kind == GrenadeDef.Kind.SHELL
	var held := not shot and Loadout.from_hand(s)
	if shot:
		side = side * -0.6 - Vector3(0.0, 0.05, 0.0)
	elif held: # that's the right one
		side = -side
	var start := eye + dir * 0.45 + side
	if w.ray_throw(eye, start + (start - eye).normalized() * 0.12, tick):
		start = eye + (w.ray_pos - eye) * 0.5
	n.pos = start
	n.before = start
	n.vel = dir * (g.speed_at(s.pulled()) if held else g.throw_speed)
	if not shot:
		n.vel += Vector3(0.0, LOB, 0.0) + Vector3(s.vel.x, 0.0, s.vel.z) * CARRY
	n.set_def(g)
	return n


func set_def(g: GrenadeDef) -> void:
	def = g
	kind = g.kind
	gravity = g.gravity
	bursts = g.bursts()
	fuse = g.fuse_ticks()


func is_over() -> bool:
	return age >= fuse


## One tick further. Windows and glass doors don't stop it: the server breaks them as it flies through.
func step(w: SimWorld, tick: float) -> void:
	before = pos
	bump = 0.0
	age += 1
	if resting or burst: # one that went off stays where it is, and its time keeps running
		return
	vel.y -= gravity * GameConst.DT
	var level := w.water_at(pos)
	if pos.y < level:
		if bursts:
			pos.y = level
			wall = Vector3.UP
			burst = true
			age = fuse
			return
		vel *= 0.92 # it sinks
	var time := GameConst.DT
	for i in 3:
		var motion := vel * time
		var length := motion.length()
		if length < 0.00001:
			break
		var dir := motion / length
		if not w.ray_throw(pos, pos + dir * (length + RADIUS), tick):
			pos += motion
			break
		var n := w.ray_normal
		if bursts:
			pos = w.ray_pos + n * RADIUS
			wall = n
			burst = true
			age = fuse
			return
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
