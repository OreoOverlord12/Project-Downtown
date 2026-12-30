class_name MapSounds
extends Node3D
## What a map sounds like while nobody shoots: the street or the gardens all around, a creek where
## it runs, here and there a bird in a tree, and the guns at the front, far away. All of it goes by the volume of the surroundings
## in the settings, and stays far below steps and shots.

const CREEK_HEARD := 48.0 ## meters
const STARTLED := 55.0 ## meters: birds that hear a shot this close stop singing for a while
const SONGS: Array[String] = ["bird1", "bird1", "bird2", "bird3", "bird4", "bird4"]
## What's heard now and then from further away: sound, how loud, how long until the next time (seconds, from and to), and
## how far away (meters, from and to).
const SOMETIMES := {
	"bird5": [-11.0, 26.0, 70.0, 26.0, 50.0], ## a dove
	"bird6": [-14.0, 40.0, 110.0, 45.0, 75.0], ## a crow
	"front1": [4.0, 22.0, 60.0, 40.0, 60.0], ## guns, a few miles away: that's in the sound already
	"front2": [5.0, 28.0, 80.0, 40.0, 60.0],
	"front3": [0.0, 50.0, 130.0, 40.0, 60.0],
}


## A bird that sits somewhere and sings its song a few times.
class Singer:
	var voice: AudioStreamPlayer3D
	var song := ""
	var left := 0 ## that many times, then it flies somewhere else
	var next := 0.0 ## seconds


var indoors := false
var _map: GameMap
var _world: SimWorld
var _all_around: AudioStreamPlayer
var _creek: AudioStreamPlayer3D
var _creek_at := Vector3.INF
var _fords := PackedVector2Array() ## where it runs over stones, and is louder
var _singers: Array[Singer] = []
var _others: Array[AudioStreamPlayer3D] = []
var _next := {} ## for SOMETIMES: seconds until then
var _quiet := 0.0 ## seconds without birds
var _look := 0.0
var _rng := RandomNumberGenerator.new()


func setup(map: GameMap, world: SimWorld) -> void:
	_map = map
	_world = world
	_rng.randomize()
	_all_around = AudioStreamPlayer.new()
	_all_around.bus = Sfx.world_bus()
	_all_around.stream = Sfx.looping(map.background)
	_all_around.volume_db = -50.0
	add_child(_all_around)
	if _all_around.stream != null:
		_all_around.play(_rng.randf() * _all_around.stream.get_length())
	if map.creek.size() > 1:
		_creek = _voice(7.0, CREEK_HEARD)
		_creek.stream = Sfx.looping("creek")
		_creek.volume_db = -60.0
		_creek.panning_strength = 0.7
		for i in map.wet_deep.size():
			if map.wet_deep[i] == 0:
				var middle := Vector2.ZERO
				for k in 4:
					middle += map.wet[i * 4 + k] * 0.25
				_fords.append(middle)
	if map.background == "suburb":
		for i in 2:
			var s := Singer.new()
			s.voice = _voice(9.0, 85.0)
			s.next = _rng.randf_range(1.0, 7.0)
			_singers.append(s)
		for i in 2:
			_others.append(_voice(9.0, 110.0))
		for sound: String in SOMETIMES:
			_next[sound] = _rng.randf_range(0.2, 1.0) * float(SOMETIMES[sound][1])


func _voice(size: float, far: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.unit_size = size
	p.max_distance = far
	p.attenuation_filter_cutoff_hz = 20500.0
	p.bus = Sfx.world_bus()
	add_child(p)
	return p


## Somebody shoots, or something blows up.
func startle(at: Vector3) -> void:
	if _singers.is_empty() or at.distance_squared_to(global_position) > STARTLED * STARTLED * 4.0:
		return
	for s in _singers:
		if s.voice.playing and s.voice.global_position.distance_squared_to(at) < STARTLED * STARTLED:
			s.voice.stop()
			s.left = 0
	_quiet = maxf(_quiet, _rng.randf_range(5.0, 11.0))


func update(eye: Vector3, dt: float) -> void:
	if _all_around == null or DisplayServer.get_name() == "headless":
		return
	global_position = eye
	_look -= dt
	if _look <= 0.0:
		_look = 0.3
		indoors = _world.ray_world(eye, eye + Vector3(0, 14, 0))
		if _creek != null:
			_find_creek(eye)
	var loud := linear_to_db(maxf(Settings.num("ambience"), 0.0001))
	_all_around.volume_db = move_toward(_all_around.volume_db, loud - (15.0 if indoors else 5.0), dt * 30.0)
	if _creek != null:
		_hear_creek(eye, loud, dt)
	_quiet -= dt
	for s in _singers:
		_sing(s, eye, loud - (9.0 if indoors else 0.0), dt)
	for sound: String in _next:
		_next[sound] -= dt
		if _next[sound] <= 0.0 and (_quiet <= 0.0 or not sound.begins_with("bird")):
			_now_and_then(sound, eye, loud - (9.0 if indoors else 0.0))


## The closest place on the creek.
func _find_creek(eye: Vector3) -> void:
	var at := Vector2(eye.x, eye.z)
	var best := INF
	var spot := Vector2.ZERO
	for i in _map.creek.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(at, _map.creek[i], _map.creek[i + 1])
		var far := q.distance_squared_to(at)
		if far < best:
			best = far
			spot = q
	_creek_at = Vector3(spot.x, _map.water + 0.1, spot.y)


func _hear_creek(eye: Vector3, loud: float, dt: float) -> void:
	if _creek_at == Vector3.INF:
		return
	var far := eye.distance_to(_creek_at)
	if far > CREEK_HEARD:
		if _creek.playing:
			_creek.stop()
		return
	if not _creek.playing:
		_creek.global_position = _creek_at
		_creek.volume_db = -60.0
		_creek.play(_rng.randf() * _creek.stream.get_length() if _creek.stream != null else 0.0)
	_creek.global_position = _creek.global_position.lerp(_creek_at, 1.0 - exp(-dt * 5.0))
	var stones := 0.0
	for q in _fords:
		stones = maxf(stones, 1.0 - smoothstep(4.0, 14.0, q.distance_to(Vector2(_creek_at.x, _creek_at.z))))
	var fades := smoothstep(CREEK_HEARD, CREEK_HEARD * 0.5, far)
	var want := loud - (22.0 if indoors else 12.0) + 4.0 * stones + linear_to_db(maxf(fades, 0.001))
	_creek.volume_db = move_toward(_creek.volume_db, want, dt * 40.0)
	_creek.pitch_scale = 1.0 + 0.08 * stones


func _sing(s: Singer, eye: Vector3, loud: float, dt: float) -> void:
	s.next -= dt
	if s.next > 0.0 or _quiet > 0.0 or s.voice.playing:
		return
	if s.left <= 0:
		s.left = _rng.randi_range(2, 5)
		s.song = SONGS[_rng.randi() % SONGS.size()]
		s.voice.global_position = _somewhere(eye, 14.0, 42.0) + Vector3(0, _rng.randf_range(4.0, 7.5), 0)
		s.voice.pitch_scale = _rng.randf_range(0.93, 1.08)
		s.voice.stream = Sfx.stream_of(s.song)
	s.left -= 1
	s.next = _rng.randf_range(3.5, 8.5) if s.left > 0 else _rng.randf_range(6.0, 16.0)
	s.voice.volume_db = loud - 10.0 + _rng.randf_range(-2.0, 2.0)
	s.voice.play()


func _now_and_then(sound: String, eye: Vector3, loud: float) -> void:
	var how: Array = SOMETIMES[sound]
	_next[sound] = _rng.randf_range(how[1], how[2])
	for p in _others:
		if not p.playing:
			p.stream = Sfx.stream_of(sound)
			p.global_position = _somewhere(eye, how[3], how[4]) + Vector3(0, 3.0, 0)
			p.pitch_scale = _rng.randf_range(0.94, 1.06)
			p.volume_db = loud + float(how[0])
			p.play()
			return


func _somewhere(eye: Vector3, from: float, to: float) -> Vector3:
	return Vector3(eye.x, 0.0, eye.z) + Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(from, to)
