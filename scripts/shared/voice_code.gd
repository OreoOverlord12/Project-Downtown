class_name VoiceCode
extends RefCounted
## Squeezes speech into small pieces for the trip over the internet, and unpacks them again. One
## piece is 40 ms long and takes 272 bytes. The squeezing itself (QOA) is built into Godot.

const RATE := 16000 ## samples per second, plenty for clear speech
const PIECE := 640 ## samples in one piece
const PER_SECOND := 25.0 ## pieces while somebody talks
const LEAD := 20 ## a few samples from before and after go along, so that pieces join without a click
const WHOLE := LEAD + PIECE + LEAD
const GROUP := 20 ## QOA packs this many samples into 8 bytes
const BYTES := WHOLE / GROUP * 8
const HEAD := 32 ## what comes before that in a QOA file. It's always the same, so it stays home.
const LATE := 2 ## the first samples Godot's player gives out are silence


## "pcm" is WHOLE samples of 16 bits each.
static func pack(pcm: PackedByteArray) -> PackedByteArray:
	var wav := AudioStreamWAV.load_from_buffer(_wav_head(pcm.size()) + pcm, {
		"compress/mode": 2, "edit/trim": false, "edit/normalize": false, "edit/loop_mode": 0,
		"force/mono": false, "force/8_bit": false, "force/max_rate": false})
	if wav == null or wav.data.size() != HEAD + BYTES:
		return PackedByteArray()
	return wav.data.slice(HEAD)


## Returns PIECE samples, or nothing if the bytes make no sense.
static func unpack(data: PackedByteArray) -> PackedVector2Array:
	if data.size() != BYTES:
		return PackedVector2Array()
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_QOA
	wav.mix_rate = RATE
	wav.data = _qoa_head() + data
	var player := wav.instantiate_playback()
	if player == null:
		return PackedVector2Array()
	player.start(0.0)
	# At this speed it gives out exactly one value per sample.
	var out := player.mix_audio(AudioServer.get_mix_rate() / RATE, LATE + LEAD + PIECE)
	if out.size() != LATE + LEAD + PIECE:
		return PackedVector2Array()
	return out.slice(LATE + LEAD)


static func _wav_head(bytes: int) -> PackedByteArray:
	var h := "RIFF....WAVEfmt ....................data....".to_ascii_buffer()
	h.encode_u32(4, 36 + bytes)
	h.encode_u32(16, 16)
	h.encode_u16(20, 1) # plain samples
	h.encode_u16(22, 1) # one channel
	h.encode_u32(24, RATE)
	h.encode_u32(28, RATE * 2)
	h.encode_u16(32, 2)
	h.encode_u16(34, 16)
	h.encode_u32(40, bytes)
	return h


static func _qoa_head() -> PackedByteArray:
	var size := HEAD - 8 + BYTES
	return PackedByteArray([0x71, 0x6f, 0x61, 0x66, 0, 0, WHOLE >> 8, WHOLE & 255,
		1, RATE >> 16, (RATE >> 8) & 255, RATE & 255, WHOLE >> 8, WHOLE & 255, size >> 8, size & 255,
		0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0xe0, 0, 0x40, 0])
