class_name TalkList
extends Control
## Who is talking nearby, at the upper left. While others can hear us, our own line comes first.

const LINE := 30.0
const MOST := 6
const FRIEND := Color(0.62, 0.80, 1.0)
const FOE := Color(1.0, 0.64, 0.58)

var client: GameClient


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	var y := 0.0
	if client.voice.talking:
		_row(y, "You", Color.WHITE, client.voice.level, true)
		y += LINE
	var heard := client.voice.heard()
	var ids := heard.keys()
	ids.sort()
	for id: int in ids.slice(0, MOST):
		if client.roster.has(id):
			var e := client.roster[id]
			_row(y, e.name, FRIEND if e.team == client.my_team() else FOE, heard[id], false)
			y += LINE


func _row(y: float, who: String, color: Color, loud: float, own: bool) -> void:
	var wide := Kit.semi.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	draw_style_box(Kit.box(Color(Kit.INK, 0.62), 5), Rect2(0, y, wide + 46, LINE - 4))
	var c := Vector2(17, y + (LINE - 4) * 0.5)
	var on := color if loud > 0.03 else Color(color, 0.65)
	if own: # a microphone
		draw_line(c + Vector2(0, -5.5), c + Vector2(0, 0.5), on, 5.5, true)
		draw_circle(c + Vector2(0, -5.5), 2.75, on)
		draw_circle(c + Vector2(0, 0.5), 2.75, on)
		draw_arc(c + Vector2(0, -0.5), 6.0, 0.15, PI - 0.15, 14, on, 1.6, true)
		draw_line(c + Vector2(0, 5.5), c + Vector2(0, 8.5), on, 1.6, true)
	else: # a loudspeaker
		draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -3), c + Vector2(-4.5, -3), c + Vector2(0, -7), c + Vector2(0, 7), c + Vector2(-4.5, 3), c + Vector2(-8, 3)]), on)
	for i in 2: # sound waves, more of them the louder it is
		var strength := clampf(loud * 3.2 - i * 0.7, 0.0, 1.0)
		if strength > 0.05:
			var r := (9.5 if own else 5.0) + i * 4.0
			draw_arc(c + Vector2(0 if own else 1, -1 if own else 0), r, -0.8, 0.8, 10, Color(color, strength), 1.7, true)
			if own:
				draw_arc(c + Vector2(0, -1), r, PI - 0.8, PI + 0.8, 10, Color(color, strength), 1.7, true)
	draw_string(Kit.semi, Vector2(34, y + 19), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, color)
