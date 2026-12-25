class_name HeatView
extends Control
## One floor of a map from above, with the heat on top. Point at a spot and it tells where.

signal pointed(spot: Vector2) ## x and z on the map in meters, or INF

const REACH := 2.0 ## meters around the mouse that count as "here"

var area := Rect2(-60, -32, 120, 64)
var _picture := TextureRect.new()
var _heat := TextureRect.new()
var _ring := Control.new()
var _spot := Vector2.INF


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	for t: TextureRect in [_picture, _heat]:
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_SCALE
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(t)
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_heat.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_heat.material = paint()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.draw.connect(_draw_ring)
	add_child(_ring)
	resized.connect(_fit)
	mouse_exited.connect(_point.bind(Vector2.INF))


static func paint() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/heat.gdshader")
	return m


func show_floor(picture: Texture2D, p_area: Rect2) -> void:
	_picture.texture = picture
	area = p_area
	_fit()


func show_heat(image: Image) -> void:
	_heat.texture = ImageTexture.create_from_image(image) if image != null else null


## As big as possible without stretching, in the top left corner.
func _fit() -> void:
	var shape := area.size.x / area.size.y
	var s := Vector2(size.x, size.x / shape)
	if s.y > size.y:
		s = Vector2(size.y * shape, size.y)
	for c: Control in [_picture, _heat, _ring]:
		c.position = Vector2.ZERO
		c.size = s


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var at := (event as InputEventMouseMotion).position / maxf(_picture.size.x, 1.0) * area.size.x
		_point(area.position + at if at.y <= area.size.y and at.x <= area.size.x else Vector2.INF)


func _point(spot: Vector2) -> void:
	if spot != _spot:
		_spot = spot
		_ring.queue_redraw()
		pointed.emit(spot)


func _draw_ring() -> void:
	if _spot != Vector2.INF:
		var scale_ := _picture.size.x / area.size.x
		_ring.draw_arc((_spot - area.position) * scale_, REACH * scale_, 0.0, TAU, 40, Color(1, 1, 1, 0.85), 1.5, true)
