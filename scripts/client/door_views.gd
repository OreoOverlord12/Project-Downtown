class_name DoorViews
extends Node3D
## Draws all doors and swings them. The server decides when doors open, but a door in
## front of you starts moving right away instead of waiting for the server's answer.

class View:
	var door: SimWorld.Door
	var hinge: Array[Node3D] = []
	var angle := 0.0
	var side := 1.0
	var splinters := Color.WHITE
	var open := false
	var broken := false
	var waiting: Array[Array] = [] ## changes to show once the match clock gets there

const SWING := deg_to_rad(98.0)

var _views: Array[View] = []
var _world: SimWorld
var _effects: Effects


func setup(map: GameMap, world: SimWorld, effects: Effects) -> void:
	_world = world
	_effects = effects
	var nodes := map.get_doors()
	for i in nodes.size():
		var v := View.new()
		v.door = world.get_door(i + 1)
		var frame := Node3D.new()
		add_child(frame)
		frame.global_transform = nodes[i].global_transform
		v.hinge = DoorModel.build(frame, nodes[i])
		v.splinters = DoorModel.splinter_color(nodes[i])
		_views.append(v)


func is_open(id: int) -> bool:
	return id > 0 and id <= _views.size() and absf(_views[id - 1].angle) > 0.5


func on_message(id: int, state: int, side: float, tick: int) -> void:
	var d := _world.get_door(id)
	if d == null:
		return
	# The rules side of it (what stops bullets) keeps exact times.
	if state == Protocol.DoorState.CLOSED:
		d.open = false
		d.broken = false
		d.closed_at = tick + GameConst.DOOR_SWING_TICKS
	else:
		if not d.open and not d.broken:
			d.opened_at = tick
		d.open = state == Protocol.DoorState.OPEN
		d.broken = state == Protocol.DoorState.BROKEN
	_world.doors_changed()
	_views[id - 1].waiting.append([tick, state, side])


func update(dt: float, view_tick: float, me: PlayerState) -> void:
	for v in _views:
		var near := false
		if me != null and not v.broken and v.door.keeps_out != me.team:
			near = SimWorld.at_door(v.door, me.pos, me.vel) or (me.car_on and SimWorld.at_door(v.door, me.car_pos, me.car_vel))
			if near and absf(v.angle) < 0.02 and not v.open:
				v.side = 1.0 if (v.door.to_local * (me.car_pos if me.car_on else me.pos)).z > 0.0 else -1.0
		while not v.waiting.is_empty() and view_tick >= int(v.waiting[0][0]):
			var change: Array = v.waiting.pop_front()
			if change[1] == Protocol.DoorState.BROKEN:
				if not v.broken:
					v.broken = true
					_smash(v, change[2])
			else:
				if v.broken:
					v.broken = false
					v.angle = 0.0
				if change[1] == Protocol.DoorState.OPEN and absf(v.angle) < 0.02:
					v.side = change[2]
			v.open = change[1] == Protocol.DoorState.OPEN
		if v.broken:
			continue
		var want := SWING if v.open or near else 0.0
		var before := v.angle
		v.angle = move_toward(v.angle, want, dt * (8.5 if want > 0.0 else 5.0))
		if before != v.angle:
			if before == 0.0:
				Sfx.play_at("door_open", v.door.pos + Vector3(0, 1, 0), -7.0, 1.0, 0.08)
			elif v.angle == 0.0:
				Sfx.play_at("door_close", v.door.pos + Vector3(0, 1, 0), -7.0, 1.0, 0.08)
			_pose(v)
		elif not v.hinge.is_empty() and not v.hinge[0].visible:
			_pose(v)


func _pose(v: View) -> void:
	# Quick at first, easing out at the end, like a door that was pushed.
	var eased := SWING * sin(v.angle / SWING * PI * 0.5)
	for i in v.hinge.size():
		v.hinge[i].visible = true
		v.hinge[i].rotation.y = eased * v.side * (1.0 if v.hinge[i].position.x < 0.0 else -1.0)


func _smash(v: View, side: float) -> void:
	var away := v.door.to_local.basis.inverse() * Vector3(0, 0, -side)
	for h in v.hinge:
		h.visible = false
	_effects.door_burst(v.door.pos, v.door.yaw, v.door.width, v.door.height, away, v.splinters)
	Sfx.play_at("door_smash", v.door.pos + Vector3(0, 1, 0), 3.0, 1.0, 0.06)
	v.angle = 0.0
