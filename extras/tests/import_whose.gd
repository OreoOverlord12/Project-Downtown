extends SceneTree
# Takes what extras/map/whose.py found out into maps/city/bare.res: whose shadow every spot of the light map is, and the light
# without the lamps that can break.   godot --headless --path . --script res://extras/tests/import_whose.gd
const IN := "/tmp/lm/"
const PATH := "res://maps/city/bare.res"
func lists(rows: Array, things: int) -> Array:
	var cells := PackedInt32Array(); var first := PackedInt32Array(); var k := 0
	for i in things:
		first.append(cells.size())
		while k < rows.size() and int(rows[k][0]) == i: cells.append(int(rows[k][1])); k += 1
	first.append(cells.size()); return [cells, first]
func _initialize() -> void:
	var bare: MapBareLight = load(PATH); var pieces: MapPieces = load("res://maps/city/pieces.res"); var things := pieces.things.size() / 4; var whose: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(IN + "whose.json"))
	var a := lists(whose.shadow, things); print("shadow cells ", bare.cells.size(), " -> ", a[0].size()); bare.cells = a[0]; bare.first_cell = a[1]; a = lists(whose.lamp, things); print("lamp cells ", a[0].size()); bare.lamp_cells = a[0]; bare.first_lamp_cell = a[1]
	# the light without lamps. Only what is close to one of them is kept, so the file stays small
	var img := Image.load_from_file(IN + "dark.png"); img.convert(Image.FORMAT_RGBA8); var keep := Image.create(img.get_width() / 8, img.get_height() / 8, false, Image.FORMAT_L8)
	for y in img.get_height(): for x in img.get_width(): if img.get_pixel(x, y).a > 0.5: for dy in [-1, 0, 1]: for dx in [-1, 0, 1]: keep.set_pixel(clampi(x / 8 + dx, 0, keep.get_width() - 1), clampi(y / 8 + dy, 0, keep.get_height() - 1), Color.WHITE)
	for y in img.get_height(): for x in img.get_width(): var c := img.get_pixel(x, y); c.a = 1.0; img.set_pixel(x, y, c if keep.get_pixel(x / 8, y / 8).r > 0.5 else Color.BLACK)
	print("compressed: ", img.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_GENERIC) == OK); bare.dark = ImageTexture.create_from_image(img)
	# furniture that gets light from them. It joins the corners that change anyway
	var new_ := {}; var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(IN + "lamp_corners.json")); var light := {}
	for r: Array in data.rows:
		var name_: String = data.surfaces[int(r[1])]; if name_ not in bare.surfaces: bare.surfaces.append(name_)
		if not light.has(name_): light[name_] = (load("res://maps/city/%s.res" % name_.get_slice("/", 0)) as ArrayMesh).surface_get_arrays(int(name_.get_slice("/", 1)))[Mesh.ARRAY_CUSTOM1].to_int32_array()
		var old: int = light[name_][int(r[2])]; new_.get_or_add(int(r[0]), {})[Vector2i(bare.surfaces.find(name_), int(r[2]))] = [old, (old & ~0xFFFFFF) | int(r[3]) | int(r[4]) << 8 | int(r[5]) << 16]
	var corners := PackedInt32Array(); var first := PackedInt32Array(); var before := bare.corners.size() / 4
	for i in things:
		first.append(corners.size()); var mine: Dictionary = new_.get(i, {})
		for k in range(bare.first_corner[i], bare.first_corner[i + 1], 4): if not mine.has(Vector2i(bare.corners[k], bare.corners[k + 1])): corners.append_array(bare.corners.slice(k, k + 4))
		for q: Vector2i in mine: corners.append_array([q.x, q.y, mine[q][0], mine[q][1]])
	first.append(corners.size()); bare.corners = corners; bare.first_corner = first; print("corners ", before, " -> ", corners.size() / 4, "; saved: ", ResourceSaver.save(bare, PATH, ResourceSaver.FLAG_COMPRESS) == OK); quit()
