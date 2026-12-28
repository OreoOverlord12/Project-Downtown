class_name Updater
extends Node
## Keeps the game up to date. Looks at the game's GitHub page for a newer version, downloads it,
## checks it, puts it in place of this one and starts it.
##
## The old copy stays until the new one has proven that it starts on this computer, so whatever
## goes wrong on the way, there is always a game that works.
##
## Betas are different: nobody gets one without asking for it in Settings > Updates. There you can also
## go back to the normal version. The finished version after a beta comes by itself, like any other.

signal found(version: String) ## there's a newer one
signal no_answer ## couldn't find out
signal beta_checked ## see "beta" and "beta_state"
signal wanted(what: Get) ## somebody pressed a button for it in Settings
signal progress(part: float, text: String) ## 0..1
signal failed(why: String)
signal restarting

## What to get: the newest version, the newest beta, or the normal version instead of this beta.
enum Get { UPDATE, BETA, NORMAL }
enum BetaState { UNKNOWN, LOOKING, NONE, THERE, NO_ANSWER }

## Something we could download.
class Offer:
	var version := ""
	var file := ""
	var sum := ""
	var size := 0

const PAGE := About.HOME + "/releases/latest"
const LIST := PAGE + "/download/update.json"
## The newest beta. The button for betas on GitHub replaces this file every time.
const BETA_LIST := About.HOME + "/releases/download/beta-latest/update.json"
const FILES := About.HOME + "/releases/download/v%s/%s"
const FOLDER := "user://update"
const NOTES := FOLDER + "/state.cfg"
const BIGGEST := 1_000_000_000
## The certificates of everybody who vouches for websites, as collected by Mozilla.
const ROOTS := "res://scripts/update/roots.crt"
const YES := 42 ## the answer to "are you version so-and-so?"

const TRY_AGAIN := "Download failed. Check your internet and try again."
const BROKEN := "The download was damaged and has been deleted. The installed game is unchanged."
const NO_PLACE := "No permission to change this folder. Move the game to Documents or the desktop, or download the new version from the website."
const NO_BACKUP := "The backup failed, so nothing was changed. Check the free disk space."
const NO_START := "The new version doesn't start on this PC. The old one was kept."

var version := "" ## the newest one, if it's newer than ours
var busy := false
var tried_before := false ## it was put in place once, and yet we're still the old one
var latest: Offer ## the newest normal version, also if it's this one or an older one
var beta: Offer ## the newest beta, if it's newer than this version
var beta_state := BetaState.UNKNOWN
var getting := Get.UPDATE ## what the last start() was for

static var live: Updater ## the one in this game, or null

var _http: HTTPRequest
var _own_roots := false ## this computer can't tell if GitHub is really GitHub, so use our list
var _offer: Offer ## what we're getting
var _look_for_beta := false
var _list := LIST
var _beta_list := BETA_LIST
var _files := FILES
var _exe := OS.get_executable_path()
var _thread: Thread
var _seen := 0
var _seen_at := 0


## Is this a finished copy of the game, and not the project in Godot?
static func possible() -> bool:
	return OS.has_feature("template") and OS.get_name() in ["Windows", "Linux"]


static func mine() -> String:
	return str(ProjectSettings.get_setting("application/config/version"))


## "0.5.10" is newer than "0.5.9".
static func is_newer(a: String, b: String) -> bool:
	var x := a.split(".")
	var y := b.split(".")
	for i in maxi(x.size(), y.size()):
		var m := int(x[i]) if i < x.size() else 0
		var n := int(y[i]) if i < y.size() else 0
		if m != n:
			return m > n
	return false


static func looks_right(v: String) -> bool:
	return RegEx.create_from_string("^\\d{1,4}(\\.\\d{1,4}){1,3}$").search(v) != null


func _ready() -> void:
	live = self
	# Automatic tests bring their own page, and it can only be on this computer.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--update-from=http://127.0.0.1:") or a.begins_with("--update-from=https://127.0.0.1:"):
			var base := a.trim_prefix("--update-from=")
			_list = base + "/update.json"
			_beta_list = base + "/beta.json"
			_files = base + "/v%s/%s"
	_clean_up()


## What's left of the last update. The old copy may need a moment to close.
func _clean_up() -> void:
	for i in 20:
		var left := false
		for path: String in [_beside("old"), _beside("new")]:
			if FileAccess.file_exists(path) and not busy:
				left = DirAccess.remove_absolute(path) != OK or left
		if not left or busy:
			return
		await get_tree().create_timer(1.0).timeout


## A file next to the game: "Game.exe" -> "Game.new.exe".
func _beside(what: String) -> String:
	var end := ".exe" if OS.get_name() == "Windows" else ".x86_64"
	return _exe.trim_suffix(end) + "." + what + end


# --- Is there a newer one? ---------------------------------------------------------------

## Only a beta also looks for newer betas by itself. The others don't even ask.
func check(with_betas := About.is_beta()) -> void:
	_look_for_beta = _look_for_beta or with_betas
	if with_betas:
		beta_state = BetaState.LOOKING
	if busy:
		return # looks for the beta when it's done
	busy = true
	var answer := await _ask(_list)
	var other: Array = []
	if _look_for_beta:
		_look_for_beta = false
		other = await _ask(_beta_list)
	busy = false
	var good := _is_good(answer)
	if good:
		latest = _read_list(answer[3], false)
	if not other.is_empty():
		_read_beta(other)
	if good:
		if latest != null and is_newer(latest.version, mine()):
			version = latest.version
			var state := ConfigFile.new()
			tried_before = state.load(NOTES) == OK and str(state.get_value("update", "tried", "")) == version
			found.emit(version)
	else:
		NetLog.add("Couldn't check for a new version (%d, %d)" % [answer[0], answer[1]])
		no_answer.emit()
	if _look_for_beta and not busy: # somebody asked in the meantime
		check(true)


static func _is_good(answer: Array) -> bool:
	return answer[0] == HTTPRequest.RESULT_SUCCESS and answer[1] == 200


func _read_beta(answer: Array) -> void:
	beta = _read_list(answer[3], true) if _is_good(answer) else null
	if beta != null and (not is_newer(beta.version, mine()) or (latest != null and is_newer(latest.version, beta.version))):
		beta = null
	if beta != null:
		beta_state = BetaState.THERE
	elif _is_good(answer) or (answer[0] == HTTPRequest.RESULT_SUCCESS and answer[1] == 404): # there has never been one
		beta_state = BetaState.NONE
	else:
		beta_state = BetaState.NO_ANSWER
	beta_checked.emit()


func _ask(address: String) -> Array:
	var answer := await _ask_once(address)
	if answer[0] == HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR and _use_own_roots():
		answer = await _ask_once(address)
	return answer


func _ask_once(address: String) -> Array:
	var http := HTTPRequest.new()
	http.use_threads = true # a slow computer draws few pictures while the city loads
	http.timeout = 15.0
	http.body_size_limit = 100000
	_trust(http)
	add_child(http)
	var answer: Array = [HTTPRequest.RESULT_CANT_CONNECT, 0, [], PackedByteArray()]
	if http.request(address) == OK:
		answer = await http.request_completed
	http.queue_free()
	return answer


## Windows only hands out the certificates it already has, and fetches others when a browser asks
## for them. A fresh or slimmed-down Windows can miss the one for GitHub. Then the game's own list
## does the checking. The computer's list goes first, because some virus scanners need theirs.
func _use_own_roots() -> bool:
	if _own_roots:
		return false
	_own_roots = true
	NetLog.add("This PC doesn't know GitHub's certificate, trying with the game's own list")
	return true


func _trust(http: HTTPRequest) -> void:
	if _own_roots:
		http.set_tls_options(TLSOptions.client(load(ROOTS) as X509Certificate))


## Null if there's nothing in it that we could use.
func _read_list(body: PackedByteArray, betas: bool) -> Offer:
	var json := JSON.new()
	if json.parse(body.get_string_from_utf8()) != OK or not json.data is Dictionary:
		return null
	var data: Dictionary = json.data
	var v := str(data.get("version", ""))
	var ours: Variant = data.get(OS.get_name().to_lower())
	# Whatever is on that page, a beta never comes as a normal update.
	if not looks_right(v) or About.is_beta(v) != betas or not ours is Dictionary:
		return null
	var o := Offer.new()
	o.version = v
	o.file = str((ours as Dictionary).get("file", ""))
	o.sum = str((ours as Dictionary).get("sha256", "")).to_lower()
	o.size = int(str((ours as Dictionary).get("size", "0")))
	if o.file != o.file.validate_filename() or not o.file.ends_with(".zip") or o.sum.length() != 64 or o.size <= 0 or o.size > BIGGEST:
		return null
	return o


## Null if there's nothing to get.
func offer_for(what: Get) -> Offer:
	match what:
		Get.BETA: return beta
		Get.NORMAL: return latest if About.is_beta() else null
	return latest if version != "" else null


# --- Get it ------------------------------------------------------------------------------

func start(what := Get.UPDATE) -> void:
	var o := offer_for(what)
	if busy or o == null:
		return
	busy = true
	getting = what
	_offer = o
	DirAccess.make_dir_recursive_absolute(FOLDER)
	for f in DirAccess.get_files_at(FOLDER):
		if f.ends_with(".zip"):
			DirAccess.remove_absolute(FOLDER.path_join(f))
	# Can we write here at all? Better to know before downloading.
	var probe := FileAccess.open(_beside("new"), FileAccess.WRITE)
	if probe == null:
		_fail(NO_PLACE)
		return
	probe.close()
	DirAccess.remove_absolute(_beside("new"))
	if what == Get.BETA and not About.is_beta() and not BetaBackup.make():
		_fail(NO_BACKUP)
		return
	progress.emit(0.0, "Downloading version %s..." % _offer.version)
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.download_chunk_size = 262144
	_http.download_file = FOLDER.path_join("new.zip")
	_http.request_completed.connect(_on_downloaded)
	_trust(_http)
	add_child(_http)
	_seen = -1
	_seen_at = Time.get_ticks_msec()
	if _http.request(_files % [_offer.version, _offer.file.uri_encode()]) != OK:
		_drop_download()
		_fail(TRY_AGAIN)


func cancel() -> void:
	if _http != null:
		_drop_download()
		busy = false


func can_cancel() -> bool:
	return _http != null


func _drop_download() -> void:
	_http.cancel_request()
	_http.queue_free()
	_http = null


func _process(_dt: float) -> void:
	if _http == null:
		return
	var now := Time.get_ticks_msec()
	var have := _http.get_downloaded_bytes()
	if have != _seen:
		_seen = have
		_seen_at = now
		progress.emit(clampf(float(have) / _offer.size, 0.0, 1.0) * 0.9, "Downloading version %s: %d of %d MB" % [_offer.version, have / 1000000, _offer.size / 1000000])
	elif now - _seen_at > 45000:
		_drop_download()
		_fail(TRY_AGAIN)


func _on_downloaded(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if _http == null:
		return
	_http.queue_free()
	_http = null
	if result == HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR and _use_own_roots():
		busy = false
		start(getting)
		return
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_fail(TRY_AGAIN)
		return
	progress.emit(0.92, "Checking it...")
	_thread = Thread.new()
	_thread.start(_install)


# --- Put it in place ---------------------------------------------------------------------

## Runs next to the game, because this takes a few seconds.
func _install() -> void:
	var why := _unpack()
	if why == "":
		why = _swap()
	_installed.call_deferred(why)


func _unpack() -> String:
	var zip_path := FOLDER.path_join("new.zip")
	if FileAccess.get_sha256(zip_path) != _offer.sum:
		return BROKEN
	var zip := ZIPReader.new()
	if zip.open(zip_path) != OK:
		return BROKEN
	var inside := ""
	for f in zip.get_files():
		# Whatever it's called: the name of the game can change.
		if f.get_extension() == ("exe" if OS.get_name() == "Windows" else "x86_64"):
			inside = f
	var data := zip.read_file(inside) if inside != "" else PackedByteArray()
	if data.size() < 1000000:
		return BROKEN
	var fresh := _beside("new")
	var out := FileAccess.open(fresh, FileAccess.WRITE)
	if out == null:
		return NO_PLACE
	var stored := out.store_buffer(data)
	out.close()
	if not stored or FileAccess.get_size(fresh) != data.size():
		DirAccess.remove_absolute(fresh)
		return "Not enough disk space for the update."
	if OS.get_name() == "Linux":
		FileAccess.set_unix_permissions(fresh, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER | FileAccess.UNIX_EXECUTE_OWNER
			| FileAccess.UNIX_READ_GROUP | FileAccess.UNIX_EXECUTE_GROUP | FileAccess.UNIX_READ_OTHER | FileAccess.UNIX_EXECUTE_OTHER)
	# Does it start here? Virus scanners and old systems can get in the way.
	if OS.execute(fresh, ["--headless", "--", "--are-you=" + _offer.version]) != YES:
		DirAccess.remove_absolute(fresh)
		return NO_START
	# The guide goes along. If that doesn't work it's no reason to stop.
	for f in zip.get_files():
		if f.get_file() == "HOW TO PLAY.txt":
			var guide := FileAccess.open(_exe.get_base_dir().path_join("HOW TO PLAY.txt"), FileAccess.WRITE)
			if guide != null:
				guide.store_buffer(zip.read_file(f))
	zip.close()
	DirAccess.remove_absolute(zip_path)
	return ""


func _swap() -> String:
	var state := ConfigFile.new()
	state.set_value("update", "tried", _offer.version)
	state.save(NOTES)
	var old := _beside("old")
	var moved := false
	for i in 25: # something may be reading the file right now
		if FileAccess.file_exists(old):
			DirAccess.remove_absolute(old)
		moved = DirAccess.rename_absolute(_exe, old) == OK
		if moved:
			break
		OS.delay_msec(200)
	if not moved:
		DirAccess.remove_absolute(_beside("new"))
		return NO_PLACE
	for i in 25:
		if DirAccess.rename_absolute(_beside("new"), _exe) == OK:
			return ""
		OS.delay_msec(200)
	DirAccess.rename_absolute(old, _exe)
	return NO_PLACE


func _installed(why: String) -> void:
	_thread.wait_to_finish()
	_thread = null
	if why != "":
		_fail(why)
		return
	progress.emit(1.0, "Done. Starting version %s..." % _offer.version)
	# Give the message a moment on screen.
	await get_tree().create_timer(0.6).timeout
	var args := PackedStringArray()
	args.append_array(OS.get_cmdline_args())
	if not OS.get_cmdline_user_args().is_empty() and "--" not in args:
		args.append("--")
		args.append_array(OS.get_cmdline_user_args())
	if OS.create_process(_exe, args) <= 0:
		busy = false
		failed.emit("Update installed. Restart the game.")
		return
	restarting.emit()


func _fail(why: String) -> void:
	busy = false
	NetLog.add("Update to %s: %s" % [_offer.version, why])
	failed.emit(why)


func _exit_tree() -> void:
	if live == self:
		live = null
	if _thread != null:
		_thread.wait_to_finish()
