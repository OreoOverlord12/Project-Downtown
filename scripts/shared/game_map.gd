class_name GameMap
extends Node3D
## The root of every map. A map needs:
##   - MapBlock nodes for everything solid (or a list of solid boxes, for generated maps)
##   - a node called "RedSpawns" and one called "BlueSpawns", with Marker3D children. A team
##     can have more houses to start from: "RedSpawns2", "RedSpawns3" and so on
##   - a node called "HealthPacks" with Marker3D children (optional)
##   - MapDoor nodes wherever there should be a door (optional)
## Blue arrow on a marker = the opposite of the way the player will face.

const CHUNK := 24.0
const POOL := 8

@export var display_name := "Map"
@export var solids: MapSolids
## What can break. Leave empty for a map where nothing does.
@export var props: MapProps
## Parked cars and the like. Their hit boxes are among the solids.
@export var vehicles: MapVehicles
## No house is the main one: people start from any of theirs that's safe right now, see HomePicker.
@export var homes_alike := false
## What it sounds like all around when nobody shoots, see MapSounds.
@export var background := "street"
## How high the water stands. Everything that lies lower is under it: people wade, and swim where it's deep.
@export var water := -1000.0
## Pools, with water that stands higher than the rest of it. Eight numbers each: the middle of the surface x y z, half its size
## x and z, turn (yaw), whether it's round, and how deep it is.
@export var pools := PackedFloat32Array()
## Where the water is, for bots: four corners (x and z) for every piece of it, from bank to bank, and whether it's too
## deep to stand there.
@export var wet := PackedVector2Array()
@export var wet_deep := PackedByteArray()
## Where one can get across it, also for bots: the middle of every shallow spot and of every bridge, and the middle of the
## creek as a line (x and z).
@export var crossings := PackedVector3Array()
@export var creek := PackedVector2Array()
## So many of the bots, 0 to 1, like to watch from upstairs.
@export var lookouts := 0.0
## Where bots can walk, worked out in advance (red, then blue). Leave empty to have the
## game work it out when the match starts.
@export var walk_maps: Array[NavigationMesh] = []
## The same for the water: where bots wade, and where they swim. Leave empty to have them take the pieces above as they are.
@export var water_maps: Array[NavigationMesh] = []

## The picture of the map, for maps where that is a separate file. Servers leave it out.
@export_file("*.tscn") var look_path := ""
## How the things that break look, for maps with such things. Servers leave it out too.
@export_file("*.res") var pieces_path := ""
## And the light behind them.
@export_file("*.res") var bare_path := ""
## What you see before your first spawn: from where, and looking at what.
@export var view_from := Vector3(-6, 17, 24)
@export var view_to := Vector3(0, 1, 0)

var _built := false
var _surfaces: Dictionary[RID, PackedInt32Array] = {} ## which boxes each body is made of
var _vehicle_of := {} ## number of a box in "solids" -> the vehicle it's part of
var _shape_of := {} ## and -> its shape, for those that belong to vehicles
var _wrecks := {} ## vehicle -> [transform, size] of its first box as it was, while it's a wreck


func _ready() -> void:
	build()


## Adds everything there is to see. Only the player's own game does this.
func load_look() -> void:
	if look_path != "":
		add_child((load(look_path) as PackedScene).instantiate())
	else:
		MapLook.plain_air()


## People and doors take their light from this map from now on.
func light() -> void:
	for n in get_children():
		if n is MapLook:
			(n as MapLook).light_the_air()


## The OpenGL fallback (for PCs without Vulkan) shows light brighter, so tone it down there.
func match_brightness() -> void:
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		return
	for n in find_children("*", "DirectionalLight3D", true, false):
		(n as DirectionalLight3D).light_energy *= 0.62
	for n in find_children("*", "WorldEnvironment", true, false):
		(n as WorldEnvironment).environment.ambient_light_energy *= 0.75


## Swaps the editor-friendly blocks for fast, solid boxes.
func build() -> void:
	if _built:
		return
	_built = true
	var blocks: Array[MapBlock] = []
	_collect(self, blocks)
	var solid := Node3D.new()
	solid.name = "Built"
	add_child(solid)
	for b in blocks:
		var xf := global_transform.affine_inverse() * b.global_transform
		var clip := b.style == MapBlock.Style.INVISIBLE
		var body := StaticBody3D.new()
		body.collision_layer = GameConst.LAYER_CLIP if clip else GameConst.LAYER_WORLD | GameConst.LAYER_FIXED
		body.collision_mask = 0
		body.transform = xf
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = b.size
		shape.shape = box
		body.add_child(shape)
		if not clip:
			var mesh := MeshInstance3D.new()
			var box_mesh := BoxMesh.new()
			box_mesh.size = b.size
			mesh.mesh = box_mesh
			mesh.material_override = b.material
			body.add_child(mesh)
		solid.add_child(body)
	for b in blocks:
		b.get_parent().remove_child(b)
		b.queue_free()
	if solids != null:
		_build_solids(solid)


func _collect(node: Node, out: Array[MapBlock]) -> void:
	for child in node.get_children():
		if child is MapBlock:
			out.append(child)
		_collect(child, out)


## Generated maps: group the boxes by area, so looking for collisions stays fast.
func _build_solids(parent: Node3D) -> void:
	var bodies: Dictionary[Vector3i, StaticBody3D] = {}
	for i in solids.count():
		var xf := solids.transform_of(i)
		var layer := solids.layer_of(i)
		if layer == GameConst.LAYER_BUSH:
			continue # see get_bushes
		var body := _body_for(bodies, xf.origin, layer, parent)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = solids.half_of(i) * 2.0
		shape.shape = box
		shape.transform = xf
		body.add_child(shape)
		_surfaces[body.get_rid()].append(i)
		_shape_of[i] = shape
	for k in solids.piece_count():
		var corners := solids.corners_of(k)
		var middle := Vector3.ZERO
		for c in corners:
			middle += c / corners.size()
		var body := _body_for(bodies, middle, solids.layer_of_piece(k), parent)
		var shape := CollisionShape3D.new()
		var piece := ConvexPolygonShape3D.new()
		for j in corners.size():
			corners[j] -= middle
		piece.points = corners
		shape.shape = piece
		shape.position = middle
		body.add_child(shape)
		_surfaces[body.get_rid()].append(solids.count() + k)


func _body_for(bodies: Dictionary[Vector3i, StaticBody3D], at: Vector3, layer: int, parent: Node3D) -> StaticBody3D:
	var key := Vector3i(floori(at.x / CHUNK), floori(at.z / CHUNK), layer)
	var body: StaticBody3D = bodies.get(key)
	if body == null:
		body = StaticBody3D.new()
		body.collision_layer = layer | (GameConst.LAYER_FIXED if layer == GameConst.LAYER_WORLD else 0)
		body.collision_mask = 0
		bodies[key] = body
		parent.add_child(body)
		_surfaces[body.get_rid()] = PackedInt32Array()
	return body


## The vehicle that box of that body is part of, or -1.
func vehicle_at(body: RID, part: int) -> int:
	if vehicles == null or not _surfaces.has(body):
		return -1
	if _vehicle_of.is_empty():
		for i in vehicles.count():
			for k in vehicles.solids[i]:
				_vehicle_of[k] = i
	var list: PackedInt32Array = _surfaces[body]
	return _vehicle_of.get(list[part], -1) if part >= 0 and part < list.size() else -1


func is_wreck(i: int) -> bool:
	return _wrecks.has(i)


## A vehicle that blew up is only a low pile: one box for that instead of all of its own. Or back again, for a new
## match. The server and every player's game do this each for their own copy of the map.
func set_wreck(i: int, wrecked: bool) -> void:
	if vehicles == null or wrecked == _wrecks.has(i) or i < 0 or i >= vehicles.count():
		return
	var list := vehicles.solids[i]
	var first: CollisionShape3D = _shape_of.get(list[0])
	if first == null:
		return
	var box := first.shape as BoxShape3D
	if wrecked:
		_wrecks[i] = [first.transform, box.size]
		var pile := vehicles.wreck_room(i)
		var xf := vehicles.place(i)
		first.transform = Transform3D(xf.basis, xf * pile.get_center())
		box.size = pile.size
	else:
		first.transform = _wrecks[i][0]
		box.size = _wrecks[i][1]
		_wrecks.erase(i)
	for k in range(1, list.size()):
		(_shape_of[list[k]] as CollisionShape3D).disabled = wrecked


## What a hit box is made of, for sounds and bullet marks.
func surface_at(body: RID, part: int) -> int:
	if solids == null or not _surfaces.has(body):
		return MapSolids.Surface.CONCRETE
	var list: PackedInt32Array = _surfaces[body]
	return solids.surface_of(list[part]) if part < list.size() else MapSolids.Surface.CONCRETE


## Every spot where somebody of this team can start, those in the main house first.
func get_spawns(team: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for home in get_homes(team):
		out.append_array(home)
	return out


## The same, house by house. The first one is the main house.
func get_homes(team: int) -> Array[Array]:
	var out: Array[Array] = []
	var group := "RedSpawns" if team == GameConst.TEAM_RED else "BlueSpawns"
	while get_node_or_null(group + (str(out.size() + 1) if out.size() > 0 else "")) != null:
		out.append(_markers(group + (str(out.size() + 1) if out.size() > 0 else "")))
	return out


## The insides of all bushes and hedges: boxes around their own middle.
func get_bushes() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	if solids != null:
		for i in solids.count():
			if solids.layer_of(i) == GameConst.LAYER_BUSH:
				out.append(solids.transform_of(i) * Transform3D(Basis.from_scale(solids.half_of(i)), Vector3.ZERO))
	return out


func get_health_packs() -> Array[Transform3D]:
	return _markers("HealthPacks")


## One entry for every health pack, with all the spots it can be at. In a house that's one in every room. The ones outside
## always are at the same spot.
func get_health_places() -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	var plan := MapPlan.of(scene_file_path)
	if plan == null or plan.health_spots.is_empty():
		for t in get_health_packs():
			out.append(PackedVector3Array([t.origin]))
		return out
	var by_home: Dictionary[int, PackedVector3Array] = {}
	for i in plan.health_spots.size():
		var home := plan.health_homes[i]
		if not by_home.has(home):
			by_home[home] = PackedVector3Array()
		by_home[home].append(plan.health_spots[i])
	for home in by_home:
		out.append(by_home[home])
	return out


func get_doors() -> Array[MapDoor]:
	var out: Array[MapDoor] = []
	for n in find_children("*", "MapDoor", true, false):
		out.append(n)
	return out


## Tells the collision world about all doors. The server and every player do this in the
## same order, so door number 3 is the same door for everyone.
func add_doors(world: SimWorld) -> void:
	var doors := get_doors()
	for i in doors.size():
		var d := doors[i]
		world.add_door(i + 1, d.global_transform, d.width, d.height, d.style, d.keeps_out)


## The same for all windows, and it learns where the bushes and the water are.
func add_windows(world: SimWorld) -> void:
	world.water = water
	world.pools.clear()
	for o in range(0, pools.size(), POOL):
		world.add_pool(Vector3(pools[o], pools[o + 1], pools[o + 2]), Vector2(pools[o + 3], pools[o + 4]), pools[o + 5], pools[o + 6] > 0.5, pools[o + 7])
	world.bushes.clear()
	for b in get_bushes():
		world.bushes.append(b.affine_inverse())
	if solids == null:
		return
	var v := solids.panes
	for i in solids.pane_count():
		var o := i * MapSolids.PANE
		world.add_pane(i + 1, Vector3(v[o], v[o + 1], v[o + 2]), v[o + 3], v[o + 4], v[o + 5], int(v[o + 8]))


## And for everything else that breaks.
func add_props(world: SimWorld) -> void:
	if props == null:
		return
	for i in props.count():
		world.add_prop(i + 1, props, i)
	for p in world.props:
		for below: int in [p.stands_on, p.also_on]:
			if below > 0:
				world.get_prop(below).carries.append(p.id)


func _markers(group: String) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var node := get_node_or_null(group)
	if node != null:
		for child in node.get_children():
			if child is Node3D:
				out.append((child as Node3D).global_transform)
	return out


## A fingerprint of the map, so two players with different versions get a clear message
## instead of walking through walls. Uses whole numbers only: Windows and Linux don't always
## round decimals the same way, and they must agree here.
func fingerprint() -> int:
	var items: Array[String] = []
	for node in find_children("*", "StaticBody3D", true, false):
		var shape := (node as StaticBody3D).get_child(0) as CollisionShape3D
		if shape != null and shape.shape is BoxShape3D and not _surfaces.has((node as StaticBody3D).get_rid()):
			var t := (node as StaticBody3D).global_transform
			items.append("b" + _coarse(t.origin) + _coarse(t.basis.x) + _coarse(t.basis.y) + _coarse((shape.shape as BoxShape3D).size))
	for team in 2:
		for t in get_spawns(team):
			items.append("s%d" % team + _coarse(t.origin))
	for t in get_health_packs():
		items.append("h" + _coarse(t.origin))
	for d in get_doors():
		items.append("d" + _coarse(d.global_position) + _coarse(Vector3(d.width, d.height, d.style)) + str(d.keeps_out))
	items.sort()
	var out := "|".join(items).hash()
	if water > -999.0:
		out ^= floori(water * 50.0 + 0.31) * 7919
	if not pools.is_empty():
		out ^= pools.to_byte_array().hex_encode().hash()
	if solids != null:
		out ^= solids.boxes.to_byte_array().hex_encode().hash()
		out ^= solids.panes.to_byte_array().hex_encode().hash()
		if solids.piece_count() > 0:
			out ^= solids.corners.to_byte_array().hex_encode().hash()
			out ^= solids.pieces.to_byte_array().hex_encode().hash()
	if props != null:
		out ^= props.things.to_byte_array().hex_encode().hash()
		out ^= props.boxes.to_byte_array().hex_encode().hash()
		out ^= "|".join(props.kinds).hash()
	return out & 0x7FFFFFFF


## 2 cm steps, shifted so that round numbers never sit on the edge between two steps.
static func _coarse(v: Vector3) -> String:
	return " %d %d %d" % [floori(v.x * 50.0 + 0.31), floori(v.y * 50.0 + 0.31), floori(v.z * 50.0 + 0.31)]
