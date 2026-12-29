class_name Minimap
extends Control
## About a quarter of the map around the player. Shows the own team, the squad and its marks, and enemies only
## while a ping grenade has found them. Size, shape and which way is up are in the settings.

const ENEMY := HudCanvas.PINGED
const DECOY := HudCanvas.PINGED_DECOY
const BRIGHT := 1.9 ## the pictures are dark, because the heat map in the stats goes on top of them
const FRIEND := Color(0.45, 0.72, 1.0)

var client: GameClient
var _plan: MapPlan
var _pictures: Array[Texture2D] = []
var _reach := 20.0 ## meters from the middle to the edge
var _middle := Vector2.ZERO
var _turn := 0.0 ## how far the map is turned
var _half := 100.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_plan = MapPlan.of(client.map_path)
	if _plan != null:
		for path in _plan.picture_paths:
			_pictures.append(load(path) as Texture2D)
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
	var me := client.camera.global_position if not client.alive else client.state.pos
	_middle = Vector2(me.x, me.z)
	_turn = client.yaw if Settings.flag("minimap_turns") else 0.0
	draw_set_transform(Vector2.ONE * _half)
	var rim := _shape(_half)
	draw_colored_polygon(rim, Color(0.055, 0.075, 0.10, 0.88))
	_ground(rim, clampi(_plan.floor_at(me.y + 0.3), 0, _pictures.size() - 1))
	for r: RemotePlayer in client.remotes.values():
		if not r.shown or r.kit == null:
			continue
		if r.team != client.my_team():
			if r.shown_flags & Protocol.F_MARKED:
				_enemy(_to_view(r.shown_pos), DECOY if r.decoy_of_someone else ENEMY)
			continue
		if r.decoy_of_someone:
			continue
		var mate := client.roster.has(r.id) and client.is_mate(client.roster[r.id])
		var p := _to_view(r.shown_pos)
		if _outside(p, 5.0):
			if not mate:
				continue
			p = _held(p, 6.0)
		_arrow(p, _turn - r.shown_yaw, 5.5, Kit.GOOD if mate else FRIEND)
	for id: int in client.squad_marks:
		var m: GameClient.SquadMark = client.squad_marks[id]
		_mark(_held(_to_view(m.at), 9.0), m.strength())
	if client.alive:
		_arrow(Vector2.ZERO, _turn - client.yaw, 8.0, Color.WHITE)
	rim.append(rim[0])
	draw_polyline(rim, Color(0, 0, 0, 0.75), 4.0, true)
	draw_polyline(rim, Color(0.80, 0.86, 0.92, 0.55), 1.6, true)
	var north := _held(Vector2.UP.rotated(_turn) * 9999.0, 11.0)
	draw_circle(north, 9.0, Color(0.05, 0.07, 0.10, 0.85))
	draw_string(Kit.bold, north + Vector2(-9, 5.5), "N", HORIZONTAL_ALIGNMENT_CENTER, 18, 15, Color(1, 1, 1, 0.92))


## The picture of this floor, cut to the shape. Beyond the edge of the map it stays dark.
func _ground(rim: PackedVector2Array, level: int) -> void:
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
		draw_colored_polygon(piece, Color(BRIGHT, BRIGHT, BRIGHT, 0.95), uv, _pictures[level])


## "angle": 0 is up, clockwise.
func _arrow(p: Vector2, angle: float, r: float, color: Color) -> void:
	var out := PackedVector2Array()
	for c: Vector2 in [Vector2(0, -1.35), Vector2(0.95, 1.0), Vector2(0, 0.55), Vector2(-0.95, 1.0)]:
		out.append(p + (c * r).rotated(angle))
	draw_colored_polygon(out, color)
	out.append(out[0])
	draw_polyline(out, Color(0.03, 0.05, 0.08, 0.95), 1.6, true)


func _enemy(p: Vector2, color: Color) -> void:
	if _outside(p, 4.0):
		return
	draw_circle(p, 6.0, Color(0.08, 0.02, 0.0, 0.9))
	draw_circle(p, 4.4, Color(color, 1.0))


func _mark(p: Vector2, strength: float) -> void:
	var beat := fposmod(ViewClock.now(), 1.0)
	draw_arc(p, 5.0 + beat * 9.0, 0.0, TAU, 28, Color(Kit.GOOD, (1.0 - beat) * strength), 2.0, true)
	draw_circle(p, 5.4, Color(0.02, 0.06, 0.03, 0.9 * strength))
	draw_circle(p, 3.6, Color(Kit.GOOD.lightened(0.2), strength))
