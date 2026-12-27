extends SceneTree
# Turns the output of extras/map/breakables.py into maps/city/props.res and pieces.res, takes the hit boxes of those things out
# of solids.res, and cuts the rails of the garden fences between the parts:
#   godot --headless --path . --script res://extras/tests/import_props.gd
const A := "/home/claude/art/out/"
const M := "res://maps/city/"
const FILES := {"prop": 0, "sign": 1, "leaf": 2}
var data: Dictionary
func _initialize() -> void: go.call_deferred()
func surface_of(mesh: ArrayMesh, kind: String) -> int:
	for k in mesh.get_surface_count():
		if mesh.surface_get_material(k).resource_path.get_file().begins_with({"prop": "props", "sign": "signs", "leaf": "leaves"}[kind]): return k
	return -1
func cut(name_: String, d: Dictionary) -> void:
	var mesh: ArrayMesh = ResourceLoader.load(M + name_ + ".res", "", ResourceLoader.CACHE_MODE_IGNORE); var target := surface_of(mesh, d.kind); var out := ArrayMesh.new()
	for k in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(k); a[Mesh.ARRAY_TANGENT] = null; var flags := mesh.surface_get_format(k) & ((7 << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (7 << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)); var lods := {}
		if k == target:
			var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var col: PackedColorArray = a[Mesh.ARRAY_COLOR]; var c0: PackedByteArray = a[Mesh.ARRAY_CUSTOM0]; var c1: PackedByteArray = a[Mesh.ARRAY_CUSTOM1]
			for v: float in d.src:
				var i := int(v); pos.append(pos[i]); nrm.append(nrm[i]); uv.append(uv[i]); col.append(col[i])
				for q in 4:
					c0.append(c0[i * 4 + q]); c1.append(c1[i * 4 + q])
			a[Mesh.ARRAY_VERTEX] = pos; a[Mesh.ARRAY_NORMAL] = nrm; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_COLOR] = col; a[Mesh.ARRAY_CUSTOM0] = c0; a[Mesh.ARRAY_CUSTOM1] = c1
			a[Mesh.ARRAY_INDEX] = FileAccess.get_file_as_bytes(A + "index_%s_%s.bin" % [d.chunk, d.kind]).to_int32_array()
		if mesh.surface_get_material(k).resource_path.get_file() == "props.tres":
			var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "", flags); im.generate_lods(60.0, 25.0, [])
			for q in im.get_surface_lod_count(0): lods[im.get_surface_lod_size(0, q)] = im.get_surface_lod_indices(0, q)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods, flags); out.surface_set_material(k, mesh.surface_get_material(k))
	out.resource_name = mesh.resource_name; print("cut ", name_, " ", ResourceSaver.save(out, M + name_ + ".res", ResourceSaver.FLAG_COMPRESS))
func go() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string(A + "props.json"))
	for d: Dictionary in data.dups: cut(d.chunk, d); cut(d.chunk + "_other", d)
	# hit boxes
	var solids: MapSolids = load(M + "solids.res"); var gone := {}; for g: float in data.gone: gone[int(g)] = true
	var left := PackedFloat32Array()
	for i in solids.count(): if not gone.has(i): left.append_array(solids.boxes.slice(i * 10, i * 10 + 10))
	print("hit boxes ", solids.count(), " -> ", left.size() / 10); solids.boxes = left; ResourceSaver.save(solids, M + "solids.res", ResourceSaver.FLAG_COMPRESS)
	var p := MapProps.new(); var e := MapPieces.new(); var arrays := {}; var other := {}; var owner_ := {}; var place := {}; var surf := {}
	for i in data.things.size():
		var t: Dictionary = data.things[i]
		if p.kinds.find(t.kind) < 0: p.kinds.append(t.kind)
		p.things.append_array(PackedFloat32Array([p.kinds.find(t.kind), t.o[0], t.o[1], t.o[2], t.yaw, t.lo[0], t.lo[1], t.lo[2], t.hi[0], t.hi[1], t.hi[2], t.on, p.boxes.size() / 10, t.boxes.size(), 0]))
		for b: Array in t.boxes: p.boxes.append_array(PackedFloat32Array(b))
		var runs: Array = t.runs; runs.sort_custom(func(x, y): return [FILES[x[1]], x[0], x[2]] < [FILES[y[1]], y[0], y[2]])
		var first := e.corners.size(); e.things.append_array([e.runs.size() / 5, runs.size(), first]); var parts := {}
		for r: Array in runs:
			var key := "%s/%s" % [r[0], r[1]]
			if not arrays.has(key):
				var mesh: ArrayMesh = ResourceLoader.load(M + r[0] + ".res", "", ResourceLoader.CACHE_MODE_IGNORE); var k := surface_of(mesh, r[1]); arrays[key] = mesh.surface_get_arrays(k); surf[key] = e.surfaces.size(); e.surfaces.append("%s/%d" % [r[0], k]); e.looks.append(FILES[r[1]])
				if ResourceLoader.exists(M + r[0] + "_other.res"): other[key] = ResourceLoader.load(M + r[0] + "_other.res", "", ResourceLoader.CACHE_MODE_IGNORE).surface_get_arrays(k)
				var ow := PackedInt32Array(); ow.resize(arrays[key][0].size()); ow.fill(-1); owner_[key] = ow; place[key] = ow.duplicate()
			var a: Array = arrays[key]
			if not parts.has(r[4]): parts[r[4]] = parts.size()
			e.runs.append_array([surf[key], int(r[2]), int(r[3]), parts[r[4]], e.corners.size()])
			for v in range(int(r[2]), int(r[2]) + int(r[3])):
				assert(owner_[key][v] < 0); owner_[key][v] = i; place[key][v] = e.corners.size()
				e.corners.append(a[Mesh.ARRAY_VERTEX][v]); e.normals.append(a[Mesh.ARRAY_NORMAL][v]); e.uvs.append(a[Mesh.ARRAY_TEX_UV][v]); var c: Color = a[Mesh.ARRAY_COLOR][v]; e.colors.append_array([c.r8, c.g8, c.b8, c.a8]); var c2: Color = other[key][Mesh.ARRAY_COLOR][v] if other.has(key) else c; e.other_colors.append_array([c2.r8, c2.g8, c2.b8, c2.a8])
				for q in 4: e.info.append(a[Mesh.ARRAY_CUSTOM0][v * 4 + q]); e.light.append(a[Mesh.ARRAY_CUSTOM1][v * 4 + q] if a[Mesh.ARRAY_CUSTOM1] != null else 128)
		e.things.append(e.corners.size() - first)
	# triangles, by thing
	var tris: Array[PackedInt32Array] = []; for i in data.things.size(): tris.append(PackedInt32Array())
	var keys := arrays.keys(); keys.sort_custom(func(x, y): return FILES[x.get_slice("/", 1)] < FILES[y.get_slice("/", 1)]); var odd := 0
	for key: String in keys:
		var ix: PackedInt32Array = arrays[key][Mesh.ARRAY_INDEX]; var ow: PackedInt32Array = owner_[key]; var pl: PackedInt32Array = place[key]
		for k in range(0, ix.size(), 3):
			var o := ow[ix[k]]
			if o != ow[ix[k + 1]] or o != ow[ix[k + 2]]: odd += 1
			elif o >= 0: tris[o].append_array([pl[ix[k]], pl[ix[k + 1]], pl[ix[k + 2]]])
	for q in tris: e.first_triangle.append(e.triangles.size()); e.triangles.append_array(q)
	e.first_triangle.append(e.triangles.size())
	print("things ", p.count(), " corners ", e.corners.size(), " triangles ", e.triangles.size() / 3, " torn triangles ", odd, " surfaces ", e.surfaces.size())
	print(ResourceSaver.save(p, M + "props.res", ResourceSaver.FLAG_COMPRESS), " ", ResourceSaver.save(e, M + "pieces.res", ResourceSaver.FLAG_COMPRESS)); quit()
