class_name WeaponModel
extends Node3D
## A gun (or the RC controller, a claymore, a grenade, or just fists) made of a few parts that can move:
## magazine, pump, slide, bolt, and barrels or a cylinder that fold out. The grip is at the origin and
## the barrel points forward (-Z).

## Where one hand goes: from one hold (see PersonData.holds) part of the way to another.
class Grab:
	var at := Transform3D.IDENTITY ## the wrist, as seen from the gun
	var from := ""
	var to := ""
	var part := 0.0

const PUMP_WAY := 0.085 ## how far the pump and the bolt slide
const BOLT_WAY := 0.080
## Everything there is a model for, and what kind of thing it is: how it's held and carried.
const KINDS := {"rifle": "rifle", "rifle_heavy": "rifle", "shotgun": "shotgun", "double": "shotgun", "autoshot": "shotgun", "launcher": "shotgun", "sawedoff": "shotgun",
	"smg": "smg", "smg_light": "smg", "smg_heavy": "smg", "smg_old": "smg", "sniper": "sniper", "sniper_light": "sniper", "dmr": "sniper",
	"pistol": "pistol", "revolver": "pistol", "bat": "bat", "sledge": "bat", "fists": "fists", "knuckles": "fists",
	"grenade": "grenade", "nade_conc": "grenade", "nade_ping": "grenade", "nade_impact": "grenade", "controller": "controller", "claymore": "claymore"}
## Guns with a part that folds out to load them: where it hangs, around what, and how far.
const FOLDS := {
	"double": [Vector3(0.0, 0.014, -0.092), Vector3.RIGHT, -0.80],
	"sawedoff": [Vector3(0.0, 0.014, -0.092), Vector3.RIGHT, -0.80],
	"launcher": [Vector3(0.0, 0.010, -0.094), Vector3.RIGHT, -0.82],
	"revolver": [Vector3(-0.010, 0.020, 0.0), Vector3.BACK, 1.45],
}
## The backs of the holes that rounds go into, while the gun is closed. The revolver's are in a
## drum: this is its middle, and the holes sit around it.
const HOLES := {"double": [Vector3(0.0150, 0.052, -0.0716), Vector3(-0.0150, 0.052, -0.0716)], "sawedoff": [Vector3(0.0150, 0.052, -0.0716), Vector3(-0.0150, 0.052, -0.0716)],
	"launcher": [Vector3(0.0, 0.050, -0.0576)], "revolver": []}
const ROUNDS := {"sawedoff": "double"} ## takes the same rounds as another one
const DRUM := Vector3(0.0, 0.0385, -0.0140)
const DRUM_HOLES := 6
const DRUM_WIDE := 0.0128
const RIM := {"double": 0.0022, "sawedoff": 0.0022, "launcher": 0.0042, "revolver": 0.0016} ## this much of a round stays outside
const LONG := {"double": 0.075, "sawedoff": 0.075, "launcher": 0.112, "revolver": 0.050} ## this far behind the hole a round is lined up
const SHY := {"double": 0.024, "sawedoff": 0.024, "launcher": 0.030, "revolver": 0.018} ## the hand stops this far from the hole
static var DRUM_ROLL := 0.3 ## how far that hand is turned around the round
const LOAD_AT := 2.1 ## where on the drum the next round goes in (an angle, 0 = right, up from there)
enum {EMPTY, FULL, CASE}
const NO_SHELLS: Array[String] = ["double", "sawedoff", "launcher", "revolver"] ## nothing flies out when they shoot

var model := ""
var muzzle := Vector3.ZERO ## where bullets leave, from the grip
var sight := Vector3.ZERO ## what you look over or through
var far := 0.18 ## how far that is from the eye while aiming
var shoulder := 0.0 ## the same place on every sight, for holding the gun up to the eye
var glass := Vector3.ZERO ## the opening of a red dot sight: half its width and height
var deep := 0.0 ## and how far its front edge is behind the back one
var aimer: MeshInstance3D ## the sight that is on it
## An empty casing leaves the gun. Where, and which way is out, both as seen from the gun.
signal case_out(at: Vector3, out: Vector3)

## Fists: where they are as seen from here, the middle of the closed fingers with the knuckles to -Z and the
## thumb up. With a grenade the left one isn't on it either.
var fists: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY] ## left, right
var gone := false ## the grenade has left the hand
var body: MeshInstance3D ## the thing itself. Fists have none
var rings: Array[MeshInstance3D] = [] ## the brass knuckles, left and right
var mag: MeshInstance3D
var pump: MeshInstance3D
var slide: MeshInstance3D
var bolt: MeshInstance3D
var tilt: Node3D ## the part that folds out, turning around its hinge
var shell: MeshInstance3D ## the one Bob is putting in
var shell_turn := 0.0 ## turns the hand around the shell, for when the gun is tipped far over
var _slide_t := 0.0
var _work_t := 0.0
var _work_total := 0.5
var _hot := false
# Guns that fold open: what is in every hole, and how loading looks right now (see load_fold and load_drum).
var holes := PackedByteArray()
var tuck := 0.0 ## how far the gun is brought over for loading
var tip := 0.0 ## how far the revolver points up, to drop the empty casings
var jolt := 0.0 ## something snaps open, goes in or snaps shut
var pocket := Vector3(-0.09, -0.27, 0.12) ## the way to where new rounds come from
var _drum: Node3D
var _drum_goal := 0.0
var _top := 0 ## the hole behind the barrel
var _open := 0.0
var _hand := 0.0 ## how much the left hand is busy with rounds
var _away := 0.0 ## how close that hand is to the pocket
var _off := 0.0 ## how far its round is from being in
var _holding := false
var _next := 0 ## the hole that this round is for
var _done := 0 ## so many went in, but don't count yet
var _slid := 0.0 ## how far the empty casings are out
var _in: Array[MeshInstance3D] = []
var _fresh: MeshInstance3D ## the round in the hand
var _round_mesh: Mesh
var _case_mesh: Mesh


## The heavy sniper's whole stock is in the team color. With a skin on it, only a band of that stays.
const SKIN_BANDS := {"sniper": Vector2(-0.36, -0.29)}


## "who" is whose hands it's for, see PersonData. "skin" is the look of it, see Cosmetics.
static func create(p_model: String, team: int, held := false, with_sight := 0, who := "jim", skin := 0) -> WeaponModel:
	var w := WeaponModel.new()
	w.model = p_model if KINDS.has(p_model) else "rifle"
	var mat := Things.material(GameConst.cloth_color(team), held, skin, SKIN_BANDS.get(w.model, Vector2(-100.0, 100.0)))
	var plain := Things.material(GameConst.cloth_color(team), held) # rounds and shells don't take the skin
	if w.model == "knuckles":
		var whose := who if held or who != "bob" else "bobbody" # his arms up close are a bit different from the ones on his body
		for side: String in ["l", "r"]:
			var m := Things.add(w, "knuckles_%s_%s" % [whose, side], mat)
			w.rings.append(m if m != null else Things.add(w, "knuckles_jim_" + side, mat))
	w.body = Things.add(w, w.model, mat)
	w.mag = Things.add(w, w.model + "_mag", mat)
	w.pump = Things.add(w, w.model + "_pump", mat)
	w.slide = Things.add(w, w.model + "_slide", mat)
	w.bolt = Things.add(w, w.model + "_bolt", mat)
	if FOLDS.has(w.model):
		w.tilt = Node3D.new()
		w.tilt.position = FOLDS[w.model][0]
		w.add_child(w.tilt)
		var part := Things.add(w.tilt, w.model + "_tilt", mat)
		part.position = -w.tilt.position
		w._make_holes(mat, plain)
	if w.model == "shotgun":
		w.shell = Things.add(w, "shell_red", plain)
		w.shell.basis = Basis(Vector3.RIGHT, -PI * 0.5)
		w.shell.visible = false
	if w.body != null:
		w.muzzle = w.body.mesh.get_meta("muzzle", Vector3(0, 0, -0.5))
		w.sight = w.body.mesh.get_meta("sight", Vector3(0, 0.09, 0))
		w.far = (w.body.mesh.get_meta("far", Vector3(w.far, 0, 0)) as Vector3).x
	w.shoulder = w.sight.z
	# On the pistol it rides on the slide, on the double barrel on the barrels.
	var on := w as Node3D
	if w.slide != null:
		on = w.slide
	elif w.model == "double":
		on = w.tilt.get_child(0)
	w.aimer = Things.add(on, Sights.model(w.model, with_sight), mat)
	if w.aimer != null:
		w.sight = w.aimer.mesh.get_meta("sight", w.sight)
		w.far = (w.aimer.mesh.get_meta("far", Vector3(w.far, 0, 0)) as Vector3).x
		w.glass = w.aimer.mesh.get_meta("glass", Vector3.ZERO)
		w.deep = (w.aimer.mesh.get_meta("deep", Vector3.ZERO) as Vector3).x
	if held:
		for n in w.find_children("*", "MeshInstance3D", true, false):
			(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(n as MeshInstance3D).extra_cull_margin = 4.0
	return w


func kind() -> String:
	return KINDS[model]


## While looked at through the infrared scope. In a red dot sight only the part behind the glass
## is infrared, so nothing changes then.
func set_heat(on: bool) -> void:
	_hot = on
	if mag != null:
		mag.visible = not on


## A shot: the slide flies back, or the pump or bolt gets worked afterwards.
func fire(interval: float) -> void:
	_slide_t = 1.0
	if pump != null or bolt != null:
		work_it(clampf(interval * 0.75, 0.25, 0.9))


## Works the pump or bolt once.
func work_it(seconds: float) -> void:
	_work_total = seconds
	_work_t = seconds


## 0..1 while the pump or bolt is being worked.
func work() -> float:
	return 1.0 - _work_t / _work_total if _work_t > 0.0 else 0.0


## How far back the pump or bolt is right now.
func pulled() -> float:
	var k := work()
	if k <= 0.25:
		return 0.0
	return smoothstep(0.25, 0.5, k) * (1.0 - smoothstep(0.62, 0.92, k))


func animate(dt: float) -> void:
	if _drum != null:
		_drum.rotation.z = lerp_angle(_drum.rotation.z, _drum_goal, 1.0 - exp(-26.0 * dt))
	_slide_t = move_toward(_slide_t, 0.0, dt * 14.0)
	_work_t = maxf(_work_t - dt, 0.0)
	if slide != null:
		slide.position.z = _slide_t * 0.032
	if pump != null:
		pump.position.z = pulled() * PUMP_WAY
	if bolt != null:
		bolt.position.z = pulled() * BOLT_WAY
		bolt.rotation.z = smoothstep(0.08, 0.25, work()) * (1.0 - smoothstep(0.92, 1.0, work())) * 0.9 if _work_t > 0.0 else 0.0


## The left hand lets go of the gun, throws a grenade and comes back. "k" is how far along it is
## (0..1), "gun" where the gun is, and "path" where the hand goes: places for what it holds, each
## with a time, and how far the wrist is tipped back. Gives back where the grenade is.
func throwing_hand(data: PersonData, k: float, gun: Transform3D, path: Array[Array], g: Grab) -> Transform3D:
	var i := 0
	while i < path.size() - 2 and k > float(path[i + 1][0]):
		i += 1
	var t := smoothstep(0.0, 1.0, clampf((k - float(path[i][0])) / (float(path[i + 1][0]) - float(path[i][0])), 0.0, 1.0))
	var spot: Vector3 = (path[i][1] as Vector3).lerp(path[i + 1][1], t)
	var tip := lerpf(path[i][2], path[i + 1][2], t)
	var held := Transform3D(Basis(Vector3.UP, -0.25) * Basis(Vector3.RIGHT, tip) * Basis(Vector3.BACK, -0.30), spot)
	var grip := data.hold("smg/l").wrist
	var hand := held * Transform3D(grip.basis, grip.origin - Vector3(0.0, -0.045, -0.172))
	# Off the gun at first, and back onto it at the end.
	var away := smoothstep(0.0, 0.13, k) * (1.0 - smoothstep(0.74, 1.0, k))
	g.from = model + "/l"
	g.to = "smg/l"
	g.part = away * lerpf(1.0, 0.55, smoothstep(0.34, 0.42, k)) # opens as the grenade leaves
	g.at = gun.affine_inverse() * between(gun * g.at, hand, away, Vector3(-0.03, -0.05, 0.0))
	if not rings.is_empty(): # that hand is open for a moment, and down there nobody sees them come and go
		rings[0].visible = away < 0.5
	return held


## The trigger hand. It lets go only to work the bolt.
func right_hand(data: PersonData) -> Grab:
	var g := Grab.new()
	g.from = model + "/r"
	g.to = g.from
	g.at = data.hold(g.from).wrist
	if kind() == "fists":
		g.at = fists[1] * g.at
	elif kind() == "grenade":
		if body.visible == gone:
			body.visible = not gone
		if gone: # the fingers stay open after letting go
			g.to = ""
			g.part = 0.55
	if bolt != null and work() > 0.0:
		g.to = "bolt/r"
		g.part = smoothstep(0.0, 0.2, work()) * (1.0 - smoothstep(0.85, 1.0, work()))
		var on := data.hold(g.to).wrist
		on.origin.z += pulled() * BOLT_WAY
		g.at = between(g.at, on, g.part, Vector3(0.03, 0.0, 0.03))
	return g


## The other hand: under the barrel, on the pump, or busy reloading. "k" is how far along the
## reload is (0..1), or for shells one at a time, how far along this shell is; "busy" is 0 while
## not reloading and 1 in the middle of it.
func left_hand(data: PersonData, k: float, busy: float) -> Grab:
	var g := Grab.new()
	var free := kind() == "fists" or kind() == "grenade"
	g.from = model + "/l" if not free else "fists/l"
	g.to = g.from
	g.at = data.hold(g.from).wrist
	if free:
		g.at = fists[0] * g.at
		return g
	if pump != null:
		g.at.origin.z += pulled() * PUMP_WAY
	if shell != null:
		shell.visible = false
	if busy <= 0.0 or not data.holds.has(model + "_mag/l") and shell == null and tilt == null:
		return g
	if tilt != null:
		return _load_hand(data, busy, g)
	if model == "shotgun":
		# Down for a shell, up to the loading port, and in with it.
		g.to = "shell/l"
		var middle := Vector3(0.0, -0.0125, -0.045)
		var on := data.hold(g.to).wrist
		if shell_turn != 0.0:
			var b := Basis(Vector3.BACK, shell_turn)
			on = Transform3D(b * on.basis, middle + b * (on.origin - middle))
		var away := 1.0 - smoothstep(0.30, 0.78, k) if k > 0.18 else smoothstep(0.0, 0.18, k)
		var push := smoothstep(0.80, 1.0, k)
		var way := Vector3(-0.055, -0.20, 0.10) * away + Vector3(0.0, 0.018, -0.045) * push
		on.origin += way
		g.part = busy
		g.at = between(g.at, on, busy, Vector3(-0.02, -0.05, 0.0))
		shell.visible = busy > 0.8 and k > 0.18 and not _hot
		shell.position = middle + way
		return g
	# Out with the old magazine, in with a new one.
	g.to = model + "_mag/l"
	var out := smoothstep(0.18, 0.34, k) * (1.0 - smoothstep(0.50, 0.68, k))
	var gone := Vector3(-0.10, -0.34, 0.16) * out
	var there := data.hold(g.to).wrist
	there.origin += gone
	g.part = smoothstep(0.0, 0.16, k) * (1.0 - smoothstep(0.78, 0.95, k)) * busy
	g.at = between(g.at, there, g.part, Vector3(-0.02, -0.06, 0.02))
	if mag != null:
		mag.position = gone if k > 0.18 and k < 0.70 else Vector3.ZERO
		mag.visible = not (k > 0.36 and k < 0.48) and not _hot
	return g


func _make_holes(mat: Material, plain: Material) -> void:
	var where: Array = HOLES[model]
	var on: Node3D = tilt
	if model == "revolver":
		_drum = Node3D.new()
		_drum.position = DRUM - tilt.position
		tilt.add_child(_drum)
		Things.add(_drum, "revolver_drum", mat)
		on = _drum
		where = range(DRUM_HOLES).map(func(i: int) -> Vector3: return _on_drum(i, 0.0))
	var rounds: String = ROUNDS.get(model, model)
	_round_mesh = load("res://models/%s_round.res" % rounds)
	_case_mesh = load("res://models/%s_case.res" % rounds)
	for at: Vector3 in where:
		var m := Things.add(on, rounds + "_round", plain)
		m.transform = Transform3D(POINTS, at - (tilt.position if _drum == null else Vector3.ZERO))
		m.visible = false
		_in.append(m)
		holes.append(FULL)
	_fresh = Things.add(self, rounds + "_round", plain)
	_fresh.visible = false


const POINTS := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP) ## turns a round, which points up, forward


## Hole "i", as seen from the middle of the drum, with the drum turned this far.
static func _on_drum(i: int, turned: float) -> Vector3:
	var a := PI * 0.5 + i * TAU / DRUM_HOLES + turned
	return Vector3(cos(a), sin(a), 0.0) * DRUM_WIDE


## Tells the gun how many rounds are in it. One less was a shot, one more went in.
func sync(loaded: int) -> void:
	if tilt == null:
		return
	var have := holes.count(FULL)
	while have > loaded and have > 0:
		if _drum != null:
			_top = (_top + 1) % DRUM_HOLES
		else:
			_top = 0
		while holes[_top] != FULL:
			_top = (_top + 1) % holes.size()
		holes[_top] = CASE
		have -= 1
	while have < mini(loaded, holes.size()):
		holes[_first_free()] = FULL
		have += 1
	if _open <= 0.0 and _drum != null:
		_drum_goal = -_top * TAU / DRUM_HOLES
		_show([])


func _first_free() -> int:
	var i := holes.find(EMPTY)
	return i if i >= 0 else holes.find(CASE)


## The double barrels and the launcher, "t" seconds into a reload that takes "total" seconds: they
## break open, the empty casings fly out, new rounds go in one by one, and they snap shut.
func load_fold(t: float, total: float) -> void:
	var free: Array[int] = []
	for i in holes.size():
		if holes[i] != FULL:
			free.append(i)
	var n := maxi(free.size(), 1)
	_open = smoothstep(0.08, 0.30, t) * (1.0 - smoothstep(total - 0.34, total - 0.12, t))
	tuck = smoothstep(0.0, 0.28, t) * (1.0 - smoothstep(total - 0.24, total, t))
	jolt = _bump(t, 0.29, 0.05) - _bump(t, total - 0.11, 0.045) * 1.4
	_slid = smoothstep(0.24, 0.34, t) * 0.020
	if t >= 0.34:
		_drop_cases()
	var each := (total - 0.96) / n
	var i := clampi(floori((t - 0.42) / each), 0, n - 1)
	var x := t - 0.42 - i * each
	var push := clampf(each * 0.22, 0.10, 0.24)
	var rise := minf(each * 0.50, 0.65)
	var last := t - 0.42 - n * each
	_hand = smoothstep(0.34, 0.54, t) * (1.0 - smoothstep(0.0, 0.20, last))
	_away = 1.0 - smoothstep(each - push - rise, each - push - 0.02, x)
	if i > 0:
		_away = minf(_away, smoothstep(0.0, minf(each * 0.28, 0.35), x))
	_off = float(LONG[model]) * (1.0 - smoothstep(each - push, each - 0.02, x)) if x > each * 0.12 or i == 0 else 0.0
	_holding = last < 0.0 and x > (minf(each * 0.28, 0.35) if i > 0 else 0.0) and x < each - 0.02
	_done = i + (1 if x >= each - 0.02 else 0)
	for q in n:
		jolt += _bump(t, 0.42 + (q + 1) * each - 0.03, 0.035) * 0.6
	_next = free[mini(i, free.size() - 1)] if not free.is_empty() else 0
	_show(free)


## The revolver. First "opening" goes from 0 to "open_time" seconds, then "along" from 0 to 1 for
## every round, and at the end "closing" from 0 to 1.
func load_drum(opening: float, along: float, first: bool, closing: float) -> void:
	var shut := smoothstep(0.0, 0.85, closing)
	_open = smoothstep(0.05, 0.20, opening) * (1.0 - shut)
	tuck = smoothstep(0.0, 0.22, opening) * (1.0 - smoothstep(0.2, 1.0, closing))
	tip = smoothstep(0.06, 0.20, opening) * (1.0 - smoothstep(0.29, 0.46, opening))
	jolt = _bump(opening, 0.19, 0.04) * 0.7 + _bump(along, 0.93, 0.10) * 0.45 - _bump(closing, 0.75, 0.2) * 0.9
	_slid = smoothstep(0.17, 0.25, opening) * 0.014
	if opening >= 0.25:
		_drop_cases()
	_next = _first_free()
	if _next < 0:
		_next = _top
	if opening > 0.12 and closing <= 0.0:
		_drum_goal = LOAD_AT - float(FOLDS.revolver[2]) - PI * 0.5 - _next * TAU / DRUM_HOLES
	_hand = smoothstep(0.02, 0.16, opening) * (1.0 - smoothstep(0.05, 0.9, closing))
	_away = 1.0 - smoothstep(0.24, 0.49, opening)
	var back := 1.0 - smoothstep(0.50, 0.94, along)
	if not first:
		back = minf(back, smoothstep(0.0, 0.40, along))
	_off = float(LONG.revolver) * back
	if closing <= 0.0:
		_away = maxf(_away, back * 0.30) # down and out of the way, so the drum is in sight
	_holding = closing <= 0.0 and along < 0.97 and opening > 0.20 and (first or along > 0.34)
	_done = 0
	_show([])


## Does one of the new rounds go in right now? For the sound.
static func goes_in(left: int, whole: int, n: int) -> bool:
	var each := (whole * GameConst.DT - 0.96) / maxi(n, 1)
	for q in n:
		if whole - left == roundi((0.42 + (q + 1) * each - 0.05) * GameConst.TICK_RATE):
			return true
	return false


## How much the left hand is busy with single rounds.
func loading() -> float:
	return _hand if tilt != null else 0.0


static func _bump(t: float, at: float, wide: float) -> float:
	return exp(-pow((t - at) / wide, 2.0))


func _drop_cases() -> void:
	for i in holes.size():
		if holes[i] == CASE:
			holes[i] = EMPTY
			case_out.emit(_hole(i) + tilt.basis * Vector3(0.0, 0.0, 0.03), tilt.basis * Vector3.BACK)


## Where the back of a hole is, as seen from the gun.
func _hole(i: int) -> Vector3:
	if _drum != null:
		return tilt.transform * (_drum.position + _on_drum(i, _drum.rotation.z if i != _next else _drum_goal))
	return tilt.transform * ((HOLES[model][i] as Vector3) - tilt.position)


func _show(free: Array[int]) -> void:
	tilt.basis = Basis(FOLDS[model][1], float(FOLDS[model][2]) * _open)
	for i in _in.size():
		var what := holes[i]
		var spot := free.find(i)
		if spot >= 0 and spot < _done:
			what = FULL
		var m := _in[i]
		m.visible = (_open > 0.0 or _drum != null) and what != EMPTY and not _hot # a closed revolver still shows its brass
		m.mesh = _case_mesh if what == CASE else _round_mesh
		var home: Vector3 = _on_drum(i, 0.0) if _drum != null else (HOLES[model][i] as Vector3) - tilt.position
		m.position = home + Vector3(0.0, 0.0, float(RIM[model]) + (_slid if what == CASE else 0.0))


## The left hand gets new rounds out of the pocket and pushes them in.
func _load_hand(data: PersonData, busy: float, g: Grab) -> Grab:
	var on := g.at
	if _drum == null: # that hand moves the barrels
		on = Transform3D(tilt.basis, tilt.position - tilt.basis * tilt.position) * g.at
	var out := tilt.basis * Vector3.BACK
	# The drum rolls to the side, but the hand with a round comes up from below.
	var now := Transform3D((tilt.basis if _drum == null else Basis(Vector3.BACK, DRUM_ROLL)) * POINTS, _hole(_next) + out * (float(RIM[model]) + _off) + pocket * _away)
	var rest := Transform3D(POINTS, Vector3(0.0, -0.0125, -0.045)) # that's how the hold was made
	g.to = model + "_round/l"
	g.part = _hand * busy
	# The thumb pushes it the last bit.
	var held := now.translated(out * maxf(float(SHY[model]) - _off, 0.0))
	g.at = between(on, held * rest.affine_inverse() * data.hold(g.to).wrist, g.part, Vector3(-0.03, -0.04, 0.02))
	_fresh.transform = now
	_fresh.visible = _holding and busy > 0.5 and not _hot
	return g


## On the way from one place to another a hand swings a little wide, so it doesn't pass
## through the gun.
static func between(a: Transform3D, b: Transform3D, t: float, wide: Vector3) -> Transform3D:
	if t <= 0.0:
		return a
	if t >= 1.0:
		return b
	return Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), t)), a.origin.lerp(b.origin, t) + wide * sin(t * PI))


func reload_over() -> void:
	if tilt != null:
		_open = 0.0
		tuck = 0.0
		tip = 0.0
		jolt = 0.0
		_hand = 0.0
		_done = 0
		_show([])
		_fresh.visible = false
	elif mag != null:
		mag.position = Vector3.ZERO
		mag.visible = not _hot
	if shell != null:
		shell.visible = false
