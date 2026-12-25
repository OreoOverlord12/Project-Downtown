class_name MicTest
extends VBoxContainer
## The "Try your microphone" part of the settings: a meter, and your own voice coming back the way
## others hear it.

var _button: Button
var _meter := ProgressBar.new()
var _fill := Kit.box(Kit.ACCENT, 4, 0, 0)
var _note: Label
var _mic: VoiceMic
var _speaker: VoiceSpeaker
var _player := AudioStreamPlayer.new()
var _number := 0
var _heard := false
var _since := 0.0


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	_player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(_player)
	_button = Kit.button("Try your microphone", _flip)
	_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_meter.show_percentage = false
	_meter.max_value = 1.0
	_meter.step = 0.0
	_meter.custom_minimum_size = Vector2(200, 14)
	_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meter.add_theme_stylebox_override("background", Kit.box(Kit.FIELD, 4, 0, 0))
	_meter.add_theme_stylebox_override("fill", _fill)
	add_child(Kit.line_of([_button, _meter], 16))
	_note = Kit.note("", Kit.DIM, 17)
	add_child(_note)


func _exit_tree() -> void:
	stop()


func _flip() -> void:
	if _mic != null:
		stop()
	else:
		start()


func start() -> void:
	stop()
	VoiceChat.paused = true
	var mic := VoiceMic.new()
	if not mic.open():
		VoiceChat.paused = false
		_say("I can't get to a microphone. Is it plugged in, and picked above? On Windows also check Settings > Privacy & security > Microphone.", Kit.ACCENT)
		return
	_mic = mic
	_speaker = VoiceSpeaker.new(_player)
	_heard = false
	_since = 0.0
	_button.text = "Stop"
	_say("Say something. You hear yourself a moment later, the way others do. Best with headphones.", Kit.DIM)


func stop() -> void:
	if _mic == null:
		return
	_mic.close()
	_mic = null
	_speaker = null
	_player.stop()
	_meter.value = 0.0
	_button.text = "Try your microphone"
	VoiceChat.paused = false
	_say("", Kit.DIM)


## Somebody picked another microphone.
func again() -> void:
	if _mic != null:
		start()


func _say(text: String, color: Color) -> void:
	_note.text = text
	_note.visible = text != ""
	_note.add_theme_color_override("font_color", color)
	var up := get_parent()
	while up != null and not up is ScrollContainer:
		up = up.get_parent()
	if up != null and text != "":
		await get_tree().process_frame # the text may need a second line first
		(up as ScrollContainer).ensure_control_visible(_note)


func _process(dt: float) -> void:
	if _mic == null:
		return
	for data in _mic.listen(true, true):
		_speaker.hear(_number, data)
		_number = (_number + 1) & 0xffff
	_speaker.update(dt)
	_player.volume_db = linear_to_db(maxf(Settings.num("voice_volume"), 0.0001))
	_meter.value = _mic.level
	_fill.bg_color = Kit.GOOD if _mic.speaking else Kit.DIM
	_since += dt
	if _mic.speaking and not _heard:
		_heard = true
		_say("I can hear you. That's how you sound to others.", Kit.GOOD)
	elif not _heard and _since > 7.0:
		_say("Nothing but silence so far. Pick another microphone above, or check that yours isn't muted.", Kit.ACCENT)
