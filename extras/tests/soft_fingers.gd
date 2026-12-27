extends SceneTree
# Bob's fingers around a double barrel shell: the relaxed ones of the pump shotgun's shell, a bit more closed.
# Run it again after import_people.gd, which puts the calculated ones back.
const BEND := [38, 40, 28, 46, 42, 30, 55, 38, 24, 55, 38, 24]
func _init() -> void:
	for f: String in ["bob", "bob_old"]:
		var path := "res://models/%s.res" % f; var d: PersonData = load(path)
		var a := d.hold("shell/l").fingers; var b := d.hold("double_round/l").fingers; var v: PackedFloat32Array = d.holds["double_round/l"].duplicate()
		for i in PersonData.FINGERS:
			var q := a[i].slerp(b[i], 0.35) if i < 3 else Quaternion(a[i].get_axis(), deg_to_rad(BEND[i - 3]))
			v[12 + i * 4] = q.x; v[13 + i * 4] = q.y; v[14 + i * 4] = q.z; v[15 + i * 4] = q.w
		d.holds["double_round/l"] = v
		print(f, " ", ResourceSaver.save(d, path, ResourceSaver.FLAG_COMPRESS))
	quit()
