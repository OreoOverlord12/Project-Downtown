extends Node
# Straight down pictures of a map, cut open at a given height. --cuts=1.5,5.0 [--map=creekside --half=120,75 --px=14]
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + k + "="): return a.substr(a.find("=") + 1)
	return d
func _ready() -> void:
	Settings.values["shadows"] = 0; Settings.values["quality"] = 2; Settings.values["antialiasing"] = 0; Settings.values["window_mode"] = 0
	var half := arg("half", "60,32").split_floats(","); var px := int(arg("px", "32")); DirAccess.make_dir_recursive_absolute("/tmp/plan")
	var vp := SubViewport.new(); vp.size = Vector2i(int(half[0] * 2 * px), int(half[1] * 2 * px)); vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.msaa_3d = Viewport.MSAA_4X; add_child(vp)
	var map := (load(MapList.of(arg("map", "city")).path) as PackedScene).instantiate() as GameMap; vp.add_child(map); map.load_look(); await get_tree().process_frame
	for n in map.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D; m.visibility_range_end = 0.0; m.lod_bias = 128.0
		if m.mesh != null:
			for i in m.mesh.get_surface_count():
				var path := m.mesh.surface_get_material(i).resource_path if m.mesh.surface_get_material(i) != null else ""
				if path.ends_with("leaves.tres") or path.ends_with("glass.tres"):
					var none := StandardMaterial3D.new(); none.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; none.albedo_color = Color(0, 0, 0, 0); m.set_surface_override_material(i, none)
	var cam := Camera3D.new(); vp.add_child(cam); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.keep_aspect = Camera3D.KEEP_HEIGHT; cam.size = half[1] * 2.0; cam.near = 0.001; cam.far = 12.0
	RenderingServer.global_shader_parameter_set("glass_far", Vector2(500, 900))
	for c in arg("cuts", "1.5,5.0").split(","):
		cam.look_at_from_position(Vector3(0, float(c), 0), Vector3(0, float(c) - 1.0, 0), Vector3(0, 0, -1)); cam.make_current()
		for i in 4: await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("/tmp/plan/%sraw_%s.png" % ["" if arg("map", "city") == "city" else arg("map", "") + "_", c]); print("cut ", c)
	get_tree().quit()
