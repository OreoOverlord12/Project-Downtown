extends Node
## Walks straight over every bridge and through every shallow spot of a map, from both sides, without jumping or steering.
## Whoever stops on the way ran into something. Also: how long it takes.
##   godot --headless --path . --script res://extras/tests/boot.gd -- --node=res://extras/tests/t_cross.gd [--map=creekside] [--json=extras/map/creekside.json]
var w: SimWorld
var defs: Array[ClassDef]
var ev := SimEvents.new()
var bad := 0


func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.get_slice("=", 1)
	return d


func cmd(i: int, yaw: float, buttons := 0) -> PlayerCmd:
	var c := PlayerCmd.new()
	c.seq = i
	c.move_y = 127
	c.set_look(yaw, 0.0)
	c.buttons = buttons
	return c


## Straight from one place to another. Gives back how long it took, or less than 0 and where it ended.
func walk(from: Vector3, to: Vector3) -> Dictionary:
	var s := PlayerState.new()
	s.reset(from, defs[0], 0)
	s.buttons = 0
	var way := to - from
	way.y = 0.0
	var yaw := atan2(-way.x, -way.z)
	var far := way.length()
	way /= far
	var slow := 0
	for i in 60 * 30:
		var before := s.pos
		Sim.step(s, cmd(i, yaw), defs[0], w, i, ev)
		var gone := (s.pos - from).dot(way)
		if gone > far - 0.3:
			return {"secs": i / 60.0, "at": s.pos, "off": absf((s.pos - from).dot(way.cross(Vector3.UP)))}
		slow = slow + 1 if Vector2(s.pos.x - before.x, s.pos.z - before.z).length() < 0.004 else 0
		if slow > 45:
			return {"secs": -1.0, "at": s.pos, "hit": what(s.pos, way)}
	return {"secs": -2.0, "at": s.pos, "hit": what(s.pos, way)}


## What stands in the way there?
func what(p: Vector3, way: Vector3) -> String:
	for y: float in [0.1, 0.3, 0.6, 1.0, 1.5]:
		if w.ray_world(p + Vector3(0, y, 0), p + Vector3(0, y, 0) + way * 0.9):
			return "something at %.1f m height, %.2f m ahead, facing %s" % [y, w.ray_pos.distance_to(p + Vector3(0, y, 0)), w.ray_normal.snapped(Vector3.ONE * 0.1)]
	return "nothing right ahead"


func ground(p: Vector2) -> Vector3:
	return w.ray_pos if w.ray_floor(Vector3(p.x, 2.2, p.y), Vector3(p.x, -6, p.y)) else Vector3(p.x, 0.2, p.y)


func _ready() -> void:
	var entry := MapList.of(arg("map", "creekside"))
	var J: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://" + arg("json", "extras/map/creekside.json")))
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var map := (load(entry.path) as PackedScene).instantiate() as GameMap
	vp.add_child(map)
	await get_tree().physics_frame
	await get_tree().physics_frame
	w = SimWorld.new()
	w.setup(vp.find_world_3d())
	map.add_doors(w)
	map.add_windows(w)
	map.add_props(w)
	defs = ClassDef.load_all()
	var out := float(arg("out", "1.8")) # further out something stands in the way on purpose, so nobody can shoot along the bridge
	for k in J.footbridges.size():
		var a := Vector2(J.footbridges[k][0][0], J.footbridges[k][0][1])
		var b := Vector2(J.footbridges[k][1][0], J.footbridges[k][1][1])
		var u := (b - a).normalized()
		var n := Vector2(-u.y, u.x)
		print("footbridge %d from %s to %s" % [k, a, b])
		for dir in 2:
			for off: float in [-0.5, 0.0, 0.5]:
				var p := a - u * out + n * off
				var q := b + u * out + n * off
				if dir == 1:
					var t := p
					p = q
					q = t
				var r := walk(ground(p) + Vector3(0, 0.05, 0), ground(q))
				var good: bool = r.secs > 0.0
				if not good:
					bad += 1
				print("   %s from the %s, %+.1f m to the side: %s" % ["ok  " if good else "BAD ", "west" if p.x < q.x else "east", off, "%.1f s" % r.secs if good else "stops at %s, %s" % [r.at.snapped(Vector3.ONE * 0.01), r.hit]])
	for z: float in J.fords:
		print("shallow spot at z %.1f" % z)
		for dir in 2:
			var line := ""
			for off: float in [-2.0, -1.0, 0.0, 1.0, 2.0]:
				# the middle of the creek at that z
				var low := 9.0
				var mid := 0.0
				for x in range(-50, 50):
					if w.ray_floor(Vector3(x, 0.05, z + off), Vector3(x, -6, z + off)) and w.ray_pos.y < low - 0.02:
						low = w.ray_pos.y
						mid = x + 1.0
				var p := Vector2(mid - 8.5, z + off)
				var q := Vector2(mid + 8.5, z + off)
				if dir == 1:
					var t := p
					p = q
					q = t
				var r := walk(ground(p) + Vector3(0, 0.05, 0), ground(q))
				line += "  %+.0f: %s" % [off, "%.1f s" % r.secs if r.secs > 0.0 else "stops at (%.1f, %.1f)" % [r.at.x, r.at.z]]
			print("   from the %s:%s" % ["west" if dir == 0 else "east", line])
	print("crossings: ", bad, " problems")
	w.cleanup()
	get_tree().quit(1 if bad > 0 else 0)
