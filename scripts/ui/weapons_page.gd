class_name WeaponsPage
extends VBoxContainer
## What is on every gun. Opens from the main menu and from the class screen.
##
## Every class has places for guns (see "places"), and every place has a list of guns that fit
## there. There is one gun per place so far. Once a list is longer, a row to pick from it shows up
## above the sights by itself; what still has to be added then is saving and sending that choice.

signal finished
signal saved

## One place for a gun: "Jim's main gun", or the pistol that everybody has.
class Place:
	var who := "" ## whose gun it is
	var class_index := 0 ## whose hands hold it in the picture
	var guns: Array[WeaponDef] = []
	var now := 0

const DOT_BUTTON := Vector2(64, 40)

var _defs: Array[ClassDef]
var _team := GameConst.TEAM_BLUE
var _start := 0
var _places: Array[Place] = []
var _at := 0
var _before := {}
var _done := false
var _list := Kit.column(6)
var _rows := Kit.column(4)
var _title: Label
var _gun_picture: GunPicture
var _sight_picture: SightPicture


## "start" is the class whose gun shows first.
static func create(defs: Array[ClassDef], team: int, start: int) -> WeaponsPage:
	var p := WeaponsPage.new()
	p._defs = defs
	p._team = team
	p._start = start
	return p


func _ready() -> void:
	_before = (Settings.values.sights as Dictionary).duplicate(true)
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
	left.custom_minimum_size.x = 212
	body.add_child(left)
	var right := Kit.column(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	_title = Kit.label("", 27, Kit.TEXT, Kit.bold)
	right.add_child(_title)
	var pictures := HBoxContainer.new()
	pictures.add_theme_constant_override("separation", 12)
	pictures.custom_minimum_size.y = 150
	pictures.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(pictures)
	_gun_picture = GunPicture.new()
	_sight_picture = SightPicture.new()
	_sight_picture.defs = _defs
	for c: Control in [_gun_picture, _sight_picture]:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pictures.add_child(c)
	var rows := Kit.scroller(_rows)
	rows.custom_minimum_size.y = 176
	rows.size_flags_vertical = Control.SIZE_FILL
	right.add_child(rows)
	_fill()
	save.grab_focus.call_deferred(not InputSetup.using_pad)


func _find_places() -> void:
	for i in _defs.size():
		var p := Place.new()
		p.who = _defs[i].display_name
		p.class_index = i
		p.guns = [_defs[i].primary]
		_places.append(p)
	var last := Place.new()
	last.who = "Everybody"
	last.class_index = clampi(_start, 0, _defs.size() - 1)
	last.guns = [_defs[0].secondary]
	_places.append(last)


func _gun() -> WeaponDef:
	var p := _places[_at]
	return p.guns[p.now]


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
		words.add_child(Kit.label(p.guns[p.now].display_name, 22, Kit.TEXT, Kit.semi))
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
	_fill_rows()


func _fill_rows() -> void:
	var focus := Kit.focus_place(_rows)
	Kit.empty(_rows)
	var place := _places[_at]
	var g := _gun()
	_title.text = g.display_name
	if place.guns.size() > 1:
		var names: Array[String] = []
		for q in place.guns:
			names.append(q.display_name)
		_rows.add_child(_row("Weapon", Kit.choice(names, place.now, func(i: int) -> void:
			place.now = i
			_fill())))
	var titles: Array[String] = []
	for i in Sights.list(g.model).size():
		var is_iron := Sights.kind(g.model, i) == Sights.Kind.IRON
		titles.append(("Iron: " + Sights.title(g.model, i).to_lower()) if is_iron else Sights.title(g.model, i))
	_rows.add_child(_row("Sight", Kit.choice(titles, MySights.of(g.model), func(i: int) -> void:
		MySights.pick(g.model, i)
		_fill_rows())))
	if Sights.kind(g.model, MySights.of(g.model)) == Sights.Kind.DOT:
		_rows.add_child(_row("Shape", _shapes(g.model)))
		_rows.add_child(_row("Color", _colors(g.model)))
	_rows.add_child(Kit.note("Sights change only the look. Damage, spread and speed stay the same.", Kit.DIM, 17))
	Kit.focus_again(_rows, focus)
	_show()


func _show() -> void:
	var place := _places[_at]
	var sight := MySights.of(_gun().model)
	_gun_picture.show_gun(_gun().model, _team, sight)
	_sight_picture.show_view(place.class_index, _gun(), _team, sight)


func _row(title: String, control: Control) -> Control:
	var name_label := Kit.label(title, 21, Kit.DIM)
	name_label.custom_minimum_size.x = 62
	var line := Kit.line_of([name_label, control])
	line.custom_minimum_size.y = 44
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return line


## The four shapes, drawn on their buttons in the chosen color.
func _shapes(gun: String) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	for i in Sights.SHAPES.size():
		var b := _picture_button(i == MySights.shape(gun), Sights.SHAPES[i], func() -> void:
			MySights.pick_shape(gun, i)
			_fill_rows())
		b.draw.connect(func() -> void: SightArt.dot(b, (b.size * 0.5).floor(), i, Sights.COLORS[MySights.color(gun)], 0.95))
		line.add_child(b)
	return line


func _colors(gun: String) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	for i in Sights.COLORS.size():
		var b := _picture_button(i == MySights.color(gun), Sights.COLOR_NAMES[i], func() -> void:
			MySights.pick_color(gun, i)
			_fill_rows())
		b.draw.connect(func() -> void: b.draw_circle((b.size * 0.5).floor(), 9.0, Sights.COLORS[i], true, -1.0, true))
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
	Settings.put("sights", _before)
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

## A gun from the side, slowly turning back and forth.
class GunPicture:
	extends SubViewportContainer
	var _vp := SubViewport.new()
	var _cam := Camera3D.new()
	var _gun: WeaponModel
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

	func show_gun(model: String, team: int, sight: int) -> void:
		if _gun != null:
			_gun.queue_free()
		_gun = WeaponModel.create(model, team, false, sight)
		_vp.add_child(_gun)
		_whole = AABB()
		for m: MeshInstance3D in _gun.find_children("*", "MeshInstance3D", true, false):
			_whole = _whole.merge(m.mesh.get_aabb()) if _whole.size != Vector3.ZERO else m.mesh.get_aabb()
		_process(0.0)

	func _process(dt: float) -> void:
		_time += dt
		if _gun == null:
			return
		_cam.size = maxf(_whole.size.y * 1.25, _whole.size.z * 1.08 / maxf(size.x / maxf(size.y, 1.0), 0.5))
		var turn := Basis(Vector3.UP, sin(_time * 0.7) * 0.35) * Basis(Vector3.BACK, 0.06)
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
		_state.slot = 1 if g.model == "pistol" else 0
		_hands.set_weapon(class_index, defs[class_index], g, team, int(Settings.num("look")), sight)
		_hands.visible = Sights.kind(g.model, sight) != Sights.Kind.SCOPE
		_cam.fov = GameClient.vertical_fov(GameClient.aim_view(g))
		for i in 30:
			_hands.update(0.05, _state, g, Vector2.ZERO)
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
			Sights.Kind.DOT: SightArt.dot(on, c, MySights.shape(_gun.model), Sights.COLORS[MySights.color(_gun.model)], k)
			Sights.Kind.SCOPE: SightArt.scope(on, c, size * 1.12, false, false)
