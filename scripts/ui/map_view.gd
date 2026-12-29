class_name MapView
extends Control
## What the minimap, the big map and the map on the spawn screen have in common: the picture of the map, and who
## shows up on it. That's the own team, the squad and its marks. Enemies only show while a ping grenade has found
## them, or when they're close to one of our spawns (see GameClient.near_our_spawn).

const ENEMY := HudCanvas.PINGED
const DECOY := HudCanvas.PINGED_DECOY
const BRIGHT := 1.9 ## the pictures are dark, because the heat map in the stats goes on top of them
const FRIEND := Color(0.45, 0.72, 1.0)

var client: GameClient
var _plan: MapPlan
var _pictures: Array[Texture2D] = []
var _turn := 0.0 ## how far the map is turned
var _big := 1.0 ## how big people and marks are


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if client != null:
		_plan = MapPlan.of(client.map_path)
	if _plan != null:
		for path in _plan.picture_paths:
			_pictures.append(load(path) as Texture2D)


## From meters on the map to pixels in here.
func _to_view(_at: Vector3) -> Vector2:
	return Vector2.ZERO


## The same, but it stays on the rim when it's too far away.
func _held(p: Vector2, _gap: float) -> Vector2:
	return p


func _outside(_p: Vector2, _gap := 0.0) -> bool:
	return false


func _floor_picture() -> Texture2D:
	return _pictures[clampi(_plan.floor_at(_me().y + 0.3), 0, _pictures.size() - 1)]


func _me() -> Vector3:
	return client.camera.global_position if not client.alive else client.state.pos


func _draw_people() -> void:
	for r: RemotePlayer in client.remotes.values():
		if not r.shown or r.kit == null:
			continue
		if r.team != client.my_team():
			var found := (r.shown_flags & Protocol.F_MARKED) != 0
			if found or client.near_our_spawn(r.shown_pos):
				# Close to our spawn a copy looks like everybody else. Only a ping grenade can tell.
				_enemy(_to_view(r.shown_pos), DECOY if found and r.decoy_of_someone else ENEMY)
			continue
		if r.decoy_of_someone:
			continue
		var mate := client.roster.has(r.id) and client.is_mate(client.roster[r.id])
		var p := _to_view(r.shown_pos)
		if _outside(p, 5.0):
			if not mate:
				continue
			p = _held(p, 6.0)
		_arrow(p, _turn - r.shown_yaw, 5.5 * _big, Kit.GOOD if mate else FRIEND)
	for id: int in client.squad_marks:
		var m: GameClient.SquadMark = client.squad_marks[id]
		_mark(_held(_to_view(m.at), 9.0), m.strength())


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
	draw_circle(p, 6.0 * _big, Color(0.08, 0.02, 0.0, 0.9))
	draw_circle(p, 4.4 * _big, Color(color, 1.0))


func _mark(p: Vector2, strength: float) -> void:
	var beat := fposmod(ViewClock.now(), 1.0)
	draw_arc(p, (5.0 + beat * 9.0) * _big, 0.0, TAU, 28, Color(Kit.GOOD, (1.0 - beat) * strength), 2.0, true)
	draw_circle(p, 5.4 * _big, Color(0.02, 0.06, 0.03, 0.9 * strength))
	draw_circle(p, 3.6 * _big, Color(Kit.GOOD.lightened(0.2), strength))
