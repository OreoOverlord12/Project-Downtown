class_name WeaponModel
extends Node3D
## A gun (or the RC controller) made of a few parts that can move: magazine, pump, slide
## and bolt. The grip is at the origin and the barrel points forward (-Z).

## Where one hand goes: from one hold (see PersonData.holds) part of the way to another.
class Grab:
	var at := Transform3D.IDENTITY ## the wrist, as seen from the gun
	var from := ""
	var to := ""
	var part := 0.0

const PUMP_WAY := 0.085 ## how far the pump and the bolt slide
const BOLT_WAY := 0.080

var model := ""
var muzzle := Vector3.ZERO ## where bullets leave, from the grip
var sight := Vector3.ZERO ## what you look over or through
var far := 0.18 ## how far that is from the eye while aiming
var shoulder := 0.0 ## the same place on every sight, for holding the gun up to the eye
var glass := Vector3.ZERO ## the opening of a red dot sight: half its width and height
var deep := 0.0 ## and how far its front edge is behind the back one
var aimer: MeshInstance3D ## the sight that is on it
var mag: MeshInstance3D
var pump: MeshInstance3D
var slide: MeshInstance3D
var bolt: MeshInstance3D
var shell: MeshInstance3D ## the one Bob is putting in
var shell_turn := 0.0 ## turns the hand around the shell, for when the gun is tipped far over
var _slide_t := 0.0
var _work_t := 0.0
var _work_total := 0.5
var _hot := false


static func create(p_model: String, team: int, held := false, with_sight := 0) -> WeaponModel:
	var w := WeaponModel.new()
	w.model = p_model if p_model in ["rifle", "shotgun", "smg", "sniper", "pistol", "controller"] else "rifle"
	var mat := Things.material(GameConst.cloth_color(team), held)
	var body := Things.add(w, w.model, mat)
	w.mag = Things.add(w, w.model + "_mag", mat)
	w.pump = Things.add(w, w.model + "_pump", mat)
	w.slide = Things.add(w, w.model + "_slide", mat)
	w.bolt = Things.add(w, w.model + "_bolt", mat)
	if w.model == "shotgun":
		w.shell = Things.add(w, "shell_red", mat)
		w.shell.basis = Basis(Vector3.RIGHT, -PI * 0.5)
		w.shell.visible = false
	w.muzzle = body.mesh.get_meta("muzzle", Vector3(0, 0, -0.5))
	w.sight = body.mesh.get_meta("sight", Vector3(0, 0.09, 0))
	w.shoulder = w.sight.z
	# On the pistol it rides on the slide.
	w.aimer = Things.add(w.slide if w.slide != null else w as Node3D, Sights.model(w.model, with_sight), mat)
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


## While looked at through the infrared scope. In a red dot sight only the part behind the glass
## is infrared, so nothing changes then.
func set_heat(on: bool) -> void:
	_hot = on
	for n in get_children():
		if n is MeshInstance3D and n != shell:
			(n as MeshInstance3D).visible = not on or n != mag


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
	return held


## The trigger hand. It lets go only to work the bolt.
func right_hand(data: PersonData) -> Grab:
	var g := Grab.new()
	g.from = model + "/r"
	g.to = g.from
	g.at = data.hold(g.from).wrist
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
	g.from = model + "/l"
	g.to = g.from
	g.at = data.hold(g.from).wrist
	if pump != null:
		g.at.origin.z += pulled() * PUMP_WAY
	if shell != null:
		shell.visible = false
	if busy <= 0.0 or model == "controller":
		return g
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


## On the way from one place to another a hand swings a little wide, so it doesn't pass
## through the gun.
static func between(a: Transform3D, b: Transform3D, t: float, wide: Vector3) -> Transform3D:
	if t <= 0.0:
		return a
	if t >= 1.0:
		return b
	return Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), t)), a.origin.lerp(b.origin, t) + wide * sin(t * PI))


func reload_over() -> void:
	if mag != null:
		mag.position = Vector3.ZERO
		mag.visible = not _hot
	if shell != null:
		shell.visible = false
