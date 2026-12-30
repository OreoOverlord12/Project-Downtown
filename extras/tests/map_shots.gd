extends Node
# Pictures of a map from given places, without a match:
#   godot --path . --rendering-method mobile --script res://extras/tests/boot.gd -- --node=res://extras/tests/map_shots.gd --map=res://maps/creekside.tscn --out=/tmp/shots --cams=/tmp/cams.json [--quality=2] [--size=1280x720]
# cams.json: {"name": [from x, y, z, to x, y, z, field of view], ...}
func arg(k: String, d := "") -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + k + "="): return a.trim_prefix("--" + k + "=")
	return d
func _ready() -> void: go.call_deferred()
func go() -> void:
	RenderingServer.render_loop_enabled = false # nothing to see until the pictures are taken
	var size := arg("size", "1280x720").split("x"); get_window().size = Vector2i(int(size[0]), int(size[1]))
	var settings := get_node_or_null("/root/Settings")
	if settings != null: settings.values["quality"] = int(arg("quality", "2"))
	var map := (load(arg("map", "res://maps/creekside.tscn")) as PackedScene).instantiate() as GameMap; add_child(map); map.load_look(); map.match_brightness()
	var world := SimWorld.new(); world.setup(get_viewport().find_world_3d()); map.add_doors(world); map.add_windows(world); map.add_props(world)
	var effects := Effects.new(); add_child(effects); effects.world = world
	var doors := DoorViews.new(); add_child(doors); doors.setup(map, world, effects); var panes := PaneViews.new(); add_child(panes); panes.setup(map, world, effects)
	if arg("broken") != "": # --broken=1: every window is broken
		for v: PaneViews.View in panes._views: v.broken = true; v.damage = 1.0; panes._show(v)
	var cam := Camera3D.new(); add_child(cam); cam.near = 0.04; cam.far = 420.0; cam.make_current(); DirAccess.make_dir_recursive_absolute(arg("out", "/tmp/shots"))
	var cams: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(arg("cams", "/tmp/cams.json")))
	for i in 4: await get_tree().physics_frame
	for n: String in cams:
		var c: Array = cams[n]; cam.fov = c[6] if c.size() > 6 else 80.0; cam.look_at_from_position(Vector3(c[0], c[1], c[2]), Vector3(c[3], c[4], c[5]))
		RenderingServer.render_loop_enabled = true
		for i in 3: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(arg("out", "/tmp/shots") + "/" + n + ".jpg", 0.92); RenderingServer.render_loop_enabled = false
		print(n, " triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()
