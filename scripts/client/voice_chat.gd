class_name VoiceChat
extends Node
## Talking to people nearby. Hold the talk key and everybody within about 100 meters hears you,
## friend or enemy, quieter the further away they are.

enum Mode { OFF, HOLD, ALWAYS }

class Voice:
	var speaker: VoiceSpeaker
	var place: AudioStreamPlayer3D
	var pos := Vector3.ZERO

const NEAR := 18.0 ## the loudest up to about here; from there on half as loud at twice the distance
const EDGE := 12.0 ## meters; over the last few it fades out, so nobody gets cut off
const TAIL := 0.25 ## goes on for a moment after letting go of the key
const SHOW := 0.5 ## seconds a name stays on the screen after somebody stops talking

signal no_microphone

static var paused := false ## the settings page is trying out the microphone
static var muted: Dictionary[String, bool] = {} ## people we don't want to hear or read, see key_of()

var client: GameClient
var talking := false ## others can hear us right now
var level := 0.0
var _mic := VoiceMic.new()
var _voices: Dictionary[int, Voice] = {}
var _tail := 0.0
var _number := 0
var _failed_until := 0.0
var _told := -1


func _ready() -> void:
	Settings.changed.connect(_mic.close) # it opens again when it's needed, with the right microphone


func _exit_tree() -> void:
	_mic.close()


static func mode() -> int:
	return int(Settings.num("voice"))


## Who somebody is, also after they left and came back.
static func key_of(e: GameClient.Entry) -> String:
	return e.stat_code if e.stat_code != "" else "%d %s" % [e.id, e.name]


func is_muted(id: int) -> bool:
	return client.roster.has(id) and muted.has(key_of(client.roster[id]))


func _process(dt: float) -> void:
	_tell_server()
	_listen(dt)
	var volume := 1.0 + linear_to_db(maxf(Settings.num("voice_volume"), 0.0001))
	for id: int in _voices.keys():
		var v := _voices[id]
		if not client.roster.has(id):
			v.place.queue_free()
			_voices.erase(id)
			continue
		if client.remotes.has(id) and client.remotes[id].shown:
			v.pos = client.remotes[id].shown_pos + Vector3(0, 1.6, 0)
		v.place.global_position = v.pos
		var far := v.pos.distance_to(client.camera.global_position)
		var fade := linear_to_db(clampf((GameConst.VOICE_REACH - far) / EDGE, 0.0001, 1.0))
		v.place.volume_db = volume + fade
		v.place.max_db = volume
		v.speaker.update(dt)


## The host only sends voices to people who want to hear them.
func _tell_server() -> void:
	var want := int(mode() != Mode.OFF)
	if want != _told and client.status == GameClient.Status.PLAYING:
		_told = want
		client.want_voices(want == 1)


func _listen(dt: float) -> void:
	var how := mode()
	# In a menu the D-pad of a controller moves the selection.
	var held := how == Mode.HOLD and Input.is_action_pressed("talk") and not client.typing and (client.controls_on or not InputSetup.using_pad)
	_tail = TAIL if held else maxf(_tail - dt, 0.0)
	var now := Time.get_ticks_msec() / 1000.0
	if paused or how == Mode.OFF or client.status != GameClient.Status.PLAYING:
		_mic.close()
	elif not _mic.is_open() and (held or how == Mode.ALWAYS) and now >= _failed_until:
		# The microphone stays off until it's needed for the first time. Some headsets sound
		# much worse while theirs is on.
		if not _mic.open():
			_failed_until = now + 4.0
			no_microphone.emit()
	for data in _mic.listen(_tail > 0.0, how == Mode.ALWAYS):
		client.send_voice(_number, data)
		_number = (_number + 1) & 0xffff
	level = _mic.level
	talking = _mic.is_open() and (_tail > 0.0 if how == Mode.HOLD else _mic.speaking)


## A piece of somebody's voice came in.
func hear(id: int, number: int, data: PackedByteArray) -> void:
	if mode() == Mode.OFF or not client.roster.has(id) or is_muted(id) or DisplayServer.get_name() == "headless":
		return
	if not _voices.has(id):
		var v := Voice.new()
		v.place = AudioStreamPlayer3D.new()
		v.place.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		v.place.unit_size = NEAR
		v.place.max_distance = 0.0
		v.place.attenuation_filter_cutoff_hz = 20500.0
		v.place.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		v.place.bus = Sfx.world_bus()
		add_child(v.place)
		v.speaker = VoiceSpeaker.new(v.place)
		if client.remotes.has(id):
			v.pos = client.remotes[id].shown_pos + Vector3(0, 1.6, 0)
		v.place.global_position = v.pos
		_voices[id] = v
	_voices[id].speaker.hear(number, data)


## Everybody we hear right now, with how loud they are.
func heard() -> Dictionary[int, float]:
	var out: Dictionary[int, float] = {}
	for id: int in _voices:
		if _voices[id].speaker.silent_for < SHOW:
			out[id] = _voices[id].speaker.loud
	return out
