class_name SplitBar
extends Control
## A thin bar that shows how one whole splits up. The numbers stand next to it in the table.

const THICK := 8.0
const GAP := 2.0

var parts: Array[float] = []
var colors: Array[Color] = []


func _init(p_parts: Array[float], p_colors: Array[Color]) -> void:
	parts = p_parts
	colors = p_colors
	custom_minimum_size = Vector2(120, THICK)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var whole := 0.0
	var shown := 0
	for p in parts:
		if p > 0.0:
			whole += p
			shown += 1
	if shown == 0:
		return
	var room := size.x - GAP * (shown - 1)
	var x := 0.0
	var y := (size.y - THICK) * 0.5
	var n := 0
	for i in parts.size():
		if parts[i] <= 0.0:
			continue
		var wide := room * parts[i] / whole
		var s := StyleBoxFlat.new()
		s.bg_color = colors[i]
		if n == 0:
			s.corner_radius_top_left = 4
			s.corner_radius_bottom_left = 4
		n += 1
		if n == shown:
			s.corner_radius_top_right = 4
			s.corner_radius_bottom_right = 4
		draw_style_box(s, Rect2(x, y, wide, THICK))
		x += wide + GAP
