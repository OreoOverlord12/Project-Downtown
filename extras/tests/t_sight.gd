extends Node
# How far people can see on a map: from every 3 meters of walkable ground, in 96 directions.
#   godot --headless --path . --script res://extras/tests/boot.gd -- --node=res://extras/tests/t_sight.gd --map=creekside --out=/tmp/sight.json
var args := {}
func _ready() -> void:
	for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	go.call_deferred()
func go() -> void:
	var map := (load(MapList.of(args.get("map", "creekside")).path) as PackedScene).instantiate() as GameMap; add_child(map); await get_tree().physics_frame
	var w := SimWorld.new(); w.setup(get_viewport().find_world_3d()); map.add_doors(w); map.add_windows(w); map.add_props(w); var nav := BotNav.new(); nav.build(map, w); await get_tree().physics_frame
	var low := Vector3.INF; var high := -Vector3.INF
	for c in nav._corners[0]: low = low.min(c); high = high.max(c) # nobody stands outside of this, so nobody can be seen there
	var out := []; var n := 0; var step := float(args.get("step", "3"))
	for x in range(-42, 43):
		for z in range(-27, 28):
			for y: float in [0.1, 3.3, -2.2]:
				var p := Vector3(x * step, y, z * step); var g := nav.ground(0, p)
				if g == Vector3.INF or nav.ground(1, p) == Vector3.INF: continue
				var eye := g + Vector3(0, 1.6, 0); var best := 0.0; var way := 0.0; var over := 0; var area := 0.0
				for k in 96:
					var yaw := TAU * k / 96.0; var way_ := Vector3(-sin(yaw), 0, -cos(yaw)); var long := 260.0
					for i: int in [0, 2]: if absf(way_[i]) > 0.001: long = minf(long, ((high[i] if way_[i] > 0.0 else low[i]) - eye[i]) / way_[i])
					w.ray_sight(eye, eye + way_ * long, 0.0); var far := eye.distance_to(w.ray_pos); area += far * far
					if far > 75.0: over += 1
					if far > best: best = far; way = yaw
				out.append([snappedf(p.x, 0.1), snappedf(g.y, 0.1), snappedf(p.z, 0.1), snappedf(best, 0.1), snappedf(way, 0.001), over, roundi(area * PI / 96.0)]); n += 1
	FileAccess.open(args.get("out", "/tmp/sight.json"), FileAccess.WRITE).store_string(JSON.stringify(out)); print("places ", n); nav.cleanup(); get_tree().quit()
