extends SceneTree
# Writes the corners and the light of the finished city to /tmp, for extras/map/breakables.py and bare_light.py.
func _initialize() -> void: go.call_deferred()
func go() -> void:
	var f := FileAccess.open("/tmp/city_mesh.bin", FileAccess.WRITE); var g := FileAccess.open("/tmp/city_index.bin", FileAccess.WRITE); var h := FileAccess.open("/tmp/city_light.bin", FileAccess.WRITE); var idx := []; var ids := []; var lights := []
	var look := (load("res://maps/city/look.tscn") as PackedScene).instantiate()
	for m in look.get_children():
		if m is MeshInstance3D:
			for k in m.mesh.get_surface_count():
				var a: Array = m.mesh.surface_get_arrays(k); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var i: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var file: String = m.mesh.surface_get_material(k).resource_path.get_file()
				idx.append([String(m.name), file, f.get_position(), v.size()]); f.store_buffer(v.to_byte_array())
				ids.append([String(m.name), file, g.get_position(), i.size()]); g.store_buffer(i.to_byte_array())
				if a[Mesh.ARRAY_CUSTOM1] != null: lights.append([String(m.name), file, h.get_position(), a[Mesh.ARRAY_CUSTOM1].size()]); h.store_buffer(a[Mesh.ARRAY_CUSTOM1])
	FileAccess.open("/tmp/city_mesh.json", FileAccess.WRITE).store_string(JSON.stringify(idx)); FileAccess.open("/tmp/city_index.json", FileAccess.WRITE).store_string(JSON.stringify(ids))
	FileAccess.open("/tmp/city_light.json", FileAccess.WRITE).store_string(JSON.stringify(lights)); var img: Image = (load("res://maps/city/light.res") as Texture2D).get_image(); img.decompress(); img.convert(Image.FORMAT_RGBA8); img.save_png("/tmp/light_old.png")
	var s: MapSolids = load("res://maps/city/solids.res"); FileAccess.open("/tmp/city.solids", FileAccess.WRITE).store_buffer(s.boxes.to_byte_array())
	look.free(); quit()
