extends SceneTree
# Writes the finished light of the city to /tmp/lm, for extras/map/whose.py: both light maps as pictures, the things that can
# break, everything solid, and the light of all furniture corners near one of the lamps in /tmp/lm/lamps.json (if that's there).
#   godot --headless --path . --script res://extras/tests/dump_light.gd
const OUT := "/tmp/lm/"
func save(name_: String, what: Variant) -> void: var f := FileAccess.open(OUT + name_, FileAccess.WRITE); f.store_string(JSON.stringify(what)); f.close()
func picture(t: Texture2D, name_: String) -> void:
	var i := t.get_image(); if i.is_compressed(): i.decompress()
	i.convert(Image.FORMAT_RGBA8); i.save_png(OUT + name_); print(name_, " ", i.get_size())
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT); var bare: MapBareLight = load("res://maps/city/bare.res"); picture(load("res://maps/city/light.res"), "light.png"); picture(bare.light, "bare.png")
	var p: MapProps = load("res://maps/city/props.res"); var pieces: MapPieces = load("res://maps/city/pieces.res"); var solids: MapSolids = load("res://maps/city/solids.res"); var things := []
	for i in p.count():
		var some := p.boxes_of(i); var boxes := []; for k in range(some.x, some.x + some.y): boxes.append(Array(p.boxes.slice(k * 10, k * 10 + 10)))
		var o := i * MapProps.STRIDE; things.append({"kind": p.kind_of(i), "o": Array(p.things.slice(o + 1, o + 4)), "boxes": boxes})
	save("things.json", things); save("solids.json", Array(solids.boxes)); save("cells.json", {"cells": Array(bare.cells), "first": Array(bare.first_cell)})
	if not FileAccess.file_exists(OUT + "lamps.json"): print("no lamps yet: run extras/map/lights.py, then this again"); quit(); return
	var lamps: Array[Vector3] = []; for l: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(OUT + "lamps.json")): if l.has("thing"): lamps.append(Vector3(l.p[0], l.p[1], l.p[2]))
	# which corners of the big meshes belong to a thing
	var owner_ := {}
	for i in pieces.things.size() / 4:
		for r in range(pieces.things[i * 4], pieces.things[i * 4] + pieces.things[i * 4 + 1]): owner_.get_or_add(pieces.surfaces[pieces.runs[r * 5]], []).append([pieces.runs[r * 5 + 1], pieces.runs[r * 5 + 1] + pieces.runs[r * 5 + 2], i])
	var rows := []; var names := []
	for f in DirAccess.get_files_at("res://maps/city"):
		var mesh := load("res://maps/city/" + f) as ArrayMesh if f.ends_with(".res") and not f.ends_with("_other.res") else null
		if mesh == null: continue
		for s in mesh.get_surface_count():
			if mesh.surface_get_material(s).resource_path.get_file() not in ["props.tres", "signs.tres", "leaves.tres"]: continue
			var name_ := "%s/%d" % [f.trim_suffix(".res"), s]; var a := mesh.surface_get_arrays(s); var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var light: PackedByteArray = a[Mesh.ARRAY_CUSTOM1]; var mine: Array = owner_.get(name_, [])
			for v in pos.size():
				for l in lamps:
					if pos[v].distance_squared_to(l) < 9.0 and pos[v].y < l.y + 0.05:
						var who := -1; for r: Array in mine: if v >= r[0] and v < r[1]: who = r[2]; break
						if name_ not in names: names.append(name_)
						rows.append([names.find(name_), v, snappedf(pos[v].x, 0.001), snappedf(pos[v].y, 0.001), snappedf(pos[v].z, 0.001), snappedf(nrm[v].x, 0.01), snappedf(nrm[v].y, 0.01), snappedf(nrm[v].z, 0.01), light[v * 4], light[v * 4 + 1], light[v * 4 + 2], light[v * 4 + 3], who]); break
	save("corners.json", {"surfaces": names, "rows": rows}); print(rows.size(), " corners near ", lamps.size(), " lamps"); quit()
