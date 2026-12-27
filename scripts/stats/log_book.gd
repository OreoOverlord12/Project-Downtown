class_name LogBook
extends RefCounted
## All matches this copy of the game was in, one small file each, on this PC only.

static var FOLDER := "user://testing/logbook" if About.testing() else "user://logbook"
const SHORTEST := 20.0 ## matches we only looked into for a moment don't count


static var _busy := -1 ## the save that is still running


## A match can be saved more than once while it goes on; the latest version stays. The slow part
## happens in the background, so nobody notices it while playing.
static func save(match_log: MatchLog, until := 0x7FFFFFFF) -> void:
	wait()
	_busy = WorkerThreadPool.add_task(_write.bind(match_log.page(until), match_log.places.duplicate(true)))


## Until everything is on the disk.
static func wait() -> void:
	if _busy >= 0:
		WorkerThreadPool.wait_for_task_completion(_busy)
		_busy = -1


static func _write(page: Dictionary, places: Dictionary) -> void:
	MatchLog.add_places(page, places)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var date := Time.get_datetime_string_from_unix_time(int(page.when) + time_zone()).replace("T", "_").replace(":", "-")
	var path := "%s/%s_%s.json" % [FOLDER, date, String(page.match).validate_filename()]
	# Write it next to the old one first, so that a crash in the middle never costs a page.
	var f := FileAccess.open(path + ".new", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(page))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".new"), ProjectSettings.globalize_path(path))


## The files, oldest first.
static func files() -> PackedStringArray:
	wait()
	var out := PackedStringArray()
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(FOLDER)):
		return out
	for f in DirAccess.get_files_at(FOLDER):
		if f.ends_with(".json"):
			out.append(FOLDER + "/" + f)
	out.sort()
	return out


## One match, or null if the file is damaged or from a version that wrote it differently.
static func read(path: String) -> LogPage:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return null
	return LogPage.from(json.data)


## Where files for the player go: the desktop, if there is one.
static func handy_folder() -> String:
	for there: String in [OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP), OS.get_environment("HOME") + "/Desktop",
			OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS), OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)]:
		if there != "" and DirAccess.dir_exists_absolute(there):
			return there
	return ProjectSettings.globalize_path("user://")


## Puts everything into one file where it's easy to find. Returns where, or "" if it didn't work.
static func export() -> String:
	var path := handy_folder().path_join(About.short() + "-logbook.json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	# The pages go in as they are, one per line.
	f.store_string("{\"logbook\":%d,\"matches\":[\n" % MatchLog.FORMAT)
	var before := ""
	for path_ in files():
		var text := FileAccess.get_file_as_string(path_).strip_edges()
		if text.begins_with("{") and text.ends_with("}"):
			f.store_string(before + text)
			before = ",\n"
	f.store_string("\n]}\n")
	var good := f.get_error() == OK
	f.close()
	return path if good else ""


## Seconds to add to get this PC's own time.
static func time_zone() -> int:
	return int(Time.get_time_zone_from_system().bias) * 60
