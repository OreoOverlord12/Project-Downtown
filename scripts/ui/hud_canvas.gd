class_name HudCanvas
extends Control
## Everything on the HUD that is drawn as shapes: crosshair, hit marks, scope, damage arcs.

var client: GameClient
var hit_time := 0.0
var hit_color := Color.WHITE
var hit_big := false
var arcs: Array[Dictionary] = [] ## {from: Vector3, life: float, size: float}
var hurt_flash := 0.0
var heal_flash := 0.0
var _gap := 8.0
var _heat := ColorRect.new()
var _snow := ColorRect.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The infrared picture: a filter over everything behind the scope's crosshair.
	_heat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_heat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_heat.show_behind_parent = true
	_heat.visible = false
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/infrared.gdshader")
	_heat.material = m
	add_child(_heat)
	# The RC car's camera loses its signal with distance.
	_snow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_snow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_snow.show_behind_parent = true
	_snow.visible = false
	var snow := ShaderMaterial.new()
	snow.shader = load("res://shaders/snow.gdshader")
	_snow.material = snow
	add_child(_snow)


func _process(dt: float) -> void:
	hit_time = maxf(0.0, hit_time - dt)
	hurt_flash = maxf(0.0, hurt_flash - dt * 1.8)
	var lost := client.signal_lost() if client != null else 0.0
	_snow.visible = lost > 0.0
	if lost > 0.0:
		(_snow.material as ShaderMaterial).set_shader_parameter("amount", lost)
	heal_flash = maxf(0.0, heal_flash - dt * 2.0)
	for i in range(arcs.size() - 1, -1, -1):
		arcs[i].life -= dt
		if arcs[i].life <= 0.0:
			arcs.remove_at(i)
	queue_redraw()


## Pixels on screen for an angle away from the center.
func _angle_px(degrees: float) -> float:
	var half := deg_to_rad(client.camera.fov) * 0.5
	return tan(deg_to_rad(degrees)) / tan(half) * size.y * 0.5


func _draw() -> void:
	if client == null:
		return
	var c := (size * 0.5).floor()
	if not client.alive:
		return
	var d := client.defs[client.class_index]
	var s := client.state

	# Red edges when hurt or nearly dead
	var low := 1.0 - clampf(float(client.health) / maxf(d.health * 0.35, 1.0), 0.0, 1.0)
	var red := maxf(hurt_flash * 0.55, low * (0.32 + 0.10 * sin(ViewClock.now() * 6.0)))
	if red > 0.01:
		_edges(Color(0.85, 0.10, 0.06, red))
	if heal_flash > 0.01:
		_edges(Color(0.25, 0.90, 0.45, heal_flash * 0.35))

	for a in arcs:
		_damage_arc(c, a)
	for at in client.grenades.dangers(s.pos, client.my_team(), d.grenade.radius + 1.2):
		_grenade_mark(c, at, d.grenade.radius)

	var g := d.weapon(s.slot)
	var hot := client.infrared_on()
	if hot != _heat.visible:
		_heat.visible = hot
	if s.car_on:
		_car_sight(c, d, s)
	elif client.scoped():
		_scope(c, hot)
	else:
		_crosshair(c, g, s)

	if hit_time > 0.0:
		var p := hit_time / 0.22
		var near := 7.0 + (1.0 - p) * 5.0
		var far := near + (12.0 if hit_big else 8.0)
		for v: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var n := v.normalized()
			draw_line(c + n * near, c + n * far, Color(0, 0, 0, 0.55 * p), 5.0, true)
			draw_line(c + n * near, c + n * far, Color(hit_color, p), 2.6, true)

	# Reload ring
	if s.reload_t > 0:
		var done := clampf(1.0 - float(s.reload_t) / g.reload_ticks(), 0.0, 1.0)
		if g.one_at_a_time: # the whole ring is a full gun
			done = 1.0 if s.closing else (s.loaded() + done) / g.magazine
		draw_arc(c, 24.0, 0, TAU, 40, Color(0, 0, 0, 0.35), 4.0, true)
		draw_arc(c, 24.0, -PI * 0.5, -PI * 0.5 + TAU * done, 40, Color(1, 1, 1, 0.9), 3.0, true)


func _tick(a: Vector2, b: Vector2, color: Color) -> void:
	var n := (b - a).normalized()
	draw_line(a - n, b + n, Color(0, 0, 0, 0.6), 4.0)
	draw_line(a, b, color, 2.0)


func _crosshair(c: Vector2, g: WeaponDef, s: PlayerState) -> void:
	var color := Color(1.0, 0.42, 0.34) if client.aim_target != null else Color(0.96, 0.98, 1.0)
	var up := s.aim_amount(g)
	if up > 0.85 and g.model in ["rifle", "smg"]:
		# The dot inside the gun's own sight.
		draw_circle(c, 4.2, Color(1.0, 0.16, 0.10, 0.28))
		draw_circle(c, 2.0, Color(1.0, 0.22, 0.14))
	if s.draw_t > 0 or s.stow_t > 0:
		return
	color.a = clampf(1.0 - up * 1.6, 0.0, 1.0)
	if color.a <= 0.0:
		return
	var spread := _angle_px(Loadout.spread_degrees(s, g))
	if g.pellets > 1:
		_gap = lerpf(_gap, maxf(spread, 9.0), 0.35)
		for i in 4:
			var a := PI * 0.25 + i * PI * 0.5
			draw_arc(c, _gap, a - 0.42, a + 0.42, 14, Color(0, 0, 0, 0.55 * color.a), 4.5, true)
			draw_arc(c, _gap, a - 0.42, a + 0.42, 14, color, 2.2, true)
		draw_circle(c, 1.8, color)
		return
	_gap = lerpf(_gap, maxf(spread, 5.0), 0.35)
	var long := 6.0 if g.model == "pistol" else 9.0
	for v: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		if v == Vector2.UP and g.model == "smg":
			continue
		_tick(c + v * _gap, c + v * (_gap + long), color)
	draw_circle(c, 1.6, color)


func _car_sight(c: Vector2, d: ClassDef, s: PlayerState) -> void:
	var line := Color(1, 1, 1, 0.5)
	for v: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var k := c + Vector2(v.x * size.x * 0.40, v.y * size.y * 0.36)
		draw_line(k, k - Vector2(v.x * 46, 0), line, 2.0)
		draw_line(k, k - Vector2(0, v.y * 46), line, 2.0)
	var left := s.ability_t / float(d.duration_ticks())
	var wide := 260.0
	var at := Vector2(c.x - wide * 0.5, size.y * 0.215)
	draw_rect(Rect2(at, Vector2(wide, 6)), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(at, Vector2(wide * left, 6)), Kit.BAD if left < 0.25 else Kit.ACCENT)
	var text := "%s or %s sets it off" % [InputSetup.hint("ability"), InputSetup.hint("fire").to_lower()]
	draw_string_outline(Kit.semi, at + Vector2(0, -12), text, HORIZONTAL_ALIGNMENT_CENTER, wide, 22, 6, Color(0, 0, 0, 0.6))
	draw_string(Kit.semi, at + Vector2(0, -12), text, HORIZONTAL_ALIGNMENT_CENTER, wide, 22, Kit.TEXT)
	# Signal bars, like on a phone.
	var bars := roundi(lerpf(5.0, 1.0, client.signal_lost()))
	var corner := c + Vector2(size.x * 0.40 - 70.0, size.y * -0.36 + 40.0)
	for i in 5:
		var tall := 7.0 + i * 5.0
		draw_rect(Rect2(corner + Vector2(i * 10.0, -tall), Vector2(7.0, tall)), Color(1, 1, 1, 0.9 if i < bars else 0.22))


func _scope(c: Vector2, hot: bool) -> void:
	var r := size.y * 0.42
	var dark := Color(0.01, 0.012, 0.016, 1.0)
	# A thick ring drawn so its inside edge is the lens.
	var reach := size.length() * 0.6
	draw_arc(c, r + reach * 0.5, 0, TAU, 96, dark, reach)
	draw_arc(c, r, 0, TAU, 128, Color(0, 0, 0, 0.9), 6.0, true)
	var line := Color(0.75, 0.95, 1.0, 0.75) if hot else Color(0, 0, 0, 0.85)
	draw_line(c - Vector2(r, 0), c - Vector2(26, 0), line, 2.0)
	draw_line(c + Vector2(26, 0), c + Vector2(r, 0), line, 2.0)
	draw_line(c + Vector2(0, 26), c + Vector2(0, r), line, 2.0)
	draw_line(c - Vector2(0, r), c - Vector2(0, 26), line, 2.0)
	draw_line(c - Vector2(26, 0), c + Vector2(26, 0), Color(0, 0, 0, 0.55), 1.0)
	draw_line(c - Vector2(0, 26), c + Vector2(0, 26), Color(0, 0, 0, 0.55), 1.0)
	var on_target := client.aim_target != null
	draw_circle(c, 2.4, Color(1.0, 0.25, 0.18))
	if on_target:
		draw_arc(c, 9.0, 0, TAU, 28, Color(1.0, 0.35, 0.25, 0.9), 1.6, true)


func _damage_arc(c: Vector2, a: Dictionary) -> void:
	var to: Vector3 = a.from - client.state.pos
	if Vector2(to.x, to.z).length() < 0.3:
		return
	# 0 = straight ahead, positive = to the right
	var angle := wrapf(atan2(to.x, -to.z) + client.yaw, -PI, PI)
	var mid := angle - PI * 0.5
	var alpha := clampf(a.life / 0.9, 0.0, 1.0)
	var r := size.y * 0.21
	var wide: float = 0.16 + a.size * 0.22
	draw_arc(c, r, mid - wide, mid + wide, 20, Color(0, 0, 0, 0.35 * alpha), 13.0, true)
	draw_arc(c, r, mid - wide, mid + wide, 20, Color(1.0, 0.22, 0.14, 0.9 * alpha), 8.0, true)


## A grenade lies close enough to hurt: a little picture of one, on the side where it is.
func _grenade_mark(c: Vector2, at: Vector3, radius: float) -> void:
	var to := at - client.state.pos
	var flat := Vector2(to.x, to.z).length()
	var angle := wrapf(atan2(to.x, -to.z) + client.yaw, -PI, PI) - PI * 0.5 if flat > 0.25 else PI * 0.5
	var p := c + Vector2.from_angle(angle) * size.y * 0.26
	var near := 1.0 - clampf(flat / (radius + 1.2), 0.0, 1.0)
	var beat := 0.5 + 0.5 * sin(ViewClock.now() * (10.0 + near * 8.0))
	var edge := Color(1.0, 0.30, 0.18, 0.75 + 0.25 * beat)
	var r := 20.0 + near * 5.0
	draw_circle(p, r, Color(0.05, 0.07, 0.10, 0.72))
	draw_arc(p, r, 0.0, TAU, 32, edge, 2.6, true)
	# an arrow on the rim, pointing at it
	var out := Vector2.from_angle(angle)
	var side := out.orthogonal()
	draw_colored_polygon(PackedVector2Array([p + out * (r + 10.0), p + out * (r + 2.0) + side * 6.5, p + out * (r + 2.0) - side * 6.5]), edge)
	var k := r / 20.0
	var body := Color(0.93, 0.95, 0.97)
	draw_circle(p + Vector2(0, 3.0) * k, 7.6 * k, body)
	draw_rect(Rect2(p + Vector2(-3.0, -8.6) * k, Vector2(6.0, 4.5) * k), body)
	draw_line(p + Vector2(2.0, -8.6) * k, p + Vector2(8.6, -4.0) * k, body, 2.4 * k, true)
	draw_line(p + Vector2(8.6, -4.0) * k, p + Vector2(9.6, 2.5) * k, body, 2.4 * k, true)
	draw_arc(p + Vector2(-5.4, -7.6) * k, 2.9 * k, 0.0, TAU, 14, body, 1.7 * k, true)


func _edges(color: Color) -> void:
	var clear := Color(color, 0.0)
	var w := size.x * 0.16
	var h := size.y * 0.20
	var a := Vector2.ZERO
	var b := Vector2(size.x, 0)
	var e := size
	var f := Vector2(0, size.y)
	var ia := Vector2(w, h)
	var ib := Vector2(size.x - w, h)
	var ie := Vector2(size.x - w, size.y - h)
	var jf := Vector2(w, size.y - h)
	for q: Array in [[a, b, ib, ia], [b, e, ie, ib], [e, f, jf, ie], [f, a, ia, jf]]:
		draw_polygon(PackedVector2Array(q), PackedColorArray([color, color, clear, clear]))
