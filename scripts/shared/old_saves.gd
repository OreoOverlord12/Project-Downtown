extends Node
## Up to 0.5.6 the game had another name, and the save folder was named after it. The first start
## with the new name copies everything over: settings, logbook, the player's code, and what the
## updater remembers. It happens once, never replaces a file that's already here, and the old
## folder stays the way it is.
##
## This has to run before anything else reads or writes a file, so it's the first autoload.

const OLD_NAME := "Class Shooter"
const DONE := "user://moved_in.txt"
const SKIP := ["logs", "shader_cache", "vulkan", "new.zip"] ## not worth taking along

## The old updater starts a new version for a moment, to see if it runs on this computer. The old
## game is still open then and saves its settings after that. So don't touch any files yet.
var only_asked := false


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		only_asked = only_asked or a.begins_with("--are-you=")
	if not only_asked and not FileAccess.file_exists(DONE):
		bring(old_folder(), OS.get_user_data_dir())


static func old_folder() -> String:
	return OS.get_data_dir().path_join("Godot" if OS.get_name() == "Windows" else "godot").path_join("app_userdata").path_join(OLD_NAME)


static func bring(from: String, to: String) -> void:
	var fine := true
	var count := 0
	if DirAccess.dir_exists_absolute(from):
		var todo: Array[String] = [""]
		while not todo.is_empty():
			var part: String = todo.pop_back()
			DirAccess.make_dir_recursive_absolute(to.path_join(part))
			for d in DirAccess.get_directories_at(from.path_join(part)):
				if d not in SKIP:
					todo.append(part.path_join(d))
			for f in DirAccess.get_files_at(from.path_join(part)):
				var target := to.path_join(part).path_join(f)
				if f in SKIP or f.ends_with(".new") or f.begins_with(".") or FileAccess.file_exists(target):
					continue
				# Under another name first, so a crash in the middle never leaves half a file.
				if DirAccess.copy_absolute(from.path_join(part).path_join(f), target + ".new") == OK \
						and DirAccess.rename_absolute(target + ".new", target) == OK:
					count += 1
				else:
					fine = false
		print("[saves] Brought %d files along from the old folder" % count)
	if fine: # otherwise the rest gets another chance next time
		var f := FileAccess.open(to.path_join(DONE.get_file()), FileAccess.WRITE)
		if f != null:
			f.store_string("%d files came from the folder of an older version. This is only done once.\n" % count)
