class_name Things
extends RefCounted
## Loose items from the "models" folder: guns, doors, the RC car, first aid kits.

static var _materials := {}


## "color" goes wherever the model has its colorable parts. "held" is for things in your
## own hands, which are drawn with their own lens and never poke into walls.
## "keep" is the stretch of a gun where team-colored parts keep their color under a skin.
static func material(color: Color, held := false, skin := 0, keep := Vector2(-100.0, 100.0)) -> ShaderMaterial:
	var key := color.to_html() + ("h" if held else "") + str(skin) + str(keep)
	if not _materials.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/held.gdshader" if held else "res://shaders/things.gdshader")
		m.set_shader_parameter("surfaces", load("res://textures/surfaces.res"))
		m.set_shader_parameter("team_color", color)
		m.set_shader_parameter("skin", skin)
		m.set_shader_parameter("team_keep", keep)
		_materials[key] = m
	return _materials[key]


## Adds one model. Returns null if there is no such model.
static func add(parent: Node, model: String, mat: Material) -> MeshInstance3D:
	var path := "res://models/%s.res" % model
	if not ResourceLoader.exists(path):
		return null
	var m := MeshInstance3D.new()
	m.mesh = load(path)
	m.material_override = mat
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(m)
	return m
