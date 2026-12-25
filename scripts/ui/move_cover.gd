class_name MoveCover
extends CanvasLayer
## Covers the screen while the match moves to another host: the last picture, darkened, and what's
## going on. If it takes longer there's a way out.

signal leave

const OFFER_AFTER := 4.0

var _title: Label
var _text: Label
var _button: Button
var _all := Control.new()
var _time := 0.0
var _leaving := false


func _init(title: String, text: String, picture: Texture2D = null) -> void:
	layer = 20
	_all.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_all.theme = Kit.theme()
	add_child(_all)
	var back := ColorRect.new()
	back.color = Kit.INK
	_all.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if picture != null:
		var last := TextureRect.new()
		last.texture = picture
		last.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		last.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		last.modulate = Color(0.34, 0.36, 0.40)
		_all.add_child(last)
		last.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_all.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := Kit.column(12)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	_title = Kit.label(title, 40, Kit.TEXT, Kit.bold)
	_text = Kit.label(text, 25, Kit.DIM)
	for l: Label in [_title, _text]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	_button = Kit.button("Leave match", func() -> void: leave.emit())
	_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_button.modulate.a = 0.0
	_button.disabled = true
	col.add_child(Kit.spacer(6))
	col.add_child(_button)
	center.add_child(col)


func say(title: String, text: String) -> void:
	_title.text = title
	_text.text = text


func _process(dt: float) -> void:
	_time += dt
	if _time > OFFER_AFTER and _button.disabled and not _leaving:
		_button.disabled = false
		_button.modulate.a = 1.0
		_button.grab_focus(not InputSetup.using_pad)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## The match goes on.
func fade() -> void:
	if _leaving:
		return
	_leaving = true
	_button.disabled = true
	for c: Control in _all.find_children("*", "Control", true, false):
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(_all, "modulate:a", 0.0, 0.25)
	t.tween_callback(queue_free)
