class_name SightArt
extends RefCounted
## Draws what glows inside a sight. Used in the match and on the weapons page.


## A red dot (which can have other shapes and colors) in the middle of its glass.
static func dot(on: CanvasItem, c: Vector2, shape: int, color: Color, k := 1.0) -> void:
	var soft := Color(color, 0.26) if color.s > 0.1 else Color(0.0, 0.0, 0.0, 0.34) # white needs an edge
	var bright := color.lerp(Color.WHITE, 0.12)
	match shape:
		Sights.Shape.CIRCLE:
			on.draw_arc(c, 15.0 * k, 0.0, TAU, 40, soft, 5.0 * k, true)
			on.draw_arc(c, 15.0 * k, 0.0, TAU, 40, bright, 2.0 * k, true)
			on.draw_circle(c, 3.6 * k, soft)
			on.draw_circle(c, 1.7 * k, bright)
		Sights.Shape.CROSS:
			for v: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				on.draw_line(c + v * 4.0 * k, c + v * 14.0 * k, soft, 5.0 * k)
				on.draw_line(c + v * 5.0 * k, c + v * 13.0 * k, bright, 2.0 * k)
			on.draw_circle(c, 1.3 * k, bright)
		Sights.Shape.ARROW:
			# The tip is where the bullets go.
			for part: Array in [[5.0, soft], [2.4, bright]]:
				on.draw_polyline(PackedVector2Array([c + Vector2(-9.0, 10.0) * k, c + Vector2(0.0, 0.5) * k, c + Vector2(9.0, 10.0) * k]), part[1], float(part[0]) * k, true)
		_:
			on.draw_circle(c, 4.2 * k, soft)
			on.draw_circle(c, 2.0 * k, bright)


## The picture through James's scope. "mark" is what sits in the middle, see Sights.MARKS.
static func scope(on: CanvasItem, c: Vector2, size: Vector2, hot: bool, on_target: bool, mark := 0, color := Sights.COLORS[0]) -> void:
	var r := size.y * 0.42
	var dark := Color(0.01, 0.012, 0.016, 1.0)
	# A thick ring drawn so its inside edge is the lens.
	var reach := size.length() * 0.6
	on.draw_arc(c, r + reach * 0.5, 0, TAU, 96, dark, reach)
	on.draw_arc(c, r, 0, TAU, 128, Color(0, 0, 0, 0.9), 6.0, true)
	var gap := minf(26.0, r * 0.2)
	var line := Color(0.75, 0.95, 1.0, 0.75) if hot else Color(0, 0, 0, 0.85)
	on.draw_line(c - Vector2(r, 0), c - Vector2(gap, 0), line, 2.0)
	on.draw_line(c + Vector2(gap, 0), c + Vector2(r, 0), line, 2.0)
	on.draw_line(c + Vector2(0, gap), c + Vector2(0, r), line, 2.0)
	on.draw_line(c - Vector2(0, r), c - Vector2(0, gap), line, 2.0)
	middle(on, c, mark, color, gap)
	if on_target:
		on.draw_arc(c, 11.0, 0, TAU, 28, Color(1.0, 0.35, 0.25, 0.9), 1.6, true)


## The mark in the middle of a scope: a dot, an arrow tip, or a small ring with nothing in it.
static func middle(on: CanvasItem, c: Vector2, mark: int, color: Color, gap: float, k := 1.0) -> void:
	var thin := Color(0, 0, 0, 0.55)
	var edge := Color(0.0, 0.0, 0.0, 0.40)
	match mark:
		Sights.Mark.CARAT:
			# The tip is where the bullets go.
			for v: Vector2 in [Vector2.LEFT, Vector2.RIGHT]:
				on.draw_line(c + v * 11.0 * k, c + v * gap, thin, 1.0)
			var tip := PackedVector2Array([c + Vector2(-7.0, 9.0) * k, c + Vector2(0.0, 0.5) * k, c + Vector2(7.0, 9.0) * k])
			on.draw_polyline(tip, edge, 4.4 * k, true)
			on.draw_polyline(tip, color, 2.4 * k, true)
		Sights.Mark.RING:
			for v: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				on.draw_line(c + v * 5.2 * k, c + v * gap, thin, 1.0)
			on.draw_arc(c, 3.5 * k, 0.0, TAU, 24, edge, 3.2 * k, true)
			on.draw_arc(c, 3.5 * k, 0.0, TAU, 24, color, 1.6 * k, true)
		_:
			on.draw_line(c - Vector2(gap, 0), c + Vector2(gap, 0), thin, 1.0)
			on.draw_line(c - Vector2(0, gap), c + Vector2(0, gap), thin, 1.0)
			on.draw_circle(c, 2.4 * k, color)
