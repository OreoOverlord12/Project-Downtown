class_name MapLook
extends Node3D
## Everything about a map that is only for the eyes: its picture, sun and sky. Servers
## never load this part.

## How bright it is everywhere on the map, so people and doors match their surroundings.
@export var air_up: Texture3D
@export var air_down: Texture3D
@export var air_min := Vector3.ZERO
@export var air_size := Vector3.ONE
## The home houses in each other's colors, by name. Your own team's house is always the blue one.
@export var other_side: Dictionary = {}


## How far away you can still look into buildings, for low, medium and high details.
const INSIDE_FAR: Array[float] = [26.0, 38.0, 58.0]
## Grass tufts, flowers around trees and lids in the road: those chunks end in "_near". Measured to
## the middle of the chunk, which is up to 27 m from its corner.
const SMALL_FAR: Array[float] = [45.0, 62.0, 85.0]
## What stands around in the gardens, in chunks that end in "_mid". Somebody can hide behind a kennel or a
## stack of wood, so those are drawn until people are only a few pixels tall.
const MIDDLE_FAR: Array[float] = [78.0, 96.0, 125.0]
## Small things inside of the houses, in chunks that end in "_in_near": chairs, pictures, light switches,
## what lies on the kitchen counter. Nobody can make those out through a window from further away.
const INSIDE_SMALL_FAR: Array[float] = [17.0, 24.0, 35.0]
## Thin smoke over what burned out a while ago. Not on low details.
const SMOKE_FAR: Array[float] = [1.0, 60.0, 95.0]
const ACROSS: Array[String] = ["redhouse_in", "bluehouse_in"]

var _environment: Environment
## The same for houses with a broken window: you really look into those.
const OPEN_FAR: Array[float] = [85.0, 120.0, 260.0]

var _open: Dictionary[String, int] = {} ## rooms -> how many windows are broken there
var _swapped := false
var _settings: Node ## missing when a tool shows the map without the game


func _ready() -> void:
	if is_visible_in_tree(): # otherwise the menu is still showing, and there it's the city's light
		light_the_air()
	for n in get_children():
		if n is WorldEnvironment:
			_environment = (n as WorldEnvironment).environment
	_settings = get_node_or_null("/root/Settings")
	if _settings != null:
		_settings.changed.connect(apply_settings)
	apply_settings()


## How far away rooms can be before they aren't drawn any more, measured to the middle of the building.
static func inside_far(quality: int) -> float:
	return INSIDE_FAR[quality] + 13.0


func apply_settings() -> void:
	var quality := 2
	var shadows := true
	var brightness := 1.0
	if _settings != null:
		quality = clampi(int(_settings.num("quality")), 0, 2)
		shadows = _settings.num("shadows") > 0.0
		brightness = _settings.num("brightness")
	var far := INSIDE_FAR[quality]
	for n in get_children():
		if n is MeshInstance3D and String(n.name).ends_with("_in"):
			# Measured to the middle of the building, so add half its size. From one balcony you
			# can look through a broken window of the house at the other end of the street.
			(n as MeshInstance3D).visibility_range_end = _rooms_far(n, quality)
		elif n is MeshInstance3D and String(n.name).ends_with("_mid"):
			(n as MeshInstance3D).visibility_range_end = MIDDLE_FAR[quality]
		elif n is MeshInstance3D and String(n.name).ends_with("_in_near"):
			(n as MeshInstance3D).visibility_range_end = INSIDE_SMALL_FAR[quality] + 13.0
		elif n is MeshInstance3D and String(n.name).ends_with("_near"):
			(n as MeshInstance3D).visibility_range_end = SMALL_FAR[quality]
		elif n is MeshInstance3D and String(n.name).begins_with("Smolder"):
			(n as MeshInstance3D).visible = quality > 0
			(n as MeshInstance3D).visibility_range_end = SMOKE_FAR[quality]
			(n as MeshInstance3D).visibility_range_end_margin = 12.0
			(n as MeshInstance3D).visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		elif n is DirectionalLight3D:
			(n as DirectionalLight3D).shadow_enabled = shadows
			(n as DirectionalLight3D).directional_shadow_max_distance = [30.0, 38.0, 48.0][quality]
	# Glass gets less see-through just before that, so nobody notices the empty room.
	if DisplayServer.get_name() != "headless":
		RenderingServer.global_shader_parameter_set("glass_far", Vector2(far * 0.62, far))
	if _environment != null:
		_environment.adjustment_brightness = brightness


func _rooms_far(n: Node, quality: int) -> float:
	if _open.get(String(n.name), 0) > 0:
		return OPEN_FAR[quality]
	return 115.0 if quality == 2 and String(n.name) in ACROSS else inside_far(quality)


## The rooms behind a window, or "".
func rooms_at(at: Vector3) -> String:
	for n in get_children():
		if n is MeshInstance3D and String(n.name).ends_with("_in") and ((n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()).grow(0.4).has_point(at):
			return String(n.name)
	return ""


## A window there broke (1), or is whole again (-1).
func window_broke(rooms: String, change: int) -> void:
	var before: int = _open.get(rooms, 0)
	_open[rooms] = maxi(before + change, 0)
	if rooms != "" and (before > 0) != (_open[rooms] > 0):
		var n := get_node_or_null(rooms) as MeshInstance3D
		if n != null:
			n.visibility_range_end = _rooms_far(n, clampi(int(_settings.num("quality")), 0, 2) if _settings != null else 2)


func swap_houses(on: bool) -> void:
	if on == _swapped:
		return
	_swapped = on
	for n in get_children():
		if n is MeshInstance3D and other_side.has(String(n.name)):
			var before := (n as MeshInstance3D).mesh
			(n as MeshInstance3D).mesh = other_side[String(n.name)]
			other_side[String(n.name)] = before


func light_the_air() -> void:
	set_air(air_up, air_down, air_min, air_size)


static func set_air(up: Texture3D, down: Texture3D, low: Vector3, size: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.global_shader_parameter_set("air_light_up", up)
	RenderingServer.global_shader_parameter_set("air_light_down", down)
	RenderingServer.global_shader_parameter_set("air_min", low)
	RenderingServer.global_shader_parameter_set("air_size", size)


## For maps without their own light in the air: an even, neutral one.
static func plain_air() -> void:
	if DisplayServer.get_name() != "headless":
		set_air(_plain(Color(0.42, 0.44, 0.47, 1.0)), _plain(Color(0.30, 0.30, 0.30, 1.0)), Vector3.ZERO, Vector3.ONE)


static func _plain(color: Color) -> Texture3D:
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(color)
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RGBA8, 2, 2, 2, false, [img, img])
	return t
