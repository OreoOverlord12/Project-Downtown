extends SceneTree
# One-off generator for maps/test_yard.tscn

const B := preload("res://scripts/shared/map_block.gd")
var top: Node3D
var S := B.Style

func _initialize() -> void:
	top = Node3D.new()
	top.name = "TestYard"
	top.set_script(load("res://scripts/shared/game_map.gd"))
	top.display_name = "Test yard"
	var edge := group("Ground and edges")
	add(edge, "Ground", Vector3(0, -0.5, 0), Vector3(74, 1, 46), S.FLOOR)
	add(edge, "NorthWall", Vector3(0, 4.5, -22.5), Vector3(74, 9, 1), S.WALL)
	add(edge, "SouthWall", Vector3(0, 4.5, 22.5), Vector3(74, 9, 1), S.WALL)
	add(edge, "WestWall", Vector3(-36.5, 4.5, 0), Vector3(1, 9, 46), S.RED)
	add(edge, "EastWall", Vector3(36.5, 4.5, 0), Vector3(1, 9, 46), S.BLUE)
	add(edge, "SkyNorth", Vector3(0, 19.5, -22.5), Vector3(74, 21, 1), S.INVISIBLE)
	add(edge, "SkySouth", Vector3(0, 19.5, 22.5), Vector3(74, 21, 1), S.INVISIBLE)
	add(edge, "SkyWest", Vector3(-36.5, 19.5, 0), Vector3(1, 21, 46), S.INVISIBLE)
	add(edge, "SkyEast", Vector3(36.5, 19.5, 0), Vector3(1, 21, 46), S.INVISIBLE)
	add(edge, "SkyTop", Vector3(0, 30.5, 0), Vector3(74, 1, 46), S.INVISIBLE)

	# Everything below is made for red and copied, turned around, for blue.
	var red := group("Red side")
	var blue := group("Blue side")
	var m := func(n: String, p: Vector3, s: Vector3, st: int, r := Vector3.ZERO) -> void:
		add(red, n, p, s, st, r)
		var st2 := st
		if st == S.RED: st2 = S.BLUE
		elif st == S.BLUE: st2 = S.RED
		add(blue, n, Vector3(-p.x, p.y, -p.z), s, st2, Vector3(-r.x, r.y, -r.z))

	# Spawn room front wall with three doors
	m.call("BaseWall1", Vector3(-28, 2.5, -19.5), Vector3(0.6, 5, 5), S.RED)
	m.call("BaseWall2", Vector3(-28, 2.5, -7.75), Vector3(0.6, 5, 10.5), S.RED)
	m.call("BaseWall3", Vector3(-28, 2.5, 7.75), Vector3(0.6, 5, 10.5), S.RED)
	m.call("BaseWall4", Vector3(-28, 2.5, 19.5), Vector3(0.6, 5, 5), S.RED)
	m.call("Lintel1", Vector3(-28, 4.1, -15), Vector3(0.6, 1.8, 4), S.RED)
	m.call("Lintel2", Vector3(-28, 4.1, 0), Vector3(0.6, 1.8, 5), S.RED)
	m.call("Lintel3", Vector3(-28, 4.1, 15), Vector3(0.6, 1.8, 4), S.RED)
	m.call("SpawnScreen", Vector3(-30.6, 1.6, 0), Vector3(0.4, 3.2, 6), S.WALL)

	# Yard between the base and the middle
	m.call("LowWall1", Vector3(-21, 0.6, -5), Vector3(0.5, 1.2, 4), S.WALL)
	m.call("LowWall2", Vector3(-20, 0.6, 6.5), Vector3(0.5, 1.2, 4), S.WALL)
	m.call("BigBox", Vector3(-24, 0.9, 1.2), Vector3(1.8, 1.8, 1.8), S.CRATE, Vector3(0, 18, 0))
	m.call("Crate1", Vector3(-16.5, 0.6, -6.5), Vector3(1.2, 1.2, 1.2), S.CRATE, Vector3(0, -12, 0))
	m.call("Crate2", Vector3(-17.8, 0.6, -7), Vector3(1.2, 1.2, 1.2), S.CRATE, Vector3(0, 7, 0))
	m.call("Tower", Vector3(-12.5, 5, -7.5), Vector3(1.6, 10, 1.6), S.ACCENT)

	# Walls between the middle and the side lanes
	m.call("Divider1", Vector3(-16, 2, -11), Vector3(10, 4, 0.6), S.RED)
	m.call("Divider2", Vector3(-11, 2, 11), Vector3(8, 4, 0.6), S.RED)

	# Lookout with a ramp up from the base
	m.call("Lookout", Vector3(-17, 3.0, -19), Vector3(7, 0.4, 5.5), S.RED)
	m.call("LookoutLeg1", Vector3(-14.1, 1.4, -16.8), Vector3(0.6, 2.8, 0.6), S.WALL)
	m.call("LookoutLeg2", Vector3(-19.9, 1.4, -16.8), Vector3(0.6, 2.8, 0.6), S.WALL)
	m.call("LookoutFront", Vector3(-13.65, 3.7, -19.6), Vector3(0.3, 1.0, 4.3), S.RED)
	m.call("LookoutSide", Vector3(-16.2, 3.7, -16.4), Vector3(5.4, 1.0, 0.3), S.RED)
	ramp(m, "LookoutRamp", Vector3(-27.0, 0, -20), Vector3(-20.5, 3.2, -20), 3.2, S.RED)

	# Containers and crates in the far half of the same lane
	m.call("Container1", Vector3(-9.5, 1.3, 18.8), Vector3(6, 2.6, 2.6), S.RED)
	m.call("Container2", Vector3(-15.6, 1.3, 15.2), Vector3(2.6, 2.6, 6), S.RED)
	m.call("ContainerTop", Vector3(-9.0, 3.9, 19.2), Vector3(6, 2.6, 2.6), S.ACCENT, Vector3(0, 6, 0))
	m.call("LaneCrate1", Vector3(-3.4, 0.6, 14.2), Vector3(1.2, 1.2, 1.2), S.CRATE)
	m.call("LaneCrate2", Vector3(-4.7, 0.6, 14.3), Vector3(1.2, 1.2, 1.2), S.CRATE, Vector3(0, 5, 0))
	m.call("LaneCrate3", Vector3(-4.0, 1.8, 14.2), Vector3(1.2, 1.2, 1.2), S.CRATE, Vector3(0, 20, 0))
	m.call("LaneLowWall", Vector3(-20.5, 0.6, 16), Vector3(0.5, 1.2, 3.4), S.WALL)

	# Middle platform
	var mid := group("Middle")
	add(mid, "Platform", Vector3(0, 2.8, 0), Vector3(12, 0.4, 10), S.ACCENT)
	add(mid, "TopCrate1", Vector3(0.1, 3.6, 0.7), Vector3(1.2, 1.2, 1.2), S.CRATE, Vector3(0, 8, 0))
	add(mid, "TopCrate2", Vector3(-0.1, 3.6, -0.7), Vector3(1.2, 1.2, 1.2), S.CRATE, Vector3(0, 8, 0))
	m.call("Pillar1", Vector3(-5.5, 1.3, -4.5), Vector3(0.8, 2.6, 0.8), S.WALL)
	m.call("Pillar2", Vector3(-5.5, 1.3, 4.5), Vector3(0.8, 2.6, 0.8), S.WALL)
	m.call("UnderWall", Vector3(-2.6, 1.3, 0), Vector3(0.4, 2.6, 4.4), S.WALL)
	m.call("ParapetFront", Vector3(-5.85, 3.5, -2.0), Vector3(0.3, 1.0, 5.6), S.ACCENT)
	m.call("ParapetSide", Vector3(2.4, 3.5, -4.85), Vector3(6.4, 1.0, 0.3), S.ACCENT)
	ramp(m, "MidRamp", Vector3(-14.0, 0, 3), Vector3(-6.0, 3.0, 3), 3.0, S.RED)
	for i in 8:
		var h := 0.375 * (i + 1)
		m.call("Step%d" % (i + 1), Vector3(-3.0, h * 0.5, -9.0 + 0.25 + 0.5 * i), Vector3(2.6, h, 0.5), S.WALL)

	# A little shed with a door, and a low opening to crawl through
	m.call("ShedBack", Vector3(-24.6, 1.3, 14.5), Vector3(4, 2.6, 0.2), S.WALL)
	m.call("ShedWest", Vector3(-26.5, 1.3, 12.6), Vector3(0.2, 2.6, 3.6), S.WALL)
	m.call("ShedFront1", Vector3(-25.875, 1.3, 10.7), Vector3(1.45, 2.6, 0.2), S.WALL)
	m.call("ShedFront2", Vector3(-23.325, 1.3, 10.7), Vector3(1.45, 2.6, 0.2), S.WALL)
	m.call("ShedFrontTop", Vector3(-24.6, 2.35, 10.7), Vector3(1.1, 0.5, 0.2), S.WALL)
	m.call("ShedEast1", Vector3(-22.7, 1.3, 11.4), Vector3(0.2, 2.6, 1.2), S.WALL)
	m.call("ShedEast2", Vector3(-22.7, 1.3, 13.8), Vector3(0.2, 2.6, 1.2), S.WALL)
	m.call("ShedEastTop", Vector3(-22.7, 1.95, 12.6), Vector3(0.2, 1.3, 1.2), S.WALL)
	m.call("ShedRoof", Vector3(-24.6, 2.7, 12.6), Vector3(4.4, 0.2, 4.4), S.RED)
	var doors := group("Doors")
	for i in 2:
		var door := MapDoor.new()
		door.name = "Door%d" % (i + 1)
		door.width = 1.1
		door.height = 2.1
		door.position = Vector3(-24.6, 0, 10.7) * (1 if i == 0 else -1)
		door.rotation.y = 0.0 if i == 0 else PI
		doors.add_child(door)

	markers("RedSpawns", [-17.8, -16.3, -14.8, -13.3, 13.3, 14.8, 16.3, 17.8].map(func(z: float) -> Transform3D: return Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-33.8, 0.05, z))))
	markers("BlueSpawns", [-17.8, -16.3, -14.8, -13.3, 13.3, 14.8, 16.3, 17.8].map(func(z: float) -> Transform3D: return Transform3D(Basis(Vector3.UP, PI / 2), Vector3(33.8, 0.05, z))))
	markers("HealthPacks", [Vector3(0, 0, 0), Vector3(0, 0, -17), Vector3(0, 0, 17), Vector3(-25.5, 0, 10), Vector3(25.5, 0, -10)].map(func(p: Vector3) -> Transform3D: return Transform3D(Basis.IDENTITY, p)))

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 80.0
	sun.directional_shadow_split_1 = 0.22
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 2.2
	top.add_child(sun)
	var we := WorldEnvironment.new()
	we.name = "Sky"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color(0.27, 0.45, 0.70)
	mat.sky_horizon_color = Color(0.76, 0.83, 0.88)
	mat.ground_bottom_color = Color(0.35, 0.36, 0.38)
	mat.ground_horizon_color = Color(0.72, 0.77, 0.80)
	mat.sky_curve = 0.12
	mat.sun_angle_max = 12.0
	mat.sun_curve = 0.08
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.7
	env.ambient_light_color = Color(0.78, 0.82, 0.90)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 4.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.80, 0.86)
	env.fog_density = 0.0018
	env.fog_sky_affect = 0.0
	we.environment = env
	top.add_child(we)
	own(top)
	var ps := PackedScene.new()
	print("pack ", ps.pack(top))
	print("save ", ResourceSaver.save(ps, "res://maps/test_yard.tscn"))
	quit()

func own(n: Node) -> void:
	for c in n.get_children():
		c.owner = top
		own(c)

func group(n: String) -> Node3D:
	var g := Node3D.new()
	g.name = n
	top.add_child(g)
	return g

func add(parent: Node3D, n: String, pos: Vector3, size: Vector3, style: int, rot := Vector3.ZERO) -> void:
	var b := B.new()
	b.name = n
	b.size = size
	b.style = style
	b.position = pos
	b.rotation_degrees = rot
	parent.add_child(b)

func ramp(m: Callable, n: String, a: Vector3, b: Vector3, width: float, style: int) -> void:
	var t := 0.4
	var d := b - a
	var len := d.length()
	var ang := atan2(d.y, d.x)
	var nrm := Vector3(-sin(ang), cos(ang), 0)
	m.call(n, (a + b) * 0.5 - nrm * t * 0.5, Vector3(len, t, width), style, Vector3(0, 0, rad_to_deg(ang)))

func markers(n: String, list: Array) -> void:
	var g := group(n)
	var i := 1
	for t: Transform3D in list:
		var mk := Marker3D.new()
		mk.name = "%s%d" % [n.trim_suffix("s"), i]
		mk.transform = t
		g.add_child(mk)
		i += 1
