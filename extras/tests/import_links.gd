extends SceneTree
# Puts the chain-link fences on the map, and works out again where bots can walk. They aren't part of the city's meshes, so its
# light doesn't have to be made again. It can run any time: the old ones go first. Run import_shapes.gd before it.
#   godot --headless --path . --script res://extras/tests/import_links.gd -- [--walk=0]
const MAP := "res://maps/city.tscn"
const KIND := "chain_link"
const SIZE := Vector2(2.0, 2.1)
# Both sides of the little basketball court behind the stores: middle x z and turn. The other half of the map gets the same,
# turned around the middle. The way along the stores stays open.
const ON_ONE_SIDE: Array[Vector3] = [Vector3(5.35, -29.27, PI * 0.5), Vector3(5.35, -27.29, PI * 0.5), Vector3(12.1, -29.27, PI * 0.5), Vector3(12.1, -27.29, PI * 0.5)]
const FLOOR := 0.12
func arg(k: String, d: String) -> String:
	for x in OS.get_cmdline_user_args(): if x.begins_with("--" + k + "="): return x.get_slice("=", 1)
	return d
func _initialize() -> void: go.call_deferred()
func go() -> void:
	var map: GameMap = load(MAP).instantiate(); var p := map.props; var S := MapProps.STRIDE; var B := MapSolids.STRIDE; var things := PackedFloat32Array(); var boxes := PackedFloat32Array(); var kinds := p.kinds.duplicate()
	for i in p.count():
		if p.kind_of(i) == KIND: continue
		var some := p.boxes_of(i); var row := p.things.slice(i * S, i * S + S); row[12] = boxes.size() / B; boxes.append_array(p.boxes.slice(some.x * B, (some.x + some.y) * B)); things.append_array(row)
	if KIND not in kinds: kinds.append(KIND)
	for side in 2:
		for q in ON_ONE_SIDE:
			var at := Vector3(q.x, FLOOR, q.y) if side == 0 else Vector3(-q.x, FLOOR, -q.y); var yaw := wrapf(q.z + side * PI, -PI, PI); var first := boxes.size() / B
			boxes.append_array(PackedFloat32Array([at.x, at.y + SIZE.y * 0.5, at.z, SIZE.x * 0.5, SIZE.y * 0.5, 0.06, yaw, 0.0, GameConst.LAYER_CLIP, MapSolids.Surface.METAL])) # stops people
			boxes.append_array(PackedFloat32Array([at.x, at.y + SIZE.y * 0.5, at.z, SIZE.x * 0.5, SIZE.y * 0.5, 0.025, yaw, 0.0, GameConst.LAYER_PART, MapSolids.Surface.METAL])) # and this one bullets
			things.append_array(PackedFloat32Array([kinds.find(KIND), at.x, at.y, at.z, yaw, -SIZE.x * 0.5, 0.0, -0.04, SIZE.x * 0.5, SIZE.y, 0.04, -1.0, first, 2.0, -1.0]))
	print("%d things before, %d now" % [p.count(), things.size() / S]); p.kinds = kinds; p.things = things; p.boxes = boxes; print("saved: ", ResourceSaver.save(p, p.resource_path, ResourceSaver.FLAG_COMPRESS) == OK)
	if arg("walk", "1") == "1":
		get_root().add_child(map)
		for team in 2:
			var t := Time.get_ticks_msec(); var mesh := BotNav.bake(map, team); var path: String = map.walk_maps[team].resource_path; print("walk map %d: %d polygons, %d before, %d ms; saved: %s" % [team, mesh.get_polygon_count(), map.walk_maps[team].get_polygon_count(), Time.get_ticks_msec() - t, ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS) == OK])
	quit()
