class_name MapPicks
extends VBoxContainer
## The maps somebody wants to play, as cards to switch on and off. One always stays on.

signal changed

var _setting := ""
var _cards: Array[MapCard] = []
var _hint: Label


## "setting": where the maps that are off are kept, see Settings.maps_on().
static func create(setting: String, width := 200.0, columns := 2) -> MapPicks:
	var p := MapPicks.new()
	p._setting = setting
	p.add_theme_constant_override("separation", 6)
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	var on := Settings.maps_on(setting)
	for m in MapList.all():
		var c := MapCard.create(m, width, true)
		c.set_on(m in on)
		c.set_note("Up to %d v %d" % [m.most, m.most])
		c.pressed.connect(p._flip.bind(c))
		p._cards.append(c)
		grid.add_child(c)
	p.add_child(grid)
	p._hint = Kit.label("", 18, Kit.DIM)
	p.add_child(p._hint)
	p._explain()
	return p


func _flip(c: MapCard) -> void:
	if c.is_on() and _cards.filter(func(o: MapCard) -> bool: return o.is_on()).size() == 1:
		Sfx.play("denied", -10.0)
		_hint.text = "At least one map has to stay on."
		_hint.add_theme_color_override("font_color", Kit.ACCENT)
		return
	Sfx.play("ui_click")
	c.set_on(not c.is_on())
	var off: Array[String] = []
	for o in _cards:
		if not o.is_on():
			off.append(o.map.id)
	Settings.put(_setting, ",".join(off))
	_explain()
	changed.emit()


func _explain() -> void:
	var many := _cards.filter(func(o: MapCard) -> bool: return o.is_on()).size()
	_hint.text = "Everybody votes on the next map after a match." if many > 1 else "Every match is on this map."
	_hint.add_theme_color_override("font_color", Kit.DIM)
