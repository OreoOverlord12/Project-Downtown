class_name WeaponsPage
extends VBoxContainer
## Which weapons and grenade every character takes along, and what is on every gun. Opens from the main
## menu and from the class screen, and shows one character at a time: primary, secondary, melee, grenade.
## What can be picked is written in the files of the classes.
##
## This is also where all of that gets bought. Everything can be looked at before: clicking something
## that is locked only shows it, and the picture it shows in gets a price and a button.

signal finished
signal saved

## One place for something to pick, like the primary.
class Place:
	var title := ""
	var things: Array[Resource] = [] ## weapons, or grenades
	var now := 0 ## what they take along
	var shown := 0 ## what they're looking at: the same, or something that's still locked
	var pick: Callable

const DOT_BUTTON := Vector2(64, 40)

var _defs: Array[ClassDef]
var _team := GameConst.TEAM_BLUE
var _who := 0 ## the character that shows
var _places: Array[Place] = [] ## what this one takes along
var _at := 0
var _sight := 0 ## the sight they're looking at, on the gun they're looking at
var _sights_before := {}
var _gear_before := {}
var _done := false
var _small := false ## the window is small, or the text is big: leave out what isn't needed
var _list := Kit.column(6)
var _rows := Kit.column(4)
var _rows_room: Control
var _need := 221.0 ## the most room the rows have needed so far, so that the pictures don't jump around
var _name: Label
var _title: Label
var _type := Kit.label("", 20, Kit.DIM, Kit.semi)
var _tag := Kit.label("", 19, Kit.DIM, Kit.semi)
var _about: Label
var _numbers := HBoxContainer.new()
var _gun_picture: GunPicture
var _sight_picture: SightPicture
var _gun_side: Control
var _sight_side: Control
var _wheel_room := AspectRatioContainer.new() ## where the gun's picture is otherwise
var _wheel: ColorWheel


## "start" is the class that shows first.
static func create(defs: Array[ClassDef], team: int, start: int) -> WeaponsPage:
	var p := WeaponsPage.new()
	p._defs = defs
	p._team = team
	p._who = clampi(start, 0, defs.size() - 1)
	return p


func _ready() -> void:
	MyGear.settle(_defs)
	MySights.settle()
	_sights_before = (Settings.values.sights as Dictionary).duplicate(true)
	_gear_before = (Settings.values.gear as Dictionary).duplicate(true)
	add_theme_constant_override("separation", 12)
	var save := Kit.button("Save", _on_save, true)
	save.custom_minimum_size.x = 120
	var back := Kit.button("Cancel", _on_cancel)
	back.custom_minimum_size.x = 100
	_name = Kit.label("", 40, Kit.TEXT, Kit.bold)
	_name.custom_minimum_size.x = 116
	var names := _defs.map(func(d: ClassDef) -> String: return d.display_name)
	var people := Kit.choice(names, _who, _show_person)
	people.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(Kit.line_of([_name, people, Kit.spacer(), back, save]))
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(body)
	var left := Kit.scroller(_list)
	left.size_flags_horizontal = Control.SIZE_FILL
	left.custom_minimum_size.x = 220
	body.add_child(left)
	var right := Kit.column(6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	_title = Kit.label("", 27, Kit.TEXT, Kit.bold)
	_about = Kit.note("", Kit.DIM, 20)
	_about.autowrap_mode = TextServer.AUTOWRAP_OFF
	_about.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var words := Kit.column(-3)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(Kit.line_of([_title, _type, _tag], 12))
	words.add_child(_about)
	right.add_child(Kit.line_of([words, Tokenz.chip()]))
	var pictures := HBoxContainer.new()
	pictures.add_theme_constant_override("separation", 12)
	pictures.custom_minimum_size.y = 96
	pictures.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(pictures)
	_gun_picture = GunPicture.new()
	_sight_picture = SightPicture.new()
	_sight_picture.defs = _defs
	_gun_side = _side([_gun_picture, _wheel_room])
	_sight_side = _side([_sight_picture])
	pictures.add_child(_gun_side)
	pictures.add_child(_sight_side)
	_numbers.add_theme_constant_override("separation", 30)
	right.add_child(_numbers)
	var rows := Kit.scroller(_rows)
	resized.connect(func() -> void:
		var was := _small
		_small = size.y < 540.0
		_about.visible = not _small
		_need = 221.0
		_fit_rows()
		_fit_list()
		if was != _small and not _places.is_empty():
			_fill_rows.call_deferred())
	rows.size_flags_vertical = Control.SIZE_FILL
	right.add_child(rows)
	_rows_room = rows
	_rows.minimum_size_changed.connect(_fit_rows, CONNECT_DEFERRED)
	_show_person(_who)
	save.grab_focus.call_deferred(not InputSetup.using_pad)


## A picture with room on top of it, for the price of what it shows.
func _side(pictures: Array[Control]) -> Control:
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for p in pictures:
		m.add_child(p)
	return m


func _show_person(who: int) -> void:
	_who = who
	var d := _defs[who]
	_name.text = d.display_name
	_places.clear()
	_add_place("Primary", d.primaries, MyGear.main_of(d), func(k: int) -> void: MyGear.pick_main(d, k))
	_add_place("Secondary", d.secondaries, MyGear.second_of(d), func(k: int) -> void: MyGear.pick_second(d, k))
	_add_place("Melee", d.melees, MyGear.melee_of(d), func(k: int) -> void: MyGear.pick_melee(d, k))
	_add_place("Grenade", d.grenades, MyGear.nade_of(d), func(k: int) -> void: MyGear.pick_nade(d, k))
	_look_at(_at)


func _add_place(title: String, things: Array, now: int, pick: Callable) -> void:
	var p := Place.new()
	p.title = title
	p.things.assign(things)
	p.now = now
	p.shown = now
	p.pick = pick
	_places.append(p)


## Turns to one of the places, at what they have there.
func _look_at(at: int) -> void:
	_at = at
	_places[at].shown = _places[at].now
	_sight = MySights.of(_gun().model) if _gun() != null else 0
	_fill()


## The gun they're looking at, or null if it's a grenade.
func _gun() -> WeaponDef:
	var p := _places[_at]
	return p.things[p.shown] as WeaponDef


## What this weapon or grenade is sold as, or null if it's unlocked.
static func _offer(thing: Resource) -> Catalog.Item:
	if thing is WeaponDef:
		return Catalog.item(Catalog.gun_id((thing as WeaponDef).model)) if not Progress.owns_gun((thing as WeaponDef).model) else null
	return Catalog.item(Catalog.grenade_id((thing as GrenadeDef).model)) if not Progress.owns_grenade((thing as GrenadeDef).model) else null


## What it is, in a few words, for below its name.
static func _what(thing: Resource) -> String:
	if thing is WeaponDef:
		return (thing as WeaponDef).type_name
	return "Mine" if (thing as GrenadeDef).kind == GrenadeDef.Kind.CLAYMORE else "Grenade"


func _fill() -> void:
	var focus := Kit.focus_place(_list)
	Kit.empty(_list)
	for i in _places.size():
		var p := _places[i]
		var b := Kit.button("", _look_at.bind(i))
		b.custom_minimum_size = Vector2(0, 66)
		var words := Kit.column(-4)
		words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		words.offset_left = 14
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_child(Kit.label(p.title, 24, Kit.TEXT, Kit.semi))
		words.add_child(Kit.label(p.things[p.now].get("display_name"), 18, Kit.DIM))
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


## In a narrow window the sights need two lines. The pictures get a bit smaller then.
func _fit_rows() -> void:
	if _rows.size.x > size.x - 280.0: # before that they don't have their width yet
		_need = maxf(_need, _rows.get_combined_minimum_size().y)
	var above := (214.0 if _small else 225.0) + _numbers.get_combined_minimum_size().y # with the smallest picture that still shows something
	_rows_room.custom_minimum_size.y = clampf(size.y - above, 150.0, _need + 5.0)


## In a small window the buttons on the left get a bit flatter, so that all of them show at once.
func _fit_list() -> void:
	var tall := clampf((size.y - 74.0 - 6.0 * (_places.size() - 1)) / _places.size(), 47.0, 66.0)
	for b: Control in _list.get_children():
		b.custom_minimum_size.y = tall


func _fill_rows() -> void:
	var focus := Kit.focus_place(_rows)
	Kit.empty(_rows)
	Kit.empty(_wheel_room)
	_wheel = null
	var place := _places[_at]
	var g := _gun()
	var thing := place.things[place.shown]
	var locked := _offer(thing) != null
	_title.text = thing.get("display_name")
	_type.text = _what(thing) if _what(thing) != _title.text else ""
	_tag.text = "Locked" if locked else ("Equipped" if place.shown == place.now else "")
	_tag.add_theme_color_override("font_color", Kit.DIM if locked else Kit.ACCENT)
	_about.text = Catalog.ABOUT_GUNS.get(g.model, "") if g != null else (thing as GrenadeDef).text
	_fill_numbers()
	if place.things.size() > 1:
		var buttons: Array[Control] = []
		for i in place.things.size():
			buttons.append(_pick_button(place.things[i].get("display_name"), i == place.now, i == place.shown, _offer(place.things[i]), _on_thing.bind(i), _what(place.things[i]) if _at < 2 else ""))
		_rows.add_child(_row("Weapon" if g != null else "Type", _flow(buttons)))
	if g != null:
		_sight_rows(g)
	else:
		_rows.add_child(Kit.note("One at a time. A new one %d seconds after using it." % roundi((thing as GrenadeDef).again), Kit.DIM, 17))
	Kit.focus_again(_rows, focus)
	_link_up.call_deferred()
	_show()


## With the arrow keys or a controller: from the list on the left to what's there to pick, and back,
## whatever shape the window has.
func _link_up() -> void:
	var rows := _rows.find_children("*", "HFlowContainer", true, false)
	if rows.is_empty() or _at >= _list.get_child_count():
		return
	for b: Control in _list.get_children():
		b.focus_neighbor_right = b.get_path_to(rows[0].get_child(0))
	for row in rows:
		var first := row.get_child(0) as Control
		first.focus_neighbor_left = first.get_path_to(_list.get_child(_at))


## The numbers of the gun or grenade. If it isn't the one they have, what theirs does is below them.
func _fill_numbers() -> void:
	Kit.empty(_numbers)
	var place := _places[_at]
	var facts := func(thing: Resource) -> Array: return ClassInfo.gun(thing) if thing is WeaponDef else ClassInfo.nade(thing)
	var theirs := {}
	if place.shown != place.now:
		for fact: Array in facts.call(place.things[place.now]):
			theirs[fact[0]] = fact[1]
	for fact: Array in facts.call(place.things[place.shown]):
		var both := Kit.column(-5)
		both.add_child(Kit.label(fact[1], 22, Kit.TEXT, Kit.semi))
		both.add_child(Kit.label(fact[0], 17, Kit.DIM))
		if not theirs.is_empty():
			var same: bool = theirs.get(fact[0], "") == fact[1]
			var now: String = theirs.get(fact[0], "")
			both.add_child(Kit.label("same" if same else ("now " + now.left(1).to_lower() + now.substr(1) if now != "" else ""), 16, Color(Kit.DIM, 0.7) if same else Kit.ACCENT))
		_numbers.add_child(both)
	_fit_rows.call_deferred()


## Something unlocked goes right into their hands. The rest is only shown.
func _on_thing(i: int) -> void:
	var place := _places[_at]
	var gun := place.things[i] as WeaponDef
	place.shown = i
	if _offer(place.things[i]) == null:
		place.now = i
		place.pick.call(i)
	_sight = MySights.of(gun.model) if gun != null else 0
	_fill()


func _on_sight(i: int) -> void:
	_sight = i
	if Progress.owns_sight(_gun().model, i):
		MySights.pick(_gun().model, i)
	_fill_rows()


func _sight_rows(g: WeaponDef) -> void:
	var buttons: Array[Control] = []
	var now := MySights.of(g.model)
	for i in Sights.list(g.model).size():
		var title := Sights.title(g.model, i)
		if Sights.kind(g.model, i) == Sights.Kind.IRON:
			title = "Iron: " + title.to_lower()
		buttons.append(_pick_button(title, i == now, i == _sight, Catalog.item(Catalog.sight_id(g.model, i)) if not Progress.owns_sight(g.model, i) else null, _on_sight.bind(i)))
	if buttons.is_empty():
		return
	_rows.add_child(_row("Sight", _flow(buttons)))
	var kind := Sights.kind(g.model, _sight)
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
	if not _small:
		_rows.add_child(Kit.note("Sights change only the look. Damage, spread and speed stay the same.", Kit.DIM, 17))


func _show() -> void:
	var place := _places[_at]
	var g := _gun()
	_gun_picture.visible = _wheel == null
	_wheel_room.visible = _wheel != null
	_sight_side.visible = g != null
	_gun_side.visible = g == null or g.model != "fists" # there's nothing to see but the hands, and the other picture has those
	_price_on(_gun_side, _offer(place.things[place.shown]))
	_price_on(_sight_side, Catalog.item(Catalog.sight_id(g.model, _sight)) if g != null and not Progress.owns_sight(g.model, _sight) else null)
	if g == null:
		_gun_picture.show_thing((place.things[place.shown] as GrenadeDef).model, _team, 0)
		return
	_gun_picture.show_thing(g.model, _team, _sight, _defs[_who].body)
	_sight_picture.show_view(_who, g, _team, _sight)


func _row(title: String, control: Control) -> Control:
	var name_label := Kit.label(title, 21, Kit.DIM)
	name_label.custom_minimum_size = Vector2(66, 40)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var line := Kit.line_of([name_label, control])
	line.custom_minimum_size.y = 44
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return line


## Buttons next to each other, and in a small window on more than one line.
func _flow(buttons: Array[Control]) -> Control:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 6)
	f.add_theme_constant_override("v_separation", 6)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for b in buttons:
		f.add_child(b)
	# With the arrow keys Godot goes to whatever is closest, and that can be a button of the row above.
	for i in range(1, buttons.size()):
		buttons[i].focus_neighbor_left = NodePath("../" + buttons[i - 1].name)
		buttons[i - 1].focus_neighbor_right = NodePath("../" + buttons[i].name)
	return f


## Something to pick. What they have on is filled and has a tick, what is locked has a padlock and its price.
## "what" goes below the title, small.
func _pick_button(title: String, on: bool, shown: bool, locked: Catalog.Item, action: Callable, what := "") -> Button:
	var b := Button.new()
	if shown:
		b.set_meta("shown", true)
	var ink := Kit.INK if on else (Kit.TEXT if locked == null else Color(Kit.TEXT, 0.80))
	var parts: Array = []
	if on:
		parts.append(Kit.tick(16))
	elif locked != null:
		parts.append(Kit.lock(17, Color(Kit.TEXT, 0.72)))
	if what == "":
		parts.append(Kit.label(title, 22, ink, Kit.semi))
	else:
		var words := Kit.column(-6)
		words.add_child(Kit.label(title, 22, ink, Kit.semi))
		words.add_child(Kit.label(what, 16, Color(ink, 0.72)))
		parts.append(words)
	if locked != null:
		var enough := locked.price <= Progress.balance()
		parts.append(Kit.label(Tokenz.number(locked.price), 20, Tokenz.GOLD if enough else Color(Kit.DIM, 0.85), Kit.semi))
		b.tooltip_text = "%s: %s" % [locked.title, Tokenz.text(locked.price)] + ("" if enough else ". %s missing" % Tokenz.text(locked.price - Progress.balance()))
	var line := Kit.line_of(parts, 7)
	for c: Control in line.find_children("*", "Control", true, false):
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(line)
	b.custom_minimum_size = Vector2(maxf(line.get_combined_minimum_size().x + (18.0 if _small else 24.0), 44.0), 40 if what == "" else 48)
	for state: String in ["normal", "pressed", "hover"]:
		var c := Color(Kit.ACCENT, 0.9) if on else (Kit.FIELD if locked == null else Color(Kit.FIELD, 0.45))
		var box := Kit.box(c.lightened(0.1) if state == "hover" else c, 6, 12, 6, Kit.ACCENT if shown and not on else (Color(Kit.LINE, 0.9) if locked != null else Color.TRANSPARENT))
		if shown and not on:
			box.set_border_width_all(2)
		b.add_theme_stylebox_override(state, box)
	b.pressed.connect(func() -> void:
		Sfx.play("ui_click")
		action.call())
	return b


# --- Buying -------------------------------------------------------------------------------------------


## The strip with the price at the bottom of a picture, or nothing if that thing is unlocked.
func _price_on(side: Control, item: Catalog.Item) -> void:
	for c in side.get_children():
		if c.has_meta("price"):
			side.remove_child(c)
			c.queue_free()
	if side == _gun_side:
		_gun_picture.covered = 0.0
	if item == null:
		return
	var strip := PanelContainer.new()
	strip.set_meta("price", item.id)
	strip.size_flags_vertical = Control.SIZE_SHRINK_END
	strip.add_theme_stylebox_override("panel", Kit.box(Color(Kit.INK, 0.90), 8, 14, 3 if _small else 7, Color(Tokenz.GOLD, 0.45)))
	strip.custom_minimum_size.y = 42 if _small else 52
	var missing := item.price - Progress.balance()
	var line: Array = [Kit.lock(20, Kit.TEXT), Tokenz.amount(item.price, 23, Tokenz.GOLD if missing <= 0 else Kit.TEXT), Kit.spacer()]
	if missing > 0:
		line.append(Kit.label("%s missing" % Tokenz.text(missing), 19, Kit.DIM))
	else:
		var buy := Kit.button("Buy", _ask_to_buy.bind(item), true)
		buy.custom_minimum_size = Vector2(86, 34 if _small else 38)
		if _small:
			for state: String in ["normal", "hover", "pressed"]:
				(buy.get_theme_stylebox(state) as StyleBoxFlat).set_content_margin_all(2)
		line.append(buy)
	strip.add_child(Kit.line_of(line, 12))
	side.add_child(strip)
	_gun_picture.covered = strip.get_combined_minimum_size().y if side == _gun_side else _gun_picture.covered


func _ask_to_buy(item: Catalog.Item) -> void:
	var d := Dialog.open(self, "Buy %s?" % item.full_title(), 430)
	if item.kind == Catalog.Kind.SIGHT:
		d.box.add_child(Kit.note("Fits %s: %d guns. Bought once for all of them." % [Catalog.fits(item), item.guns.size()], Kit.TEXT, 20))
	elif item.classes.size() > 1:
		d.box.add_child(Kit.note("For %s. Bought once for all of them." % _names_of(item), Kit.TEXT, 20))
	d.fact("Price", Tokenz.amount(item.price, 22))
	d.fact("Balance", Tokenz.amount(Progress.balance(), 22))
	d.fact("Left after that", Tokenz.amount(Progress.balance() - item.price, 22))
	d.answers([["Buy", _buy.bind(item, d), true], ["Cancel", d.close, false]])
	d.closed.connect(_focus_shown.bind(item.kind))


## The button to buy is gone after buying. For a controller something has to be marked, so go on with
## what the window was about.
func _focus_shown(kind: Catalog.Kind) -> void:
	var shown := _rows.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.has_meta("shown"))
	if get_viewport().gui_get_focus_owner() == null and not shown.is_empty():
		(shown[0] if kind != Catalog.Kind.SIGHT else shown[-1] as Button).grab_focus(not InputSetup.using_pad)


func _names_of(item: Catalog.Item) -> String:
	if item.classes.size() == _defs.size():
		return "every character"
	return " and ".join(item.classes.map(func(c: int) -> String: return _defs[c].display_name))


func _buy(item: Catalog.Item, d: Dialog) -> void:
	match Progress.buy(item.id):
		Progress.Buy.DONE:
			Sfx.play("tokens_out", -4.0)
			_fill()
			d.clear("%s unlocked" % item.full_title())
			d.fact("Balance", Tokenz.amount(Progress.balance(), 22))
			d.answers([["Equip", _equip.bind(item, d), true], ["Not now", d.close, false]])
		Progress.Buy.HAVE_IT:
			_fill()
			d.close()
		Progress.Buy.TOO_EXPENSIVE:
			_fill()
			d.close()
		_:
			d.clear("That didn't work")
			d.box.add_child(Kit.note("The purchase couldn't be saved, so nothing was paid. Check the free disk space.", Kit.TEXT, 20))
			d.answers([["Close", d.close, true]])


## Puts on what was just bought. That stays, even if they leave the page with Cancel.
func _equip(item: Catalog.Item, d: Dialog) -> void:
	d.close()
	if item.kind != Catalog.Kind.SIGHT:
		_on_thing(_places[_at].shown)
		_gear_before = (Settings.values.gear as Dictionary).duplicate(true)
	else:
		_on_sight(_sight)
		_sights_before = (Settings.values.sights as Dictionary).duplicate(true)
	Settings.save_file()
	saved.emit()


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
	var _lying := false ## brass knuckles: four rings next to each other
	var covered := 0.0 ## so many pixels at the bottom belong to something else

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

	## "who" is whose brass knuckles they are, see PersonData.
	func show_thing(model: String, team: int, sight: int, who := "jim") -> void:
		if _gun != null:
			_gun.queue_free()
		if WeaponModel.KINDS.get(model, "") not in ["", "claymore", "grenade", "fists"]:
			_gun = WeaponModel.create(model, team, false, sight)
		else:
			_gun = Node3D.new()
			Things.add(_gun, model if model != "knuckles" else "knuckles_%s_r" % who, Things.material(GameConst.cloth_color(team)))
		_vp.add_child(_gun)
		_lying = model == "knuckles"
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
		var small := _whole.size.z < 0.2 and not _lying # a grenade
		var free := clampf(1.0 - covered / maxf(size.y, 1.0), 0.4, 1.0)
		var tall := _whole.size.y * (1.25 if not small else 1.7)
		if _lying:
			tall = _whole.size.z * 1.6
		_cam.size = maxf(maxf(tall / free, (_whole.size.z if not _lying else _whole.size.y) * 1.08 / maxf(size.x / maxf(size.y, 1.0), 0.5)), 0.24 if not _lying else 0.0)
		_cam.v_offset = -_cam.size * (1.0 - free) * 0.5
		var turn := Basis(Vector3.UP, sin(_time * 0.7) * 0.35 - (0.9 if small else 0.0)) * Basis(Vector3.BACK, 0.06)
		if _lying:
			turn = turn * Basis(Vector3.RIGHT, PI * 0.5)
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
		_state.slot = GameConst.Slot.SECOND if g in defs[class_index].secondaries else (GameConst.Slot.MELEE if g in defs[class_index].melees else GameConst.Slot.MAIN)
		_state.aim_t = 1000 if g.kind != WeaponDef.Kind.SWING else 0
		_hands.set_weapon(class_index, defs[class_index], g, team, int(Settings.num("look")), sight)
		_hands.visible = Sights.kind(g.model, sight) != Sights.Kind.SCOPE
		_cam.fov = GameClient.vertical_fov(GameClient.aim_view(g, sight))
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
		if part.x > WHOLE.x:
			part *= WHOLE.x / part.x
		# There's nothing to aim with on what people get hit with, so that shows the hands: they are further down.
		var at := (Vector2(WHOLE) - part) * 0.5
		if _gun != null and _gun.kind == WeaponDef.Kind.SWING:
			at.y = WHOLE.y - part.y
		draw_texture_rect_region(_vp.get_texture(), Rect2(Vector2.ZERO, size), Rect2(at, part))

	func _draw_glow(on: Control) -> void:
		if _gun == null:
			return
		var c := (size * 0.5).floor()
		var k := size.y / (WHOLE.y * PART)
		match Sights.kind(_gun.model, _sight):
			Sights.Kind.DOT: SightArt.dot(on, c, MySights.shape(_gun.model), MySights.color(_gun.model), k)
			Sights.Kind.SCOPE: SightArt.scope(on, c, size * 1.12, false, false, MySights.shape(_gun.model, Sights.Kind.SCOPE), MySights.color(_gun.model, Sights.Kind.SCOPE))
