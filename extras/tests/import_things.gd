extends SceneTree
# people and things from /home/claude/art/out -> res://models
var A := "/home/claude/art/out/"
func _initialize() -> void:
	go.call_deferred()
func num(raw: PackedByteArray, q: Array) -> PackedByteArray: return raw.slice(int(q[0]), int(q[0]) + int(q[1]))
func v3(q: Array) -> Vector3: return Vector3(q[0], q[1], q[2])
func colors(b: PackedByteArray) -> PackedColorArray:
	var c := PackedColorArray(); c.resize(b.size() / 4)
	for k in c.size(): c[k] = Color8(b[k * 4], b[k * 4 + 1], b[k * 4 + 2], b[k * 4 + 3])
	return c
# Clothes are painted from the front and from the back. A triangle on the side belongs to one of them, not half to each
# (that squeezed the whole front, number included, into a thin line along the seam).
func split_sides(a: Array) -> int:
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var extra := {}; var from := PackedInt32Array(); var first := uv.size()
	for k in range(0, idx.size(), 3):
		var u := [uv[idx[k]].x, uv[idx[k + 1]].x, uv[idx[k + 2]].x]
		if u.max() > 0.6 or u.max() <= 0.25 or u.min() > 0.25: continue
		var back := nrm[idx[k]].z + nrm[idx[k + 1]].z + nrm[idx[k + 2]].z >= 0.0
		for q in 3:
			var i := idx[k + q]
			if (uv[i].x > 0.25) == back: continue
			var key := i * 2 + int(back)
			if not extra.has(key): extra[key] = first + from.size(); from.append(i)
			idx[k + q] = extra[key]
	for t: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		var per := 4 if t == Mesh.ARRAY_BONES or t == Mesh.ARRAY_WEIGHTS else 1; var d: Variant = a[t]
		for i in from: for q in per: d.append(d[i * per + q])
		a[t] = d
	uv = a[Mesh.ARRAY_TEX_UV]
	for i in from.size(): uv[first + i].x = 0.5 - uv[first + i].x # front: .25*(.5-x), back: .25+.25*(.5+x)
	a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = idx
	return from.size()
# In first person only the forearms and a bit more can ever be seen. The rest would stick into the picture.
func cut_arms(a: Array, j: PackedVector3Array) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ok := PackedByteArray(); ok.resize(v.size())
	for i in v.size():
		var s := 6 if (v[i].x < 0) == (j[6].x < 0) else 10; var d := j[s + 1] - j[s]
		ok[i] = 1 if (v[i] - j[s]).dot(d) / d.length_squared() > 0.42 else 0
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var map := {}; var out := PackedInt32Array(); var old := PackedInt32Array()
	for k in range(0, idx.size(), 3):
		if ok[idx[k]] + ok[idx[k + 1]] + ok[idx[k + 2]] < 3: continue
		for q in 3:
			if not map.has(idx[k + q]): map[idx[k + q]] = old.size(); old.append(idx[k + q])
			out.append(map[idx[k + q]])
	var b := []; b.resize(Mesh.ARRAY_MAX); b[Mesh.ARRAY_INDEX] = out
	for t: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		var per := 4 if t == Mesh.ARRAY_BONES or t == Mesh.ARRAY_WEIGHTS else 1; var src: Variant = a[t]; var dst: Variant = src.duplicate(); dst.resize(old.size() * per)
		for i in old.size():
			for q in per: dst[i * per + q] = src[old[i] * per + q]
		b[t] = dst
	return b
func person_mesh(n: String, lods: bool, joints := PackedVector3Array()) -> Array:
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(A + "person_%s.json" % n)); var raw := FileAccess.get_file_as_bytes(A + "person_%s.bin" % n)
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = num(raw, m.P).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = num(raw, m.N).to_vector3_array(); a[Mesh.ARRAY_TEX_UV] = num(raw, m.UV).to_vector2_array(); a[Mesh.ARRAY_COLOR] = colors(num(raw, m.C)); a[Mesh.ARRAY_BONES] = num(raw, m.I).to_int32_array(); a[Mesh.ARRAY_WEIGHTS] = num(raw, m.W).to_float32_array(); a[Mesh.ARRAY_INDEX] = num(raw, m["T"]).to_int32_array()
	var raw_j := PackedVector3Array(joints); if raw_j.is_empty() and m.has("J"): for q: Array in m.J: raw_j.append(v3(q))
	print("  sides: ", split_sides(a), " corners")
	# how much of every corner belongs to the head, for the infrared scope
	var top := PackedVector2Array(); top.resize(a[Mesh.ARRAY_VERTEX].size())
	for i in top.size():
		for k in 4: if a[Mesh.ARRAY_BONES][i * 4 + k] == 4: top[i].x += a[Mesh.ARRAY_WEIGHTS][i * 4 + k]
	if lods: a[Mesh.ARRAY_TEX_UV2] = top
	if not joints.is_empty(): a = cut_arms(a, joints)
	var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	if lods: im.generate_lods(60.0, 25.0, [])
	var t := ""
	for i in im.get_surface_lod_count(0): t += " %d" % (im.get_surface_lod_indices(0, i).size() / 3)
	print(n, " triangles ", a[Mesh.ARRAY_INDEX].size() / 3, " lods", t)
	return [im.get_mesh(), m]
func name_of(key: String, usual: String) -> String:
	for q in OS.get_cmdline_user_args(): if q.begins_with("--" + key + "="): return q.get_slice("=", 1)
	return usual
func go() -> void:
	DirAccess.make_dir_recursive_absolute("res://models")
	var only := ""
	for q in OS.get_cmdline_user_args(): if q.begins_with("--only="): only = q.trim_prefix("--only=")
	if only != "things":
		for n: String in ["jim", "bob", "tucker", "james", "jim_old", "bob_old", "tucker_old", "james_old"]:
			var r := person_mesh(n, true); var d := PersonData.new(); d.body = r[0]
			for q: Array in r[1].J: d.joints.append(v3(q))
			d.arms = person_mesh("arms_" + n.trim_suffix("_old"), false, d.joints)[0]
			var who := n.trim_suffix("_old"); var holds: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(A + "holds_%s.json" % who)); d.hold_size = Vector2(holds.size.l, holds.size.r)
			for k: String in holds: if k != "size": d.holds[k] = PackedFloat32Array(holds[k])
			var neck := d.joints[3].y; var spots: Array = {"jim": [Vector3(0, neck - 0.25, 0.20), Vector3(0, neck - 0.24, 0.25)], "bob": [Vector3(0, neck - 0.27, 0.266), Vector3(0, neck - 0.25, 0.266)], "tucker": [Vector3(0, neck - 0.27, 0.18), Vector3(0, neck - 0.27, 0.24)], "james": [Vector3(0, neck - 0.30, 0.17), Vector3(0, neck - 0.26, 0.22)]}[who]; d.number_front = spots[0]; d.number_back = spots[1]
			var img := Image.load_from_file(A + "person_%s.png" % n); img.convert(Image.FORMAT_RGBA8); img.generate_mipmaps(); img.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_SRGB); d.sheet = ImageTexture.create_from_image(img)
			print("  saved ", ResourceSaver.save(d, "res://models/%s.res" % n, ResourceSaver.FLAG_COMPRESS), " holds ", d.holds.size())
	if only != "people":
		var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(A + String(name_of("list", "things")) + ".json"))
		for n: String in all:
			var m: Dictionary = all[n]; var raw := FileAccess.get_file_as_bytes(A + "thing_%s.bin" % n); var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = num(raw, m.P).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = num(raw, m.N).to_vector3_array(); a[Mesh.ARRAY_TEX_UV] = num(raw, m.UV).to_vector2_array(); a[Mesh.ARRAY_COLOR] = colors(num(raw, m.C)); a[Mesh.ARRAY_CUSTOM0] = num(raw, m.D); a[Mesh.ARRAY_INDEX] = num(raw, m["T"]).to_int32_array()
			var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "", Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT); im.generate_lods(60.0, 25.0, []); var g := im.get_mesh()
			if m.info != null:
				for k: String in m.info:
					var v: Variant = m.info[k]
					if v is Dictionary: var y := -v3(v.a).normalized(); var z := -v3(v.d); z = (z - y * z.dot(y)).normalized(); g.set_meta(k, Transform3D(Basis(y.cross(z), y, z), v3(v.mid)))
					else: g.set_meta(k, v3(v))
			ResourceSaver.save(g, "res://models/%s.res" % n, ResourceSaver.FLAG_COMPRESS)
		print(all.size(), " things")
	quit()
