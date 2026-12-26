class_name WeaponsPage
extends VBoxContainer
## Which guns and grenade you take along, and what is on every gun. Opens from the main menu and
## from the class screen.
##
## Every class has a place for its main gun (see "places"); the second weapon and the grenade are
## the same for all of them. What can be picked is written in the files of the classes.

signal finished
signal saved

## One place for something to pick: "Jim's main gun", or the grenade that everybody has.
class Place:
	var who := "" ## whose it is
	var class_index := 0 ## whose hands hold it in the picture
	var things: Array[Resource] = [] ## guns, or grenades
	var now := 0
	var pick: Callable

const DOT_BUTTON := Vector2(64, 40)

var _defs: Array[ClassDef]
var _team := GameConst.TEAM_BLUE
var _start := 0
var _places: Array[Place] = []
var _at := 0
var _sights_before := {}
var _gear_before := {}
var _done := false
var _list := Kit.column(6)
var _rows := Kit.column(4)
var _title: Label
var _numbers := HBoxContainer.new()
var _gun_picture: GunPicture
var _sight_picture: SightPicture
var _wheel_room := AspectRatioContainer.new() ## where the gun's picture is otherwise
var _wheel: ColorWheel


## "start" is the class whose gun shows first.
static func create(defs: Array[ClassDef], team: int, start: int) -> WeaponsPage:
	var p := WeaponsPage.new()
	p._defs = defs
	p._team = team
	p._start = start
	return p


func _ready() -> void:
	_sights_before = (Settings.values.sights as Dictionary).duplicate(true)
	_gear_before = (Settings.values.gear as Dictionary).duplicate(true)
	add_theme_constant_override("separation", 12)
	var save := Kit.button("Save", _on_save, true)
	save.custom_minimum_size.x = 120
	var back := Kit.button("Cancel", _on_cancel)
	back.custom_minimum_size.x = 100
	add_child(Kit.line_of([Kit.label("Weapons", 34, Kit.TEXT, Kit.bold), Kit.spacer(), back, save]))
	_find_places()
	_at = clampi(_start, 0, _places.size() - 1)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(body)
	var left := Kit.scroller(_list)
	left.size_flags_horizontal = Control.SIZE_FILL
	left.custom_minimum_size.x = 220
	body.add_child(left)
	var right := Kit.column(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	_title = Kit.label("", 27, Kit.TEXT, Kit.bold)
	right.add_child(_title)
	var pictures := HBoxContainer.new()
	pictures.add_theme_constant_override("separation", 12)
	pictures.custom_minimum_size.y = 96
	pictures.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(pictures)
	_gun_picture = GunPicture.new()
	_sight_picture = SightPicture.new()
	_sight_picture.defs = _defs
	for c: Control in [_gun_picture, _wheel_room, _sight_picture]:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pictures.add_child(c)
	_numbers.add_theme_constant_override("separation", 30)
	right.add_child(_numbers)
	var rows := Kit.scroller(_rows)
	resized.connect(func() -> void:
		rows.custom_minimum_size.y = clampf(size.y - 290.0, 150.0, 226.0)
		_fit_list())
	rows.size_flags_vertical = Control.SIZE_FILL
	right.add_child(rows)
	_fill()
	save.grab_focus.call_deferred(not InputSetup.using_pad)


func _find_places() -> void:
	for i in _defs.size():
		var d := _defs[i]
		_add_place(d.display_name, i, d.primaries, MyGear.main_of(d), func(k: int) -> void: MyGear.pick_main(d, k))
	var hands := clampi(_start, 0, _defs.size() - 1)
	if _defs[hands].secondaries.size() < 2:
		hands = 0
	var without := _defs.filter(func(d: ClassDef) -> bool: return d.secondaries.size() < 2)
	_add_place("Everyone" + ("" if without.is_empty() else " but " + without[0].display_name), hands, _defs[0].secondaries, MyGear.second(_defs), func(k: int) -> void: MyGear.pick_second(_defs, k))
	_add_place("Everyone", hands, _defs[0].grenades, MyGear.nade(_defs), func(k: int) -> void: MyGear.pick_nade(_defs, k))


func _add_place(who: String, class_index: int, things: Array, now: int, pick: Callable) -> void:
	var p := Place.new()
	p.who = who
	p.class_index = class_index
	p.things.assign(things)
	p.now = now
	p.pick = pick
	_places.append(p)


## The gun in this place, or null if it's a grenade.
func _gun() -> WeaponDef:
	var p := _places[_at]
	return p.things[p.now] as WeaponDef


func _fill() -> void:
	var focus := Kit.focus_place(_list)
	Kit.empty(_list)
	for i in _places.size():
		var p := _places[i]
		var b := Kit.button("", func() -> void:
			_at = i
			_fill())
		b.custom_minimum_size = Vector2(0, 58)
		var words := Kit.column(-4)
		words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		words.offset_left = 14
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_child(Kit.label(p.things[p.now].display_name, 22, Kit.TEXT, Kit.semi))
		words.add_child(Kit.label(p.who, 17, Kit.DIM))
		for w: Control in words.get_children():
			w.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(words)
		b.tooltip_text = ""
		if i == _at:
			for state: String in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(state, Kit.box(Kit.FIELD_HOVER, 6, 14, 8, Kit.ACCENT))
		_list.add_child(b)
	Kit.focus_again(_list, focus)
	_fit_list()
	_fill_rows()


## In a small window the buttons on the left get a bit flatter, so that all of them show at once.
func _fit_list() -> void:
	var tall := clampf((size.y - 74.0 - 6.0 * (_places.size() - 1)) / _places.size(), 47.0, 58.0)
	for b: Control in _list.get_children():
		b.custom_minimum_size.y = tall


func _fill_rows() -> void:
	var focus := Kit.focus_place(_rows)
	Kit.empty(_rows)
	Kit.empty(_numbers)
	Kit.empty(_wheel_room)
	_wheel = null
	var place := _places[_at]
	var g := _gun()
	_title.text = place.things[place.now].display_name
	for fact: Array in (ClassInfo.gun(g) if g != null else ClassInfo.nade(place.things[place.now])):
		var both := Kit.column(-5)
		both.add_child(Kit.label(fact[1], 22, Kit.TEXT, Kit.semi))
		both.add_child(Kit.label(fact[0], 17, Kit.DIM))
		_numbers.add_child(both)
	if place.things.size() > 1:
		var names: Array[String] = []
		for q in place.things:
			names.append(q.display_name)
		_rows.add_child(_row("Weapon" if g != null else "Type", Kit.choice(names, place.now, func(i: int) -> void:
			place.now = i
			place.pick.call(i)
			_fill())))
	if g != null:
		_sight_rows(g)
	else:
		_rows.add_child(Kit.note((place.things[place.now] as GrenadeDef).text, Kit.TEXT, 20))
		_rows.add_child(Kit.note("One at a time. A new one %d seconds after using it." % roundi((place.things[place.now] as GrenadeDef).again), Kit.DIM, 17))
	Kit.focus_again(_rows, focus)
	_show()


func _sight_rows(g: WeaponDef) -> void:
	var titles: Array[String] = []
	for i in Sights.list(g.model).size():
		var is_iron := Sights.kind(g.model, i) == Sights.Kind.IRON
		titles.append(("Iron: " + Sights.title(g.model, i).to_lower()) if is_iron else Sights.title(g.model, i))
	if titles.is_empty():
		return
	_rows.add_child(_row("Sight", Kit.choice(titles, MySights.of(g.model), func(i: int) -> void:
		MySights.pick(g.model, i)
		_fill_rows())))
	var kind := Sights.kind(g.model, MySights.of(g.model))
	if kind != Sights.Kind.IRON:
		_rows.add_child(_row("Shape", _shapes(g.model, kind)))
		_rows.add_child(_row("Color", _colors(g.model, kind)))
		if MySights.color_pick(g.model, kind) == Sights.OWN:
			_wheel = ColorWheel.create(MySights.own(g.model, kind), 96.0)
			_wheel_room.add_child(_wheel)
			_wheel.changed.connect(func(c: Color) -> void:
				MySights.pick_own(g.model, kind, c)
				for n in _rows.find_children("*", "Button", true, false):
					(n as Button).queue_redraw()
				_sight_picture.repaint())
	_rows.add_child(Kit.note("Sights change only the look. Damage, spread and speed stay the same.", Kit.DIM, 17))


func _show() -> void:
	var place := _places[_at]
	var g := _gun()
	_gun_picture.visible = _wheel == null
	_wheel_room.visible = _wheel != null
	_sight_picture.visible = g != null
	if g == null:
		_gun_picture.show_thing((place.things[place.now] as GrenadeDef).model, _team, 0)
		return
	var sight := MySights.of(g.model)
	_gun_picture.show_thing(g.model, _team, sight)
	_sight_picture.show_view(place.class_index, g, _team, sight)


func _row(title: String, control: Control) -> Control:
	var name_label := Kit.label(title, 21, Kit.DIM)
	name_label.custom_minimum_size.x = 66
	var line := Kit.line_of([name_label, control])
	line.custom_minimum_size.y = 44
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return line


## What can glow in this sight, drawn on the buttons in the chosen color.
func _shapes(gun: String, kind: Sights.Kind) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	var names := Sights.MARKS if kind == Sights.Kind.SCOPE else Sights.SHAPES
	for i in names.size():
		var b := _picture_button(i == MySights.shape(gun, kind), names[i], func() -> void:
			MySights.pick_shape(gun, kind, i)
			_fill_rows())
		b.draw.connect(func() -> void:
			var c := (b.size * 0.5).floor()
			if kind == Sights.Kind.SCOPE:
				b.draw_rect(Rect2(Vector2(7, 7), b.size - Vector2(14, 14)), Color(0.62, 0.70, 0.78))
				SightArt.middle(b, c, i, MySights.color(gun, kind), 24.0, 1.1)
			else:
				SightArt.dot(b, c, i, MySights.color(gun, kind), 0.95))
		line.add_child(b)
	return line


## Five colors, and a sixth one that can be anything: picking it brings up the color wheel.
func _colors(gun: String, kind: Sights.Kind) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	for i in Sights.COLORS.size() + 1:
		var own := i == Sights.OWN
		var b := _picture_button(i == MySights.color_pick(gun, kind), "Your own color" if own else Sights.COLOR_NAMES[i], func() -> void:
			MySights.pick_color(gun, kind, i)
			_fill_rows())
		b.draw.connect(func() -> void:
			var c := (b.size * 0.5).floor()
			if own: # a little color wheel around it
				for k in 12:
					b.draw_arc(c, 13.0, TAU * k / 12.0, TAU * (k + 1.1) / 12.0, 5, Color.from_hsv(k / 12.0, 0.85, 1.0), 4.0, true)
			b.draw_circle(c, 9.0, MySights.own(gun, kind) if own else Sights.COLORS[i], true, -1.0, true))
		line.add_child(b)
	return line


func _picture_button(on: bool, title: String, action: Callable) -> Button:
	var b := Kit.button("", action)
	b.custom_minimum_size = DOT_BUTTON
	b.tooltip_text = title
	for state: String in ["normal", "hover", "pressed"]:
		var box := Kit.box(Kit.FIELD_HOVER if state == "hover" else Kit.INK, 6, 8, 6, Kit.ACCENT if on else Kit.LINE)
		box.set_border_width_all(2 if on else 1)
		b.add_theme_stylebox_override(state, box)
	return b


func _on_save() -> void:
	_done = true
	Settings.save_file()
	saved.emit()
	finished.emit()


func _on_cancel() -> void:
	_done = true
	Settings.put("sights", _sights_before)
	Settings.put("gear", _gear_before)
	finished.emit()


## The page closes by itself when the match moves to another host. Then keep what was changed.
func _exit_tree() -> void:
	if not _done:
		_done = true
		Settings.save_file()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_cancel()


# --- The two pictures ---------------------------------------------------------------------------

## A gun or a grenade from the side, slowly turning back and forth.
class GunPicture:
	extends SubViewportContainer
	var _vp := SubViewport.new()
	var _cam := Camera3D.new()
	var _gun: Node3D
	var _time := 0.0
	var _whole := AABB()

	func _ready() -> void:
		stretch = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_vp.own_world_3d = true
		_vp.transparent_bg = true
		_vp.msaa_3d = Viewport.MSAA_4X
		_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		add_child(_vp)
		_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_vp.add_child(_cam)
		_cam.position = Vector3(2, 1, 0)
		_cam.rotation.y = PI * 0.5
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-42, 62, 0)
		sun.light_energy = 1.5
		_vp.add_child(sun)

	func show_thing(model: String, team: int, sight: int) -> void:
		if _gun != null:
			_gun.queue_free()
		if WeaponModel.KINDS.has(model) and model != "claymore":
			_gun = WeaponModel.create(model, team, false, sight)
		else:
			_gun = Node3D.new()
			Things.add(_gun, model, Things.material(GameConst.cloth_color(team)))
		_vp.add_child(_gun)
		_whole = AABB()
		for m: MeshInstance3D in _gun.find_children("*", "MeshInstance3D", true, false):
			if not m.visible:
				continue
			_whole = _whole.merge(m.mesh.get_aabb()) if _whole.size != Vector3.ZERO else m.mesh.get_aabb()
		_process(0.0)

	func _process(dt: float) -> void:
		_time += dt
		if _gun == null:
			return
		var small := _whole.size.z < 0.2 # a grenade
		_cam.size = maxf(maxf(_whole.size.y * (1.25 if not small else 1.7), _whole.size.z * 1.08 / maxf(size.x / maxf(size.y, 1.0), 0.5)), 0.24)
		var turn := Basis(Vector3.UP, sin(_time * 0.7) * 0.35 - (0.9 if small else 0.0)) * Basis(Vector3.BACK, 0.06)
		_gun.transform = Transform3D(turn, Vector3(0, 1, 0) - turn * _whole.get_center())


## What it looks like to aim with it, at somebody across the street.
class SightPicture:
	extends Control
	const WHOLE := Vector2i(1280, 720) ## the picture as in a match; the middle of it shows
	const PART := 0.56 ## how much of its height

	var defs: Array[ClassDef]
	var _vp := SubViewport.new()
	var _cam := Camera3D.new()
	var _hands := ViewModel.new()
	var _state := PlayerState.new()
	var _gun: WeaponDef
	var _sight := 0

	func _ready() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_vp.own_world_3d = true
		_vp.size = WHOLE
		_vp.msaa_3d = Viewport.MSAA_2X
		_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
		add_child(_vp)
		_vp.add_child(_cam)
		_cam.near = 0.04
		_cam.position = Vector3(-14, 1.62, 0.5)
		_cam.rotation = Vector3(-0.012, -PI * 0.5, 0.0)
		_cam.add_child(_hands)
		_state.on_ground = true
		_state.aim_t = 1000
		_scenery()
		var glow := Control.new()
		glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow.draw.connect(_draw_glow.bind(glow))
		add_child(glow)

	## A street, a wall and somebody to aim at.
	func _scenery() -> void:
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0.60, 0.72, 0.84)
		_vp.add_child(env)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-45, -60, 0)
		sun.light_energy = 1.2
		_vp.add_child(sun)
		for part: Array in [[Vector3(80, 0.2, 90), Vector3(16, -0.1, 0), Color(0.34, 0.35, 0.37)], [Vector3(0.4, 5.0, 90), Vector3(24, 2.5, 0), Color(0.70, 0.63, 0.53)],
			[Vector3(0.1, 2.1, 1.1), Vector3(23.75, 1.05, -2.6), Color(0.30, 0.36, 0.42)], [Vector3(0.1, 1.2, 1.7), Vector3(23.75, 1.6, 2.4), Color(0.36, 0.46, 0.54)]]:
			var m := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = part[0]
			m.mesh = box
			m.position = part[1]
			var mat := StandardMaterial3D.new()
			mat.albedo_color = part[2]
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.material_override = mat
			_vp.add_child(m)
		var enemy := CharacterModel.create(0, defs[0], GameConst.other_team(GameConst.my_side), 2, 23)
		_vp.add_child(enemy)
		enemy.position = Vector3(6.0, 0.0, 0.5)
		enemy.rotation.y = PI * 0.5
		var pose := CharacterModel.Pose.new()
		pose.flags = Protocol.F_ALIVE | Protocol.F_GROUND
		for i in 20:
			enemy.animate(0.05, pose, 0.0)

	func show_view(class_index: int, g: WeaponDef, team: int, sight: int) -> void:
		_gun = g
		_sight = sight
		_state.slot = 1 if g in defs[class_index].secondaries else 0
		_state.aim_t = 1000 if g.kind != WeaponDef.Kind.SWING else 0
		_hands.set_weapon(class_index, defs[class_index], g, team, int(Settings.num("look")), sight)
		_hands.visible = Sights.kind(g.model, sight) != Sights.Kind.SCOPE
		_cam.fov = GameClient.vertical_fov(GameClient.aim_view(g))
		for i in 30:
			_hands.update(0.05, _state, g, Vector2.ZERO)
		repaint()

	func repaint() -> void:
		for c in get_children():
			if c is Control:
				(c as Control).queue_redraw()

	func _process(dt: float) -> void:
		if _gun != null:
			_hands.update(dt, _state, _gun, Vector2.ZERO)
			queue_redraw()

	func _draw() -> void:
		var part := Vector2(size.x / maxf(size.y, 1.0), 1.0) * WHOLE.y * PART
		draw_texture_rect_region(_vp.get_texture(), Rect2(Vector2.ZERO, size), Rect2((Vector2(WHOLE) - part) * 0.5, part))

	func _draw_glow(on: Control) -> void:
		if _gun == null:
			return
		var c := (size * 0.5).floor()
		var k := size.y / (WHOLE.y * PART)
		match Sights.kind(_gun.model, _sight):
			Sights.Kind.DOT: SightArt.dot(on, c, MySights.shape(_gun.model), MySights.color(_gun.model), k)
			Sights.Kind.SCOPE: SightArt.scope(on, c, size * 1.12, false, false, MySights.shape(_gun.model, Sights.Kind.SCOPE), MySights.color(_gun.model, Sights.Kind.SCOPE))
