class_name HudCanvas
extends Control
## Everything on the HUD that is drawn as shapes: crosshair, hit marks, scope, damage arcs.

const PINGED := Color(1.0, 0.13, 0.10, 0.94)
const PINGED_DECOY := Color(1.0, 0.90, 0.12, 0.94)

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
var _daze := ColorRect.new()
var _again := BackBufferCopy.new() ## lets the last one see what the others did to the picture
var spot_denied := 0.0 ## the claymore couldn't stand there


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
	_again.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_again.show_behind_parent = true
	_again.visible = false
	add_child(_again)
	_daze.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_daze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_daze.show_behind_parent = true
	_daze.visible = false
	var daze := ShaderMaterial.new()
	daze.shader = load("res://shaders/daze.gdshader")
	_daze.material = daze
	add_child(_daze)


func _process(dt: float) -> void:
	hit_time = maxf(0.0, hit_time - dt)
	hurt_flash = maxf(0.0, hurt_flash - dt * 1.8)
	var lost := client.signal_lost() if client != null else 0.0
	_snow.visible = lost > 0.0
	if lost > 0.0:
		(_snow.material as ShaderMaterial).set_shader_parameter("amount", lost)
	var dazed := client.daze_strength() if client != null else 0.0
	_daze.visible = dazed > 0.0
	_again.visible = dazed > 0.0 and (_heat.visible or _snow.visible)
	if dazed > 0.0:
		(_daze.material as ShaderMaterial).set_shader_parameter("amount", dazed)
		(_daze.material as ShaderMaterial).set_shader_parameter("white", client.daze_white())
	spot_denied = maxf(0.0, spot_denied - dt)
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
	var blind := client.daze_strength() > 0.5 # then these don't help either
	if not blind:
		_marks()
		_squad_marks()
	var under := client.under_water()
	if under > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.21, 0.23, 0.80 * under))
	if not client.alive:
		return
	var d := client.kit
	var s := client.state

	# Red edges when hurt or nearly dead
	var low := 1.0 - clampf(float(client.health) / maxf(d.health * 0.35, 1.0), 0.0, 1.0)
	var red := maxf(hurt_flash * 0.55, low * (0.32 + 0.10 * sin(ViewClock.now() * 6.0)))
	if red > 0.01:
		_edges(Color(0.85, 0.10, 0.06, red))
	if client.is_burning:
		var t := ViewClock.now()
		_edges(Color(1.0, 0.42, 0.06, 0.42 + 0.10 * sin(t * 13.0) + 0.06 * sin(t * 31.0)))
	if heal_flash > 0.01:
		_edges(Color(0.25, 0.90, 0.45, heal_flash * 0.35))

	for a in arcs:
		_damage_arc(c, a)
	if not blind:
		for one in client.grenades.dangers(s.pos, client.my_team()):
			_grenade_mark(c, one[0], one[1])

	var g := d.weapon(s.slot)
	var hot := client.infrared
	if hot != _heat.visible:
		_heat.visible = hot
	if hot:
		var glass := client.glass
		var m := _heat.material as ShaderMaterial
		m.set_shader_parameter("lens_at", glass[0] if not glass.is_empty() else Vector2.ZERO)
		m.set_shader_parameter("lens_turn", CharacterModel.glass_turn(glass))
	if s.car_on:
		_car_sight(c, d, s)
	elif s.holding and d.grenade.kind == GrenadeDef.Kind.CLAYMORE:
		_mine_help(c)
	elif s.holding:
		_nade_help(c, d.grenade, s)
	elif client.scoped():
		SightArt.scope(self, c, size, hot, client.aim_target != null, MySights.shape(g.model, Sights.Kind.SCOPE), MySights.color(g.model, Sights.Kind.SCOPE))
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
		var done := clampf(1.0 - float(s.reload_t) / (g.reload_ticks() if g.one_at_a_time else g.whole_ticks(s.loaded())), 0.0, 1.0)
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
	if up > 0.85 and Sights.kind(g.model, MySights.of(g.model)) == Sights.Kind.DOT:
		SightArt.dot(self, c, MySights.shape(g.model), MySights.color(g.model))
	if g.kind == WeaponDef.Kind.LAUNCH and s.draw_t == 0:
		_ranges(c, g, up)
	if s.draw_t > 0 or s.stow_t > 0:
		return
	color.a = clampf(1.0 - up * 1.6, 0.0, 1.0)
	if color.a <= 0.0:
		return
	if g.kind == WeaponDef.Kind.SWING:
		for side: float in [0.0, PI]:
			draw_arc(c, 13.0, side - 0.55, side + 0.55, 12, Color(0, 0, 0, 0.55 * color.a), 4.5, true)
			draw_arc(c, 13.0, side - 0.55, side + 0.55, 12, color, 2.2, true)
		draw_circle(c, 1.8, color)
		return
	var kind: String = WeaponModel.KINDS.get(g.model, "")
	var spread := _angle_px(Loadout.spread_degrees(s, g))
	if g.pellets > 1: # as far as any of the pellets can go
		_gap = lerpf(_gap, maxf(spread + _angle_px(g.pattern), 9.0), 0.35)
		for i in 4:
			var a := PI * 0.25 + i * PI * 0.5
			draw_arc(c, _gap, a - 0.42, a + 0.42, 14, Color(0, 0, 0, 0.55 * color.a), 4.5, true)
			draw_arc(c, _gap, a - 0.42, a + 0.42, 14, color, 2.2, true)
		draw_circle(c, 1.8, color)
		return
	_gap = lerpf(_gap, maxf(spread, 5.0), 0.35)
	var long := 6.0 if kind == "pistol" else 9.0
	for v: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		if v == Vector2.UP and kind == "smg" or v == Vector2.DOWN and g.kind == WeaponDef.Kind.LAUNCH:
			continue
		_tick(c + v * _gap, c + v * (_gap + long), color)
	draw_circle(c, 1.6, color)


## Carl's rounds drop on the way. These lines show how far: put the target on the line for its distance.
func _ranges(c: Vector2, g: WeaponDef, up: float) -> void:
	var color := Color(1.0, 0.76, 0.30, lerpf(0.55, 0.95, up))
	for meters: float in [20.0, 35.0, 50.0]:
		var time := meters / g.shell.throw_speed
		var y := _angle_px(rad_to_deg(atan(g.shell.gravity * time * time * 0.5 / meters)))
		var wide := 13.0 - meters * 0.12
		_tick(c + Vector2(-wide, y), c + Vector2(wide, y), color)
		draw_string_outline(Kit.semi, c + Vector2(wide + 7.0, y + 5.0), "%d" % meters, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.55 * color.a))
		draw_string(Kit.semi, c + Vector2(wide + 7.0, y + 5.0), "%d" % meters, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, color)


## With the claymore in the hands.
func _mine_help(c: Vector2) -> void:
	draw_circle(c, 2.0, Color(0.96, 0.98, 1.0, 0.8))
	var first := InputSetup.hint("fire") + ": place" if client.mine_fits else "Aim at the ground or a wall"
	_help("%s    %s: put away" % [first, InputSetup.hint("grenade")], Kit.TEXT if spot_denied <= 0.0 else Kit.BAD.lightened(0.2))


## With a grenade in the hand: a ring that fills up while it's pulled back. The little mark on it is as hard as the
## quick throw.
func _nade_help(c: Vector2, n: GrenadeDef, s: PlayerState) -> void:
	draw_circle(c, 2.0, Color(0.96, 0.98, 1.0, 0.9))
	if s.throw_t > 0:
		return
	var pulled := s.pulled()
	var top := -PI * 0.5
	draw_arc(c, 24.0, 0, TAU, 40, Color(0, 0, 0, 0.35), 5.0, true)
	draw_arc(c, 24.0, 0, TAU, 40, Color(1, 1, 1, 0.22), 2.0, true)
	if pulled > 0.0:
		draw_arc(c, 24.0, top, top + TAU * pulled, 40, Kit.ACCENT if pulled >= 1.0 else Color(1, 1, 1, 0.95), 3.4, true)
	var way := Vector2.from_angle(top + TAU * float(n.quick_pull()) / Loadout.PULL_TICKS)
	draw_line(c + way * 20.0, c + way * 29.0, Color(1, 1, 1, 0.85), 2.0, true)
	if pulled <= 0.0:
		_help("%s: lob it    Hold %s: pull back and throw" % [InputSetup.hint("fire"), InputSetup.hint("grenade" if InputSetup.using_pad else "fire").to_lower() if not InputSetup.using_pad else InputSetup.hint("grenade")], Kit.TEXT)
	else:
		_help("%s: don't throw" % InputSetup.hint("aim"), Color(Kit.TEXT, 0.8))


func _help(text: String, color: Color) -> void:
	var at := Vector2(0.0, size.y * 0.60)
	draw_string_outline(Kit.semi, at, text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, 6, Color(0, 0, 0, 0.6 * color.a))
	draw_string(Kit.semi, at, text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, color)


## Enemies that a ping grenade found, also through walls. Tucker's copies show up in another color.
func _marks() -> void:
	var cam := client.camera
	for r: RemotePlayer in client.remotes.values():
		if not r.shown or not (r.shown_flags & Protocol.F_MARKED) or r.team == client.my_team() or r.kit == null:
			continue
		var at := r.shown_pos + Vector3(0, r.kit.height(r.shown_crouch) + 0.42, 0)
		if cam.is_position_behind(at):
			continue
		var p := cam.unproject_position(at)
		var k := clampf(26.0 / maxf(cam.global_position.distance_to(at), 1.0), 0.75, 1.7) * (1.0 + 0.08 * sin(ViewClock.now() * 9.0))
		var shape := PackedVector2Array([p + Vector2(0, 11) * k, p + Vector2(-9, -3) * k, p + Vector2(0, -11) * k, p + Vector2(9, -3) * k])
		draw_colored_polygon(shape, PINGED_DECOY if r.decoy_of_someone else PINGED)
		shape.append(shape[0])
		draw_polyline(shape, Color(0.08, 0.04, 0.0, 0.85), 2.4 * k, true)
		draw_circle(p + Vector2(0, -2) * k, 2.6 * k, Color(1.0, 0.96, 0.85))


## Where somebody in our squad points, with the distance. Out of view it stays at the edge of the screen.
func _squad_marks() -> void:
	var cam := client.camera
	var c := size * 0.5
	for id: int in client.squad_marks.keys():
		var m := client.squad_marks[id]
		var a := m.strength()
		if a <= 0.0 or not client.roster.has(id):
			client.squad_marks.erase(id)
			continue
		var local := cam.global_transform.affine_inverse() * m.at
		var p := cam.unproject_position(m.at) if local.z < -0.05 else c + Vector2(local.x, -local.y).normalized() * size.length()
		var room := size * 0.5 - Vector2(70, 200)
		var off := p - c
		var over := maxf(absf(off.x) / room.x, absf(off.y) / room.y)
		if local.z >= -0.05 and over < 1.0:
			over = 0.0001
		if over > 1.0 or local.z >= -0.05:
			p = c + off / maxf(over, 0.0001)
		var color := Color(Kit.GOOD.lightened(0.12), a)
		var pin := PackedVector2Array([p, p + Vector2(-8, -13), p + Vector2(0, -26), p + Vector2(8, -13)])
		draw_colored_polygon(pin, color)
		pin.append(pin[0])
		draw_polyline(pin, Color(0.02, 0.06, 0.03, 0.9 * a), 2.0, true)
		var text := "%s   %d m" % [client.roster[id].name if id != client.my_id else "You", roundi(cam.global_position.distance_to(m.at))]
		draw_string_outline(Kit.semi, p + Vector2(-110, -33), text, HORIZONTAL_ALIGNMENT_CENTER, 220, 17, 5, Color(0, 0, 0, 0.7 * a))
		draw_string(Kit.semi, p + Vector2(-110, -33), text, HORIZONTAL_ALIGNMENT_CENTER, 220, 17, color)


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
