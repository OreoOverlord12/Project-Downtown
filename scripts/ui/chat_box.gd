class_name ChatBox
extends Control
## Written messages at the lower left. The chat key opens a line to type in; Enter sends it, Tab
## switches between everybody and your own team, and Esc closes it again.

const STAYS := 11.0 ## seconds a message is readable
const FADES := 1.0
const KEEP := 40
const SHOWN := 7 ## at most this many while playing, more while typing
const WIDE := 430.0

var client: GameClient
var is_open := false
var _list := VBoxContainer.new()
var _bar: PanelContainer
var _who: Label
var _field: LineEdit
var _team_only := false
var _ages: Array[float] = [] ## how old each line is, oldest line first


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_END
	col.add_theme_constant_override("separation", 6)
	col.position = Vector2(34, -600)
	col.size = Vector2(WIDE, 400)
	add_child(col)
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_theme_constant_override("separation", 1)
	col.add_child(_list)
	_bar = PanelContainer.new()
	_bar.add_theme_stylebox_override("panel", Kit.box(Color(Kit.INK, 0.86), 6, 10, 4, Color(Kit.ACCENT, 0.6)))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	_who = Kit.label("", 18, Kit.ACCENT, Kit.semi)
	line.add_child(_who)
	_field = Kit.text_field("", "", func(_t: String) -> void: pass, 100)
	_field.max_length = Protocol.CHAT_LENGTH
	_field.custom_minimum_size.y = 34
	_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field.add_theme_font_size_override("font_size", 18)
	line.add_child(_field)
	_bar.add_child(line)
	_bar.visible = false
	col.add_child(_bar)
	client.chat.connect(_on_chat)


func open() -> void:
	is_open = true
	client.typing = true
	_field.text = ""
	_show_who()
	_bar.visible = true
	_field.grab_focus()


func close() -> void:
	is_open = false
	client.typing = false
	_field.release_focus()
	_bar.visible = false


func _show_who() -> void:
	_who.text = "My team" if _team_only else "Everybody"
	_who.add_theme_color_override("font_color", GameConst.team_color(client.my_team()).lightened(0.3) if _team_only else Kit.ACCENT)
	_field.placeholder_text = "Enter sends, Tab for %s" % ("everybody" if _team_only else "your team")


## Before anybody else gets to see the keys, so typing never moves or shoots.
func _input(event: InputEvent) -> void:
	if not is_open or not event is InputEventKey or not event.is_pressed():
		return
	match (event as InputEventKey).keycode:
		KEY_ESCAPE:
			close()
		KEY_TAB:
			_team_only = not _team_only
			_show_who()
		KEY_ENTER, KEY_KP_ENTER:
			client.say_chat(_field.text, _team_only)
			close()
		_:
			return
	get_viewport().set_input_as_handled()


func _on_chat(who: String, team: int, team_only: bool, text: String) -> void:
	if not Settings.flag("chat"):
		return
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 7)
	var from := Hud.shadow_label(("(team) " if team_only else "") + who, 18, GameConst.team_color(team).lightened(0.35), Kit.semi)
	from.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	line.add_child(from)
	var said := Hud.shadow_label(text, 18, Color.WHITE, Kit.medium)
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(said)
	_list.add_child(line)
	_ages.append(0.0)
	if _list.get_child_count() > KEEP:
		var old := _list.get_child(0)
		_list.remove_child(old)
		old.queue_free()
		_ages.pop_front()
	Sfx.play("tick", -17.0, 1.3)


func _process(dt: float) -> void:
	if is_open and (not client.controls_on or not Settings.flag("chat")):
		close() # a menu opened in the meantime
	var n := _list.get_child_count()
	for i in n:
		_ages[i] += dt
		var line := _list.get_child(i) as Control
		var left := STAYS + FADES - _ages[i]
		line.visible = i >= n - 12 if is_open else (left > 0.0 and i >= n - SHOWN)
		line.modulate.a = 1.0 if is_open else clampf(left / FADES, 0.0, 1.0)
