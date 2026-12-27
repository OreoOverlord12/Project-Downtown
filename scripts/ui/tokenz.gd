class_name Tokenz
extends RefCounted
## How the money of the game looks everywhere: its name, its numbers and its picture.

const NAME := "Tokenz"
const SHORT := "TZ"
const GOLD := Color(0.98, 0.79, 0.36)


## 1234567 -> "1,234,567"
static func number(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(-3)
	return ("-" if n < 0 else "") + digits + out


## "2,450 TZ"
static func text(n: int) -> String:
	return "%s %s" % [number(n), SHORT]


## "+375 TZ"
static func gain(n: int) -> String:
	return "%s%s %s" % ["+" if n >= 0 else "", number(n), SHORT]


## The coin, in this many pixels. Small ones have a simpler picture, or the letters would blur.
static func icon(size: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load("res://textures/token%s.png" % ("_small" if size < 40.0 else ""))
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.custom_minimum_size = Vector2(size, size)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## The coin with a number behind it.
static func amount(n: int, size := 22, color := Kit.TEXT) -> HBoxContainer:
	var l := Kit.label(text(n), size, color, Kit.semi)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := Kit.line_of([icon(size * 1.15), l], roundi(size * 0.3))
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


## What they are and where they come from, line by line.
static func how_to_earn() -> Array[Array]:
	return [
		["Finished match", gain(Catalog.PAY_FINISHED)],
		["Kill", gain(Catalog.PAY_KILL)],
		["Assist", gain(Catalog.PAY_ASSIST)],
		["Every %d damage" % Catalog.DAMAGE_FOR_ONE, gain(1)],
		["Win", gain(Catalog.PAY_WIN)],
	]


## The balance, with the explanation behind it. Counts up or down when it changes.
static func chip() -> Button:
	return Chip.new()


class Chip:
	extends Button
	var _number := Kit.label("", 24, Kit.TEXT, Kit.semi)
	var _shown := 0.0

	func _init() -> void:
		var line := Kit.line_of([Tokenz.icon(27), _number], 8)
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(line)
		for state: String in ["normal", "hover", "pressed"]:
			add_theme_stylebox_override(state, Kit.box(Color(Kit.FIELD_HOVER if state != "normal" else Kit.FIELD, 0.95), 20, 14, 6, Color(Tokenz.GOLD, 0.75 if state != "normal" else 0.4)))
		add_theme_stylebox_override("focus", Kit.outline(Kit.ACCENT, 20))
		custom_minimum_size.y = 40
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tooltip_text = Tokenz.explain()
		pressed.connect(func() -> void:
			Sfx.play("ui_click")
			Tokenz.show_info(_page()))
		_shown = Progress.balance()

	func _ready() -> void:
		Progress.changed.connect(func() -> void: set_process(true))
		_process(0.0)

	## What the explanation covers: the whole page we're on.
	func _page() -> Control:
		var c: Control = self
		while c.get_parent() is Control:
			c = c.get_parent()
		return c

	func _process(dt: float) -> void:
		var now := float(Progress.balance())
		_shown = move_toward(_shown, now, maxf(absf(now - _shown) * dt * 6.0, dt * 60.0))
		_number.text = Tokenz.text(roundi(_shown))
		custom_minimum_size.x = _number.get_minimum_size().x + 66.0
		if is_equal_approx(_shown, now):
			set_process(false)


static func show_info(page: Control) -> void:
	var d := Dialog.open(page, "", 400)
	d.box.add_child(Kit.line_of([icon(54), Kit.label(NAME, 34, Kit.TEXT, Kit.bold)], 14))
	d.box.add_child(Kit.note("Pay for weapons, grenades and sights. Every match earns some, also offline against bots.", Kit.TEXT, 21))
	for line in how_to_earn():
		d.fact(line[0], Kit.label(line[1], 21, GOLD, Kit.semi))
	d.box.add_child(Kit.note("Deaths and lost matches cost nothing. Joining late pays a share for the finish. A weapon or sight is bought once and stays.", Kit.DIM, 19))
	if Progress.completion() >= 1.0:
		d.box.add_child(Kit.note("You have everything there is right now. Your %s are kept for whatever gets added later." % SHORT, Kit.DIM, 19))
	d.answers([["Close", d.close, true]])


static func explain() -> String:
	var lines: Array[String] = ["%s (%s) pay for weapons, grenades and sights. Every match earns some:" % [NAME, SHORT]]
	for line in how_to_earn():
		lines.append("%s  %s" % [line[1], line[0].to_lower()])
	return "\n".join(lines)
