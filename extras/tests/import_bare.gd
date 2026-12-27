extends SceneTree
# Turns the output of extras/map/bare_light.py into maps/city/bare.res:  godot --headless --path . --script res://extras/tests/import_bare.gd
const B := "/home/claude/art/out/bare_"
func _initialize() -> void:
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(B + "info.json")); var rows := int(info.rows); var props: MapProps = load("res://maps/city/props.res"); var out := MapBareLight.new()
	var img := Image.create_from_data(2048, rows / 2, false, Image.FORMAT_RGBA8, FileAccess.get_file_as_bytes(B + "small.bin")); print(img.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_GENERIC)); out.light = ImageTexture.create_from_image(img); out.cells_across = 1024; out.cells_down = rows / 4
	var c := FileAccess.get_file_as_bytes(B + "cells.bin").to_int32_array(); var v := FileAccess.get_file_as_bytes(B + "corners.bin").to_int32_array(); var i := 0; var k := 0
	for n: String in info.surfaces: out.surfaces.append(n)
	var arrays := {}
	for n: String in info.surfaces:
		var mesh: ArrayMesh = load("res://maps/city/%s.res" % n.get_slice("/", 0)); var want: String = {"prop": "props.tres", "sign": "signs.tres", "leaf": "leaves.tres"}[n.get_slice("/", 1)]
		for s in mesh.get_surface_count(): if mesh.surface_get_material(s).resource_path.get_file() == want: arrays[n] = mesh.surface_get_arrays(s)[Mesh.ARRAY_CUSTOM1].to_int32_array(); out.surfaces[out.surfaces.find(n)] = "%s/%d" % [n.get_slice("/", 0), s]
	for t in props.count():
		out.first_cell.append(out.cells.size()); out.first_corner.append(out.corners.size())
		while i < c.size() and c[i] == t: out.cells.append(c[i + 1]); i += 2
		while k < v.size() and v[k] == t:
			var old: int = arrays[info.surfaces[v[k + 1]]][v[k + 2]]; out.corners.append_array([v[k + 1], v[k + 2], old, v[k + 3] | (old & 0x80000000)]); k += 4
	out.first_cell.append(out.cells.size()); out.first_corner.append(out.corners.size()); print("cells ", out.cells.size(), " corners ", out.corners.size() / 4, " ", ResourceSaver.save(out, "res://maps/city/bare.res", ResourceSaver.FLAG_COMPRESS)); quit()
