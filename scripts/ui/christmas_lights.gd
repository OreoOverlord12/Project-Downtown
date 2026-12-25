class_name ChristmasLights
extends Control
## A string of colored bulbs around the menus, in December and until January 6. Looks only: it
## never gets in the way of the mouse.

const COLORS: Array[Color] = [Color(1.0, 0.27, 0.22), Color(0.30, 0.88, 0.40), Color(1.0, 0.76, 0.25), Color(0.32, 0.60, 1.0), Color(0.95, 0.42, 0.85)]
const NAILS := 150.0 ## between the points where the string hangs
const GAP := 34.0
const REDRAWS := 15.0 ## per second; they only fade slowly

var sag := 17.0
var panel_edge := 0.0 ## also down this line, 0 = no

static var _glow: Texture2D
var _wires: Array[PackedVector2Array] = []
var _bulbs: Array[Vector3] = [] ## x, y, angle
var _time := 0.0
var _wait := 0.0


static func in_season() -> bool:
	var d := Time.get_date_dict_from_system()
	return is_season(int(d.month), int(d.day))


static func is_season(month: int, day: int) -> bool:
	return month == 12 or (month == 1 and day <= 6)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_hang)
	_hang()


func set_look(p_sag: float, edge: float) -> void:
	if not is_equal_approx(p_sag, sag) or not is_equal_approx(edge, panel_edge):
		sag = p_sag
		panel_edge = edge
		_hang()


func _hang() -> void:
	_wires.clear()
	_bulbs.clear()
	if size.x < 10.0 or size.y < 10.0:
		return
	_string(Vector2(0, 2), Vector2(size.x, 2), Vector2.DOWN)
	_string(Vector2(2, 2), Vector2(2, size.y), Vector2.RIGHT)
	_string(Vector2(size.x - 2, 2), Vector2(size.x - 2, size.y), Vector2.LEFT)
	if panel_edge > 0.0 and panel_edge < size.x - 60.0:
		_string(Vector2(panel_edge, 2), Vector2(panel_edge, size.y), Vector2.RIGHT)
	queue_redraw()


func _string(a: Vector2, b: Vector2, out: Vector2) -> void:
	var length := a.distance_to(b)
	var arcs := maxi(1, roundi(length / NAILS))
	var wire := PackedVector2Array()
	for i in arcs * 10 + 1:
		var t := fposmod(i / 10.0, 1.0)
		wire.append(a.lerp(b, i / (arcs * 10.0)) + out * sag * 4.0 * t * (1.0 - t))
	_wires.append(wire)
	var n := maxi(1, floori(length / GAP))
	for i in n:
		var part := (i + 0.5) / n
		var t := fposmod(part * arcs, 1.0)
		var at := a.lerp(b, part) + out * sag * 4.0 * t * (1.0 - t)
		_bulbs.append(Vector3(at.x, at.y, out.angle() - PI * 0.5 + sin(i * 2.4) * 0.22))


func _process(dt: float) -> void:
	_time += dt
	_wait -= dt
	if _wait <= 0.0:
		_wait = 1.0 / REDRAWS
		queue_redraw()


static func _glow_picture() -> Texture2D:
	if _glow == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.30), Color(1, 1, 1, 0.07), Color(1, 1, 1, 0.0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_glow = t
	return _glow


func _draw() -> void:
	for w in _wires:
		draw_polyline(w, Color(0.04, 0.12, 0.07), 2.5, true)
	var glow := _glow_picture()
	for i in _bulbs.size():
		var b := _bulbs[i]
		var color := COLORS[i % COLORS.size()]
		# Every color breathes slowly, one after the other.
		var on := 0.62 + 0.38 * sin(_time * 1.3 + (i % COLORS.size()) * TAU / COLORS.size())
		draw_set_transform(Vector2(b.x, b.y), b.z)
		draw_texture_rect(glow, Rect2(-26, -16, 52, 52), false, Color(color, 0.25 + 0.75 * on))
		draw_rect(Rect2(-2.5, -1, 5, 5), Color(0.07, 0.20, 0.12))
		draw_colored_polygon(PackedVector2Array([Vector2(-3, 4), Vector2(3, 4), Vector2(4.6, 8), Vector2(3.2, 12), Vector2(0, 15.5), Vector2(-3.2, 12), Vector2(-4.6, 8)]), color.lerp(Color(0.12, 0.12, 0.14), 0.45 * (1.0 - on)))
		draw_circle(Vector2(-1.2, 7.5), 1.4, Color(1, 1, 1, 0.35 + 0.45 * on))
	draw_set_transform(Vector2.ZERO)
