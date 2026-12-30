class_name Minimap
extends MapView
## About a quarter of the map around the player. Who shows up on it: see MapView. Size,
## shape and which way is up are in the settings.

var _reach := 20.0 ## meters from the middle to the edge
var _middle := Vector2.ZERO
var _half := 100.0


func _ready() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _plan != null:
		_reach = reach_of(_plan.area)


## Half as long and half as wide as the map would be a quarter of it, but as a square.
static func reach_of(area: Rect2) -> float:
	return sqrt(area.size.x * area.size.y) * 0.25


## How wide it is on the screen.
func wide() -> float:
	return minf(Settings.num("minimap_size"), get_viewport_rect().size.y * 0.55)


func shown() -> bool:
	return Settings.flag("minimap") and not _pictures.is_empty()


func _process(_dt: float) -> void:
	if visible:
		size = Vector2.ONE * wide()
		queue_redraw()


func _round() -> bool:
	return int(Settings.num("minimap_shape")) == 0


## From meters on the map to pixels in here.
func _to_view(at: Vector3) -> Vector2:
	return (Vector2(at.x, at.z) - _middle).rotated(_turn) / _reach * _half


## The same, but it stays on the rim when it's too far away. "off" says whether it was.
func _held(p: Vector2, gap: float) -> Vector2:
	var most := _half - gap
	if _round():
		return p.limit_length(most)
	var over := maxf(absf(p.x), absf(p.y))
	return p * (most / over) if over > most else p


func _outside(p: Vector2, gap := 0.0) -> bool:
	return p.length() > _half - gap if _round() else maxf(absf(p.x), absf(p.y)) > _half - gap


func _shape(r: float) -> PackedVector2Array:
	if not _round():
		return PackedVector2Array([Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)])
	var out := PackedVector2Array()
	for i in 72:
		out.append(Vector2.from_angle(TAU * i / 72.0) * r)
	return out


func _draw() -> void:
	if client == null or _pictures.is_empty():
		return
	_half = size.x * 0.5
	var me := _me()
	_middle = Vector2(me.x, me.z)
	_turn = client.yaw if Settings.flag("minimap_turns") else 0.0
	draw_set_transform(Vector2.ONE * _half)
	var rim := _shape(_half)
	draw_colored_polygon(rim, Color(0.055, 0.075, 0.10, 0.88))
	_ground(rim, _floor_picture())
	_draw_people()
	if client.alive:
		_arrow(Vector2.ZERO, _turn - client.yaw, 8.0, Color.WHITE)
	rim.append(rim[0])
	draw_polyline(rim, Color(0, 0, 0, 0.75), 4.0, true)
	draw_polyline(rim, Color(0.80, 0.86, 0.92, 0.55), 1.6, true)
	var north := _held(Vector2.UP.rotated(_turn) * 9999.0, 11.0)
	draw_circle(north, 9.0, Color(0.05, 0.07, 0.10, 0.85))
	draw_string(Kit.bold, north + Vector2(-9, 5.5), "N", HORIZONTAL_ALIGNMENT_CENTER, 18, 15, Color(1, 1, 1, 0.92))


## The picture of this floor, cut to the shape. Beyond the edge of the map it stays dark.
func _ground(rim: PackedVector2Array, picture: Texture2D) -> void:
	var a := _plan.area
	var corners := PackedVector2Array()
	for c: Vector2 in [a.position, Vector2(a.end.x, a.position.y), a.end, Vector2(a.position.x, a.end.y)]:
		corners.append((c - _middle).rotated(_turn) / _reach * _half)
	for piece in Geometry2D.intersect_polygons(rim, corners):
		if piece.size() < 3:
			continue
		var uv := PackedVector2Array()
		for p in piece:
			uv.append(((p / _half * _reach).rotated(-_turn) + _middle - a.position) / a.size)
		draw_colored_polygon(piece, Color(BRIGHT, BRIGHT, BRIGHT, 0.95), uv, picture)
