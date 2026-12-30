extends SceneTree
# Turns the output of /home/claude/art/build.py into Godot files:
#   extras/tests/import_map.sh --name=city [--textures] [--title=City] [--view=x,y,z,x,y,z]     the last one: from where to where you look before your first spawn
var A := "/home/claude/art/"
var name_ := "city"
var meta: Dictionary
var rows := 0
var what := {} ## what can break and burn, see extras/map/broken.py
var raw_things := PackedByteArray()
var title := ""
var view := PackedFloat32Array([-6, 17, 24, 0, 1, 0])
func _initialize() -> void:
	go.call_deferred()
func go() -> void:
	var tex := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--name="): name_ = a.trim_prefix("--name=")
		if a == "--textures": tex = true
		if a.begins_with("--title="): title = a.trim_prefix("--title=").uri_decode()
		if a.begins_with("--view="): view = PackedFloat32Array(Array(a.trim_prefix("--view=").split_floats(",")))
	DirAccess.make_dir_recursive_absolute("res://maps/" + name_)
	if "--signs" in OS.get_cmdline_user_args(): signs(); print("signs only"); quit(); return
	if tex: textures()
	meta = JSON.parse_string(FileAccess.get_file_as_string(A + "out/" + name_ + ".json"))
	var only := "--only=rules" in OS.get_cmdline_user_args() # everything but the looks
	if FileAccess.file_exists(A + "out/" + name_ + ".things.json"):
		what = JSON.parse_string(FileAccess.get_file_as_string(A + "out/" + name_ + ".things.json")); raw_things = FileAccess.get_file_as_bytes(A + "out/" + name_ + ".things.bin")
	if not only: light(); geometry()
	solids(); extras(only)
	print("imported ", name_)
	quit()
func squash(img: Image, normal := false) -> Image:
	var err := img.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_GENERIC if normal else Image.COMPRESS_SOURCE_SRGB)
	if err != OK: print("compress failed ", err)
	return img
func signs() -> void: # after adding one to textures.py: --signs
	var s := Image.load_from_file(A + "tex/signs.png"); s.convert(Image.FORMAT_RGB8); s.generate_mipmaps()
	var one: Array[Image] = [squash(s)]
	var t2 := Texture2DArray.new(); t2.create_from_images(one); ResourceSaver.save(t2, "res://textures/signs.res", ResourceSaver.FLAG_COMPRESS)
func textures() -> void:
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(A + "tex/meta.json"))
	var list: Array[Image] = []
	for i in m.layers.size():
		var img := Image.load_from_file(A + "tex/%02d_%s.png" % [i, m.layers[i].name]); img.convert(Image.FORMAT_RGB8); img.generate_mipmaps(); list.append(squash(img))
	var t := Texture2DArray.new(); t.create_from_images(list); print("surfaces ", list.size(), " format ", list[0].get_format(), " save ", ResourceSaver.save(t, "res://textures/surfaces.res", ResourceSaver.FLAG_COMPRESS))
	signs()
	if FileAccess.file_exists(A + "tex/leaf.png"):
		var l := Image.load_from_file(A + "tex/leaf.png"); l.convert(Image.FORMAT_RGBA8); l.generate_mipmaps(); ResourceSaver.save(ImageTexture.create_from_image(squash(l)), "res://textures/leaves.res", ResourceSaver.FLAG_COMPRESS)
	for q: Array in [["world", "surfaces"], ["props", "surfaces"], ["props", "signs"]]:
		var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/%s.gdshader" % q[0]); mat.set_shader_parameter("surfaces", load("res://textures/%s.res" % q[1]))
		if q[0] != "world": ResourceSaver.save(mat, "res://textures/%s.tres" % (q[0] if q[1] == "surfaces" else q[1]))
	var lm := ShaderMaterial.new(); lm.shader = load("res://shaders/leaves.gdshader")
	if ResourceLoader.exists("res://textures/leaves.res"): lm.set_shader_parameter("leaves", load("res://textures/leaves.res"))
	ResourceSaver.save(lm, "res://textures/leaves.tres")
	for q: String in ["glass", "water"]: var gm := ShaderMaterial.new(); gm.shader = load("res://shaders/%s.gdshader" % q); gm.render_priority = -1 if q == "water" else 0; ResourceSaver.save(gm, "res://textures/%s.tres" % q)
func light() -> void:
	var raw := FileAccess.get_file_as_bytes(A + "out/" + name_ + ".lightmap")
	var img := Image.create_from_data(int(meta.W), int(meta.H), false, Image.FORMAT_RGBA8, raw)
	# cut off the unused bottom part
	var used := img.get_used_rect().end.y; rows = int(what.rows) if what.has("rows") else mini(int(meta.H), ceili((used + 2) / 64.0) * 64); img.crop(int(meta.W), rows)
	var t := Time.get_ticks_msec(); squash(img, true); print("light map ", img.get_size(), " format ", img.get_format(), " in ", Time.get_ticks_msec() - t, " ms")
	ResourceSaver.save(ImageTexture.create_from_image(img), "res://maps/%s/light.res" % name_, ResourceSaver.FLAG_COMPRESS)
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/world.gdshader"); mat.set_shader_parameter("surfaces", load("res://textures/surfaces.res")); mat.set_shader_parameter("light_map", load("res://maps/%s/light.res" % name_)); ResourceSaver.save(mat, "res://maps/%s/world.tres" % name_)
	var n: Array = meta.probe.n; var w := int(n[0]); var h := int(n[2]); var d := int(n[1])
	for which: String in ["up", "down"]:
		var bytes := FileAccess.get_file_as_bytes(A + "out/%s.probe_%s" % [name_, which]); var slices: Array[Image] = []
		for y in d: slices.append(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes.slice(y * w * h * 4, (y + 1) * w * h * 4)))
		var t3 := ImageTexture3D.new(); t3.create(Image.FORMAT_RGBA8, w, h, d, false, slices); ResourceSaver.save(t3, "res://maps/%s/air_%s.res" % [name_, which], ResourceSaver.FLAG_COMPRESS)
# The home houses change colors depending on who's looking, so these pieces exist twice: everything called red... or blue...,
# but not the inside.
func swaps(chunk: String) -> bool: return (chunk.begins_with("red") or chunk.begins_with("blue")) and not chunk.contains("_in")
const PAIRS := [["a8483a", "5d7f9e"], ["b5342b", "2f6f9f"], ["5a4a44", "4a525c"]]
func swapped(tint: PackedByteArray) -> int:
	var n := 0; var codes := []
	for q: Array in PAIRS:
		var two := []
		for h: String in q: var c := Color.html(h).srgb_to_linear(); two.append([int(sqrt(c.r) * 255.0 + 0.5), int(sqrt(c.g) * 255.0 + 0.5), int(sqrt(c.b) * 255.0 + 0.5)])
		codes.append([two[0], two[1]]); codes.append([two[1], two[0]])
	for k in range(0, tint.size(), 4):
		for q: Array in codes:
			if absi(tint[k] - q[0][0]) < 2 and absi(tint[k + 1] - q[0][1]) < 2 and absi(tint[k + 2] - q[0][2]) < 2:
				tint[k] = q[1][0]; tint[k + 1] = q[1][1]; tint[k + 2] = q[1][2]; n += 1; break
	return n
func geometry() -> void:
	pieces(false); pieces(true)
func pieces(swap: bool) -> void:
	var raw := FileAccess.get_file_as_bytes(A + "out/" + name_ + ".geo"); var byc := {}; var total := 0
	for e: Dictionary in meta.chunks:
		if not byc.has(e.chunk): byc[e.chunk] = []
		byc[e.chunk].append(e)
	var get_ := func(q: Array) -> PackedByteArray: return raw.slice(int(q[0]), int(q[0]) + int(q[1]))
	var i := 0; var lod_tris := 0
	for c: String in byc:
		if swap and not swaps(c): continue
		var mesh := ArrayMesh.new(); var names: Array[String] = []
		for e: Dictionary in byc[c]:
			var a := []; a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = get_.call(e.pos).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = get_.call(e.nrm).to_vector3_array(); a[Mesh.ARRAY_TEX_UV] = get_.call(e.uv).to_vector2_array()
			var tint: PackedByteArray = get_.call(e.tint)
			if swap: print("  ", c, " ", e.kind, " recolored corners ", swapped(tint))
			var col := PackedColorArray(); col.resize(tint.size() / 4)
			for k in col.size(): col[k] = Color8(tint[k * 4], tint[k * 4 + 1], tint[k * 4 + 2], tint[k * 4 + 3])
			a[Mesh.ARRAY_COLOR] = col; a[Mesh.ARRAY_INDEX] = get_.call(e.idx).to_int32_array(); var flags := 0
			a[Mesh.ARRAY_CUSTOM0] = get_.call(e.data); flags |= Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			if e.has("uv2"):
				var q2: PackedVector2Array = get_.call(e.uv2).to_vector2_array(); var kk := float(meta.H) / rows
				for z in q2.size(): q2[z].y *= kk
				a[Mesh.ARRAY_TEX_UV2] = q2
			if e.has("light"): a[Mesh.ARRAY_CUSTOM1] = get_.call(e.light); flags |= Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
			var lods := {}
			if e.kind == "prop" and not c.begins_with("creek"): # the banks have to fit the lawns, however far away
				var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "", flags); im.generate_lods(60.0, 25.0, [])
				for q in im.get_surface_lod_count(0): lods[im.get_surface_lod_size(0, q)] = im.get_surface_lod_indices(0, q); lod_tris += im.get_surface_lod_indices(0, q).size() / 3 if q == 2 else 0
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods, flags)
			var path: String = {"wall": "res://maps/%s/world.tres" % name_, "prop": "res://textures/props.tres", "sign": "res://textures/signs.tres", "leaf": "res://textures/leaves.tres", "glass": "res://textures/glass.tres", "water": "res://textures/water.tres"}[e.kind]
			mesh.surface_set_material(mesh.get_surface_count() - 1, load(path)); names.append(e.kind); total += int(e.tris)
		mesh.resource_name = c; ResourceSaver.save(mesh, "res://maps/%s/%s%s.res" % [name_, c, "_other" if swap else ""], ResourceSaver.FLAG_COMPRESS); i += 1
	print(i, " pieces, ", total, " triangles, small things at the third detail level: ", lod_tris)
func solids() -> void:
	var s := MapSolids.new(); s.boxes = FileAccess.get_file_as_bytes(A + "out/" + name_ + ".solids").to_float32_array()
	var list := PackedFloat32Array()
	for q: Array in meta.panes:
		for v: float in q: list.append(v)
	s.panes = list
	for q: Array in meta.get("hulls", []):
		var first := s.corners.size(); var v: Array = q[2]
		for k in range(0, v.size(), 3): s.corners.append(Vector3(v[k], v[k + 1], v[k + 2]))
		s.pieces.append_array(PackedInt32Array([first, v.size() / 3, int(q[0]), int(q[1])]))
	print("solid boxes ", s.count(), " pieces ", s.piece_count(), " windows ", s.pane_count(), " save ", ResourceSaver.save(s, "res://maps/%s/solids.res" % name_, ResourceSaver.FLAG_COMPRESS))
func blob(k: String) -> PackedByteArray: return raw_things.slice(int(what.blobs[k][0]), int(what.blobs[k][0]) + int(what.blobs[k][1])) if what.blobs.has(k) else PackedByteArray()
func keep(r: Resource, file: String) -> Resource: var path := "res://maps/%s/%s.res" % [name_, file]; print("saved ", file, " ", error_string(ResourceSaver.save(r, path, ResourceSaver.FLAG_COMPRESS))); return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
# What can break, what it looks like, the light behind it, and the vehicles. "only": just the hit boxes, the looks stay as they were
func things(root: GameMap, only: bool) -> void:
	if what.is_empty(): return
	var p := MapProps.new(); p.kinds = PackedStringArray(what.kinds); p.things = blob("things").to_float32_array(); p.boxes = blob("boxes").to_float32_array(); root.props = keep(p, "props")
	root.pieces_path = "res://maps/%s/pieces.res" % name_; root.bare_path = "res://maps/%s/bare.res" % name_; var v := MapVehicles.new(); var q: Dictionary = what.vehicles
	for k: float in q.kinds: v.kinds.append(int(k))
	for k: float in q.places: v.places.append(k)
	for a: Array in q.solids: v.solids.append(PackedInt32Array(a.map(func(k: float) -> int: return int(k))))
	for a: Array in q.get("panes", []): v.panes.append(PackedInt32Array(a.map(func(k: float) -> int: return int(k))))
	if only:
		var was := "res://maps/%s/vehicles.res" % name_
		if ResourceLoader.exists(was): var o: MapVehicles = load(was); v.surfaces = o.surfaces; v.parts = o.parts
		root.vehicles = keep(v, "vehicles"); print("things ", p.count(), " vehicles ", v.count()); return
	v.surfaces = PackedStringArray(q.surfaces)
	for a: Dictionary in q.parts: v.parts.append({"car": int(a.car), "surface": int(a.surface), "runs": PackedInt32Array(a.runs.map(func(k: float) -> int: return int(k))), "index": blob(a.index).to_int32_array()})
	root.vehicles = keep(v, "vehicles")
	var e := MapPieces.new(); e.surfaces = PackedStringArray(what.surfaces); e.looks = PackedInt32Array(what.looks.map(func(k: float) -> int: return int(k))); e.runs = blob("runs").to_int32_array(); e.things = blob("pieces").to_int32_array(); e.corners = blob("pos").to_vector3_array(); e.normals = blob("nrm").to_vector3_array(); e.uvs = blob("uv").to_vector2_array(); e.colors = blob("tint"); e.other_colors = blob("tint"); e.info = blob("data"); e.light = blob("light"); e.triangles = blob("triangles").to_int32_array(); e.first_triangle = blob("first_triangle").to_int32_array(); keep(e, "pieces")
	var b := MapBareLight.new(); var img := Image.create_from_data(int(meta.W) / 2, rows / 2, false, Image.FORMAT_RGBA8, blob("bare")); squash(img, true); b.light = ImageTexture.create_from_image(img); b.cells_across = int(meta.W) / 4; b.cells_down = rows / 4; b.surfaces = PackedStringArray(what.bare_surfaces)
	var c := blob("cells").to_int32_array(); var o := blob("corners").to_int32_array(); var i := 0; var k := 0
	for t in p.count():
		b.first_cell.append(b.cells.size()); b.first_corner.append(b.corners.size()); b.first_lamp_cell.append(0)
		while i < c.size() and c[i] == t: b.cells.append(c[i + 1]); i += 2
		while k < o.size() and o[k] == t: b.corners.append_array(o.slice(k + 1, k + 5)); k += 5
	b.first_cell.append(b.cells.size()); b.first_corner.append(b.corners.size()); b.first_lamp_cell.append(0); keep(b, "bare"); print("things ", p.count(), " corners ", e.corners.size(), " vehicles ", v.count(), " shadow cells ", b.cells.size(), " corners of others ", b.corners.size() / 4)
func extras(only := false) -> void:
	var root := GameMap.new(); root.name = name_.capitalize().replace(" ", ""); root.display_name = title if title != "" else name_.capitalize(); root.solids = load("res://maps/%s/solids.res" % name_); things(root, only); root.water = meta.get("water", -1000.0); for q: Array in meta.get("pools", []): root.pools.append_array(PackedFloat32Array(q))
	root.homes_alike = meta.get("alike", false); root.lookouts = meta.get("lookouts", 0.0)
	for q: Array in meta.get("crossings", []): root.crossings.append(Vector3(q[0], q[1], q[2]))
	for q: Array in meta.get("creek", []): root.creek.append(Vector2(q[0], q[1]))
	if not root.creek.is_empty(): root.background = "suburb"
	for q: Array in meta.get("wet", []):
		for k in 4: root.wet.append(Vector2(q[k * 2], q[k * 2 + 1]))
		root.wet_deep.append(int(q[8]))
	var own := func(n: Node, p: Node) -> void: p.add_child(n); n.owner = root
	var look := MapLook.new(); look.name = "Look"; var lown := func(n: Node, p: Node) -> void: p.add_child(n); n.owner = look
	var done := {}
	for e: Dictionary in meta.chunks:
		if done.has(e.chunk): continue
		done[e.chunk] = true
		var m := MeshInstance3D.new(); m.name = String(e.chunk); m.mesh = load("res://maps/%s/%s.res" % [name_, e.chunk]); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if String(e.chunk).ends_with("_in"): m.visibility_range_end = 60.0
		if swaps(String(e.chunk)): look.other_side[String(e.chunk)] = load("res://maps/%s/%s_other.res" % [name_, e.chunk])
		lown.call(m, look)
	for g: String in ["RedSpawns", "RedSpawns2", "RedSpawns3", "BlueSpawns", "BlueSpawns2", "BlueSpawns3", "HealthPacks"]:
		var n := Node3D.new(); n.name = g; own.call(n, root); var k := 1
		for q: Array in meta.spots.get(g, []):
			var mk := Marker3D.new(); mk.name = "%s%s%d" % [g.rstrip("s23"), ("" if g.ends_with("s") else g.right(1) + "_"), k]; k += 1; mk.position = Vector3(q[0], q[1], q[2]); mk.rotation.y = q[3]; own.call(mk, n)
	var ds := Node3D.new(); ds.name = "Doors"; own.call(ds, root); var kk := 1
	for q: Dictionary in meta.doors:
		var d := MapDoor.new(); d.name = "Door%d" % kk; kk += 1; d.position = Vector3(q.p[0], q.p[1], q.p[2]); d.rotation.y = q.yaw; d.width = q.w; d.height = q.h; d.double = q.double; d.style = ["wood", "front", "glass", "swing", "metal"].find(q.style) as MapDoor.Style; d.color = Color(q.color); d.keeps_out = int(q.out); d.hinge_right = bool(q.get("right", false)); own.call(d, ds)
	var sun := DirectionalLight3D.new(); sun.name = "Sun"; var to := Vector3(meta.sun[0], meta.sun[1], meta.sun[2]); sun.basis = Basis.looking_at(-to, Vector3.UP); var c := Color(meta.sunc[0], meta.sunc[1], meta.sunc[2]); var e := maxf(c.r, maxf(c.g, c.b)); sun.light_energy = e; sun.light_color = Color(c.r / e, c.g / e, c.b / e).linear_to_srgb()
	sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; sun.directional_shadow_max_distance = 45.0; sun.shadow_bias = 0.05; sun.shadow_normal_bias = 1.2; sun.shadow_blur = 1.0; lown.call(sun, look)
	var we := WorldEnvironment.new(); we.name = "Sky"; var env := Environment.new(); env.background_mode = Environment.BG_SKY; var sky := Sky.new(); var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/sky.gdshader"); sm.set_shader_parameter("clouds", load("res://textures/clouds.png")); sky.sky_material = sm; sky.radiance_size = Sky.RADIANCE_SIZE_32; sky.process_mode = Sky.PROCESS_MODE_QUALITY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color.WHITE; env.ambient_light_energy = 0.35; env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_exposure = 1.0; env.tonemap_white = 3.2
	env.fog_enabled = true; env.fog_light_color = Color(0.70, 0.79, 0.88); env.fog_density = 0.0012; env.fog_sky_affect = 0.0; env.fog_sun_scatter = 0.0; env.adjustment_enabled = true; env.adjustment_contrast = 1.07; env.adjustment_saturation = 1.14; we.environment = env; lown.call(we, look)
	if root.background == "suburb": sm.set_shader_parameter("smoke", 1.0) # there has been fighting around here for a while
	for q: Array in meta.get("smolder", []): # x, y, z, how wide, how high
		var card := MeshInstance3D.new(); card.name = "Smolder%d" % look.get_child_count(); var quad := QuadMesh.new(); var thin := ShaderMaterial.new(); thin.shader = load("res://shaders/smolder.gdshader"); thin.set_shader_parameter("number", fposmod(q[0] * 1.7 + q[2] * 0.9, 9.0))
		quad.center_offset = Vector3(0, 0.5, 0); quad.material = thin; card.mesh = quad; card.position = Vector3(q[0], q[1], q[2]); card.scale = Vector3(q[3], q[4], q[3]); card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; card.extra_cull_margin = q[4] * 0.6; lown.call(card, look)
	look.air_up = load("res://maps/%s/air_up.res" % name_); look.air_down = load("res://maps/%s/air_down.res" % name_); look.air_min = Vector3(meta.probe.min[0], meta.probe.min[1], meta.probe.min[2]); look.air_size = Vector3(meta.probe.size[0], meta.probe.size[1], meta.probe.size[2])
	var ls := PackedScene.new(); ls.pack(look)
	if not only: ResourceSaver.save(ls, "res://maps/%s/look.tscn" % name_)
	look.free(); root.look_path = "res://maps/%s/look.tscn" % name_
	if name_ == "city": view = PackedFloat32Array([-15.5, 6.2, 3.4, 2, 1.6, -6.0])
	root.view_from = Vector3(view[0], view[1], view[2]); root.view_to = Vector3(view[3], view[4], view[5])
	get_root().add_child(root)
	for team in 2:
		var t := Time.get_ticks_msec(); var p := "res://maps/%s/walk_%s.res" % [name_, ["red", "blue"][team]]
		var nav := BotNav.bake(root, team); ResourceSaver.save(nav, p, ResourceSaver.FLAG_COMPRESS); root.walk_maps.append(load(p)); print("walk map ", team, " polygons ", nav.get_polygon_count(), " in ", Time.get_ticks_msec() - t, " ms")
	if not root.wet_deep.is_empty():
		var no_room: Array[PackedVector2Array] = []
		for q: Array in meta.get("no_room", []): no_room.append(PackedVector2Array(range(0, q.size(), 2).map(func(k: int) -> Vector2: return Vector2(q[k], q[k + 1]))))
		for deep in 2:
			var p := "res://maps/%s/walk_%s.res" % [name_, ["wade", "swim"][deep]]; var nav := BotNav.bake_water(root, deep, no_room); ResourceSaver.save(nav, p, ResourceSaver.FLAG_COMPRESS); root.water_maps.append(load(p)); print("water map ", deep, " polygons ", nav.get_polygon_count(), " places without room ", no_room.size())
	get_root().remove_child(root); for kid in root.get_children(): if kid.name == "Built": root.remove_child(kid); kid.free()
	var ps := PackedScene.new(); ps.pack(root); print("scene saved ", ResourceSaver.save(ps, "res://maps/%s.tscn" % name_)); root.free()
