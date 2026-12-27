extends SceneTree
# Finds the parked cars, the truck and the bus of the city in its meshes and hit boxes, and writes maps/city/vehicles.res.
#   godot --headless --path . --script res://extras/tests/import_vehicles.gd
# Run it again after the city's meshes changed. Where they stand is the same as in extras/map/city.py.

const G := 0.12 ## the height of the pavement
## In the measures of one half of the city; the other half is the same, turned around. kind, x, y, z, yaw in degrees.
const BOTH: Array = [["sedan", -35.95, 0.0, -22.0, 0.0], ["hatch", -35.95, 0.0, -15.4, 0.0], ["suv", -35.95, 0.0, 15.8, 0.0], ["pickup", -35.95, 0.0, 23.4, 0.0],
	["hatch", -31.05, 0.0, -25.4, 180.0], ["sedan", -31.05, 0.0, -13.4, 180.0], ["sedan", -31.05, 0.0, 12.8, 180.0], ["suv", -31.05, 0.0, 21.0, 180.0],
	["pickup", -22.8, G, -28.55, 88.0], ["hatch", 17.6, G, -28.6, -92.0]]
const FIRST: Array = [["truck", -16.8, 0.0, -3.15, -90.0], ["sedan", -8.6, 0.0, -3.35, -90.0], ["suv", 8.6, 0.0, -3.35, -90.0], ["sedan", 22.4, 0.0, -3.35, -90.0]]
const SECOND: Array = [["bus", -18.2, 0.0, -3.05, -90.0], ["hatch", -6.6, 0.0, -3.35, -90.0], ["pickup", 9.2, 0.0, -3.35, -90.0], ["hatch", 20.4, 0.0, -3.35, -90.0]]
const KINDS: Array[String] = ["sedan", "hatch", "suv", "pickup", "truck", "bus"]


func _init() -> void:
	var out := MapVehicles.new()
	for half in 2:
		for row: Array in (FIRST if half == 0 else SECOND) + BOTH:
			var at := Vector3(row[1], row[2], row[3])
			var yaw: float = row[4]
			if half == 1:
				at = Vector3(-at.x, at.y, -at.z)
				yaw += 180.0
			out.kinds.append(KINDS.find(row[0]))
			out.places.append_array([at.x, at.y, at.z, deg_to_rad(yaw)])
	print("vehicles: ", out.count())
	_boxes(out)
	_meshes(out)
	var error := ResourceSaver.save(out, "res://maps/city/vehicles.res", ResourceSaver.FLAG_COMPRESS)
	print("saved ", error)
	quit(0 if error == OK else 1)


func _which(out: MapVehicles, point: Vector3, more: float) -> int:
	for i in out.count():
		var box := out.room(i)
		var at := out.place(i).affine_inverse() * point
		if box.grow(more).has_point(at):
			return i
	return -1


func _boxes(out: MapVehicles) -> void:
	var solids := load("res://maps/city/solids.res") as MapSolids
	for i in out.count():
		out.solids.append(PackedInt32Array())
	for k in solids.count():
		if solids.layer_of(k) != GameConst.LAYER_WORLD or not solids.surface_of(k) in [MapSolids.Surface.METAL, MapSolids.Surface.GLASS]:
			continue
		var i := _which(out, solids.transform_of(k).origin, 0.02)
		if i >= 0 and solids.half_of(k).x < 6.0:
			out.solids[i].append(k)
	for i in out.count():
		var want: int = {MapVehicles.Kind.TRUCK: 3, MapVehicles.Kind.BUS: 1}.get(int(out.kinds[i]), 4)
		if out.solids[i].size() != want:
			print("BAD boxes of vehicle ", i, " ", KINDS[out.kinds[i]], ": ", out.solids[i].size(), " instead of ", want)


func _meshes(out: MapVehicles) -> void:
	for name_ in ["cars0", "cars1"]:
		var mesh := load("res://maps/city/%s.res" % name_) as ArrayMesh
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var owner := PackedInt32Array()
			owner.resize(corners.size())
			owner.fill(-1)
			var mine: Array[PackedInt32Array] = []
			for i in out.count():
				mine.append(PackedInt32Array())
			var rest := 0
			var rest_box := AABB()
			for t in range(0, index.size(), 3):
				var middle := (corners[index[t]] + corners[index[t + 1]] + corners[index[t + 2]]) / 3.0
				var i := _which(out, middle, 0.04)
				if i < 0:
					rest_box = AABB(middle, Vector3.ZERO) if rest == 0 else rest_box.expand(middle)
					rest += 1
					continue
				for k in 3:
					var v := index[t + k]
					if owner[v] >= 0 and owner[v] != i:
						print("BAD a corner of two vehicles: ", owner[v], " and ", i)
					owner[v] = i
					mine[i].append(v)
			print(name_, "/", s, ": ", index.size() / 3, " triangles, ", rest, " of nothing that drives ", rest_box if rest > 0 else "")
			var surface := out.surfaces.size()
			out.surfaces.append("%s/%d" % [name_, s])
			for i in out.count():
				if mine[i].is_empty():
					continue
				var sorted := mine[i].duplicate()
				sorted.sort()
				var runs := PackedInt32Array()
				var place := {} ## corner of the big mesh -> its number among the vehicle's own
				var last := -10
				for v in sorted:
					if v == last:
						continue
					if v == last + 1:
						runs[runs.size() - 1] += 1
					else:
						runs.append_array([v, 1])
					last = v
					place[v] = place.size()
				var own := PackedInt32Array()
				own.resize(mine[i].size())
				for k in mine[i].size():
					own[k] = place[mine[i][k]]
				out.parts.append({"car": i, "surface": surface, "runs": runs, "index": own})
	for i in out.count():
		var tris := 0
		var runs := 0
		for part in out.parts:
			if part.car == i:
				tris += part.index.size() / 3
				runs += part.runs.size() / 2
		if tris < 500:
			print("BAD vehicle ", i, " has only ", tris, " triangles")
		if i < 3 or runs > 40:
			print("vehicle ", i, " ", KINDS[out.kinds[i]], ": ", tris, " triangles in ", runs, " runs")
