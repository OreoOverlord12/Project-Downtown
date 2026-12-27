extends Node
## Every script, weapon and class in the game loads. Run it first after changing things.

func _ready() -> void:
	var bad := 0
	var list: Array[String] = []
	_walk("res://scripts", list)
	for p in list:
		var s := load(p) as GDScript
		if s == null or not s.can_instantiate():
			print("BAD ", p)
			bad += 1
	for p: String in ["res://weapons", "res://classes"]:
		for f in DirAccess.get_files_at(p):
			if f.ends_with(".tres") and load(p + "/" + f) == null:
				print("BAD ", p, "/", f)
				bad += 1
	print("checked ", list.size(), " scripts, bad: ", bad)
	get_tree().quit(1 if bad > 0 else 0)


func _walk(d: String, out: Array[String]) -> void:
	for f in DirAccess.get_files_at(d):
		if f.ends_with(".gd"):
			out.append(d + "/" + f)
	for sub in DirAccess.get_directories_at(d):
		_walk(d + "/" + sub, out)
