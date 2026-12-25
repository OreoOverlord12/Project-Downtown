extends SceneTree
# Loads every script and reports the ones that don't compile.
func _initialize() -> void:
	var bad := 0
	var dirs := ["res://scripts"]
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		for s in DirAccess.get_directories_at(d): dirs.append(d + "/" + s)
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				var r := load(d + "/" + f) as GDScript
				if r == null or not r.can_instantiate():
					print("BAD ", d, "/", f); bad += 1
	print("checked, bad: ", bad)
	quit()
