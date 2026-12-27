extends SceneTree
# The hands and holds of everybody, out of models/<person>.res into /home/claude/art/out, for extras/map/hands_from_game.py
# and knuckles.py. "arms" is what you see of yourself, "body" is what others see of you.   godot --headless --script ...
func _initialize() -> void:
	for who: String in ["jim", "bob", "tucker", "james", "carl"]:
		var d: PersonData = load("res://models/%s.res" % who)
		for pair: Array in [["", d.arms], ["body", d.body]]:
			var a: Array = (pair[1] as Mesh).surface_get_arrays(0); var f := FileAccess.open("/home/claude/art/out/arms_%s%s.bin" % [who, pair[0]], FileAccess.WRITE)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var b: PackedInt32Array = a[Mesh.ARRAY_BONES]; var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			f.store_32(v.size()); f.store_32(idx.size()); f.store_32(d.joints.size()); f.store_buffer(v.to_byte_array()); f.store_buffer(idx.to_byte_array()); f.store_buffer(b.to_byte_array()); f.store_buffer(w.to_byte_array()); f.store_buffer(d.joints.to_byte_array())
		var h := {}; for k: String in d.holds: h[k] = Array(d.holds[k])
		h["size"] = {"l": d.hold_size.x, "r": d.hold_size.y}; FileAccess.open("/home/claude/art/out/holds_%s.json" % who, FileAccess.WRITE).store_string(JSON.stringify(h)); print(who, "  holds ", d.holds.size())
	quit()
