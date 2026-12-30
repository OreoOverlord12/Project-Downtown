class_name BigMap
extends Control
## The whole map over the match, until the same button is pressed again. A click on it is a squad mark.

signal closed

var client: GameClient


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Kit.theme()
	var shade := ColorRect.new()
	shade.color = Color(Kit.INK, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var room := MarginContainer.new()
	room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		room.add_theme_constant_override("margin_" + side, 22)
	add_child(room)
	var col := Kit.column(8)
	room.add_child(col)
	var how := Kit.label("%s closes it." % InputSetup.hint("big_map") if InputSetup.using_pad else "Click: squad mark. %s closes it." % InputSetup.hint("big_map"), 20, Kit.DIM)
	col.add_child(Kit.line_of([Kit.label(MapList.of(client.map_path).title, 30, Kit.TEXT, Kit.bold), Kit.spacer(), how]))
	var map := MapSheet.new()
	map.client = client
	map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map.spot_clicked.connect(client.mark_on_map)
	col.add_child(map)


func _unhandled_input(event: InputEvent) -> void:
	for a: String in ["big_map", "menu", "ui_cancel"]:
		if event.is_action_pressed(a):
			get_viewport().set_input_as_handled()
			closed.emit()
			return
