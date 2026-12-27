class_name LinkViews
extends Node3D
## Chain-link fences. Unlike everything else that breaks, they aren't part of the city's big meshes: there
## are only a few of them, and see-through things need a material of their own. PropViews tells them what
## happens, and lets the broken ones fall over.

const POST := 0.032 ## half as thick
const RAIL := 0.02
const ACROSS := 12 ## how finely the wires are divided, so that they can bulge

class Fence:
	var root: Node3D
	var wires: ShaderMaterial

var _panels: Dictionary[int, Fence] = {} ## by the place in SimWorld.props
var _world: SimWorld
var _frames: Dictionary[Vector2i, ArrayMesh] = {}
var _nets: Dictionary[Vector2i, ArrayMesh] = {}
static var _steel: ShaderMaterial


func setup(world: SimWorld) -> void:
	_world = world
	for i in world.props.size():
		if world.props[i].def.sheer:
			_panels[i] = _panel(i)
			add_child(_panels[i].root)


## What it looks like at this stage, see Breakable.stage(). "dir" is where the last hit came from.
func show_stage(i: int, stage: int, dir: Vector3) -> void:
	var p := _panels[i]
	p.root.visible = stage < Breakable.BROKEN
	_batter(p, i, stage, dir)


## One more of them, that can fall over: it's placed like the pieces of everything else, in the world's own
## coordinates.
func loose(i: int, dir: Vector3) -> MeshInstance3D:
	var p := _panel(i)
	_batter(p, i, 2, dir)
	# It lands on the side it fell to, so the dent points up.
	p.wires.set_shader_parameter("way", p.wires.get_shader_parameter("way") * -0.35)
	var out := MeshInstance3D.new()
	out.add_child(p.root)
	add_child(out)
	return out


func _batter(p: Fence, i: int, stage: int, dir: Vector3) -> void:
	var thing := _world.props[i]
	var side := signf((thing.to_local.basis * dir).z + 0.001)
	var bad := float(mini(stage, 2))
	p.wires.set_shader_parameter("bad", bad)
	p.wires.set_shader_parameter("way", side)
	p.root.transform = thing.place * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(1.3 * bad * bad) * side), Vector3.ZERO)


func _panel(i: int) -> Fence:
	var thing := _world.props[i]
	var size := Vector2(thing.bounds.size.x, thing.bounds.size.y)
	var key := Vector2i((size * 100.0).round())
	if not _frames.has(key):
		_frames[key] = _frame(size)
		_nets[key] = _net(size)
	if _steel == null:
		_steel = ShaderMaterial.new()
		_steel.shader = load("res://shaders/bits.gdshader")
	var p := Fence.new()
	p.root = Node3D.new()
	p.root.transform = thing.place
	var frame := MeshInstance3D.new()
	frame.mesh = _frames[key]
	frame.material_override = _steel
	p.root.add_child(frame)
	p.wires = ShaderMaterial.new()
	p.wires.shader = load("res://shaders/chain_link.gdshader")
	var net := MeshInstance3D.new()
	net.mesh = _nets[key]
	net.material_override = p.wires
	net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.root.add_child(net)
	return p


## Two posts with caps, a rail along the top and one near the floor.
static func _frame(size: Vector2) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_color(Color(0.72, 0.74, 0.76))
	var x := size.x * 0.5 - POST
	for side: float in [-x, x]:
		_tube(s, Vector3(side, -0.05, 0.0), Vector3(side, size.y, 0.0), POST, 8)
		_tube(s, Vector3(side, size.y, 0.0), Vector3(side, size.y + 0.03, 0.0), POST * 0.55, 8)
	for y: float in [size.y - 0.05, 0.09]:
		_tube(s, Vector3(-x, y, 0.0), Vector3(x, y, 0.0), RAIL if y > 1.0 else RAIL * 0.5, 6)
	s.index()
	return s.commit()


static func _tube(s: SurfaceTool, from: Vector3, to: Vector3, thick: float, sides: int) -> void:
	var along := (to - from).normalized()
	var a := along.cross(Vector3.BACK if absf(along.z) < 0.9 else Vector3.UP).normalized()
	var b := along.cross(a)
	for k in sides:
		var n0 := a * cos(TAU * k / sides) + b * sin(TAU * k / sides)
		var n1 := a * cos(TAU * (k + 1) / sides) + b * sin(TAU * (k + 1) / sides)
		for corner: Array in [[from, n0], [to, n0], [to, n1], [from, n0], [to, n1], [from, n1]]:
			s.set_normal(corner[1])
			s.add_vertex(corner[0] + corner[1] * thick)
		for corner: Array in [[to, along], [to + n1 * thick, along], [to + n0 * thick, along]]:
			s.set_normal(corner[1])
			s.add_vertex(corner[0])


static func _net(size: Vector2) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var low := Vector2(-size.x * 0.5 + POST, 0.09)
	var wide := Vector2(size.x - POST * 2.0, size.y - 0.14)
	for y in ACROSS:
		for x in ACROSS:
			for q: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
				var uv := (Vector2(x, y) + q) / ACROSS
				s.set_uv(uv)
				s.set_uv2(low + uv * wide)
				s.set_normal(Vector3.BACK)
				s.add_vertex(Vector3(low.x + uv.x * wide.x, low.y + uv.y * wide.y, 0.0))
	s.index()
	return s.commit()
