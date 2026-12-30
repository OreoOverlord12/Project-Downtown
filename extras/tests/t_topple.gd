extends Node
# Lamps, signs and machines tip over in every direction: does any of them end up inside a wall?
func _which() -> String: # --map=creekside
	for q in OS.get_cmdline_user_args(): if q.begins_with("--map="): return MapList.of(q.trim_prefix("--map=")).path
	return GameConst.CITY
func _ready() -> void:
	var map := (load(_which()) as PackedScene).instantiate() as GameMap; add_child(map); await get_tree().physics_frame; var w := SimWorld.new(); w.setup(get_viewport().find_world_3d()); map.add_doors(w); map.add_windows(w); map.add_props(w)
	var v := PropViews.new(); add_child(v); v._world = w; var bad := 0; var n := 0; var low := 0
	for p in w.props:
		if not p.def.falls: continue
		for k in 8:
			var c := PropViews.Change.new(); c.id = p.id; c.stage = 3; c.dir = Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 8); c.force = 0.5
			w.set_prop(p, true); var t := v.fall_of(p, c); w.set_prop(p, false); n += 1; low += int(t.most < 0.3)
			var tip := t.pivot + Vector3(0, 0.25, 0) + (Vector3.UP * cos(t.most) + c.dir * sin(t.most)) * maxf(p.bounds.size.y * 0.95 - 0.25, 0.2)
			w.set_prop(p, true); if t.most > 0.02 and w.ray_world(tip, tip + c.dir * minf(p.bounds.size.x, p.bounds.size.z) * 0.5): bad += 1
			w.set_prop(p, false)
	print("%d falls, %d through a wall, %d can hardly fall" % [n, bad, low]); get_tree().quit(bad)
