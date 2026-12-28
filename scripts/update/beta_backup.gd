class_name BetaBackup
extends RefCounted
## A copy of everything the game has saved, made just before somebody's first step into a beta:
## progress, settings, the logbook and the player's code. A beta can have mistakes in it that break one
## of those. Settings > Updates brings the copy back.

static var FOLDER := "user://testing/before_beta" if About.testing() else "user://before_beta"
static var FROM := "user://testing" if About.testing() else "user://"
const SKIP := ["logs", "shader_cache", "vulkan", "update", "testing", "before_beta", "before_beta.new"]
const NOTE := "made.cfg" ## written last: without it the copy isn't complete


## Replaces the one from the time before. False if something couldn't be copied; then the old one stays.
static func make() -> bool:
	Settings.save_file()
	var fresh := FOLDER + ".new"
	_remove(fresh)
	if not _copy(FROM, fresh, SKIP, true):
		_remove(fresh)
		return false
	var note := ConfigFile.new()
	note.set_value("backup", "version", About.version())
	note.set_value("backup", "when", int(Time.get_unix_time_from_system()))
	if note.save(fresh.path_join(NOTE)) != OK:
		_remove(fresh)
		return false
	_remove(FOLDER)
	return DirAccess.rename_absolute(_real(fresh), _real(FOLDER)) == OK


static func is_there() -> bool:
	return FileAccess.file_exists(FOLDER.path_join(NOTE))


static func when() -> int:
	var note := ConfigFile.new()
	return int(note.get_value("backup", "when", 0)) if note.load(FOLDER.path_join(NOTE)) == OK else 0


## Empty if there was no progress yet.
static func progress() -> Dictionary:
	return ProgressFile.read_copy(_progress_path()) if FileAccess.file_exists(_progress_path()) else {}


static func _progress_path() -> String:
	return FOLDER.path_join("progress").path_join("progress.json")


## Progress and settings go back to how they were. The logbook only gets back what is missing, so no
## match is ever lost. The progress of right now is kept as a file, like with every other restore.
static func restore() -> bool:
	if not is_there():
		return false
	if not progress().is_empty() and not Progress.restore_copy(_progress_path()):
		return false
	var settings := FOLDER.path_join(Settings.FILE.get_file())
	if FileAccess.file_exists(settings):
		if DirAccess.copy_absolute(_real(settings), _real(Settings.FILE)) != OK:
			return false
		Settings.values = Settings.DEFAULTS.duplicate()
		Settings.binds = {}
		Settings.load_file()
		InputSetup.apply()
		Settings.apply()
	var book := FOLDER.path_join("logbook")
	return not DirAccess.dir_exists_absolute(book) or _copy(book, LogBook.FOLDER, [], false)


static func _copy(from: String, to: String, skip: Array, replace: bool) -> bool:
	if DirAccess.make_dir_recursive_absolute(to) != OK:
		return false
	for f in DirAccess.get_files_at(from):
		var target := to.path_join(f)
		if f in skip or (not replace and FileAccess.file_exists(target)):
			continue
		if DirAccess.copy_absolute(_real(from.path_join(f)), _real(target)) != OK:
			return false
	for d in DirAccess.get_directories_at(from):
		if d not in skip and not _copy(from.path_join(d), to.path_join(d), skip, replace):
			return false
	return true


## Only ever used on this backup's own folders.
static func _remove(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for d in DirAccess.get_directories_at(path):
		_remove(path.path_join(d))
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)


static func _real(path: String) -> String:
	return ProjectSettings.globalize_path(path)
