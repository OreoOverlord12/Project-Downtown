extends Node
## Picks how the game talks to the graphics card: Vulkan, or OpenGL for older ones.
##
## Vulkan is the better one, but old graphics cards and drivers can crash on it. This runs before
## anything is drawn, so an old card never gets that far: the game starts itself again in OpenGL.
## For cards nobody thought of there's a note on the disk while the game starts. If it's still
## there the next time, the last start went wrong, and OpenGL gets its turn.
##
## The choice is kept in OVERRIDE, which the engine reads before it touches the graphics card
## (see "project_settings_override" in project.godot). So all of this happens once per computer.

enum Mode { AUTOMATIC, VULKAN, OPENGL }

const OVERRIDE := "user://graphics.cfg" ## only there when the game should use OpenGL
const NOTES := "user://graphics_state.cfg"
const AGAIN := "--graphics-again" ## we already started ourselves again, don't do it twice
const MENU_FRAMES := 30 ## this many pictures of the menu, for this long, and the start went well
const MENU_SECONDS := 2.5
const MATCH_SECONDS := 10.0

var leaving := false ## starting again in the other mode, so don't bother with anything
var message := "" ## something the player should know about the last start
var mode := Mode.AUTOMATIC

var _notes := ConfigFile.new()
var _watching := false
var _phase := "" ## what we're waiting to see go well: "menu" or "match"
var _lock: PacketPeerUDP ## held while starting, so another copy can tell we're still alive
var _frames := 0
var _since := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	if not OS.has_feature("template") or DisplayServer.get_name() == "headless":
		return # in the Godot editor, or a server: nothing to choose
	_watching = true
	_notes.load(NOTES)
	mode = clampi(int(_note("choice", "mode", Mode.AUTOMATIC)), 0, 2) as Mode
	var again := AGAIN in OS.get_cmdline_user_args()
	var crashed := _last_start_crashed()
	if in_opengl():
		if crashed:
			_forget_start()
		if bool(_note("vulkan", "tell", false)):
			message = "The game didn't start right last time, so it uses OpenGL now."
			_notes.erase_section_key("vulkan", "tell")
			_save()
		if mode == Mode.VULKAN and FileAccess.file_exists(OVERRIDE) and not again:
			_go(false)
		return
	if should_be_opengl(mode): # the engine's file is gone, but we still know better
		if not again:
			_go(true)
		return
	if crashed:
		var fails := int(_note("vulkan", "fails", 0)) + 1
		_notes.set_value("vulkan", "fails", fails)
		_forget_start()
		# Where it has worked before, one bad start can be anything: a power cut, or somebody
		# who got impatient. Two in a row can't.
		if (fails >= 2 or not _worked("menu") or _crashed_in == "match" and not _worked("match")) and not again:
			_learn("crash")
			if mode == Mode.VULKAN:
				mode = Mode.AUTOMATIC
				_notes.set_value("choice", "mode", mode)
			_notes.set_value("vulkan", "tell", true)
			_go(true)
			return
	if mode == Mode.AUTOMATIC and not again and is_old(RenderingServer.get_video_adapter_name(), _vulkan_version()):
		_learn("old")
		_go(true)
		return
	_begin("menu")


# --- What are we on? -----------------------------------------------------------------------

## Not in the Godot editor.
func can_choose() -> bool:
	return _watching


static func in_opengl() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


## Which mode the game should be in, going by the player's choice and what we learned.
func should_be_opengl(choice: Mode) -> bool:
	if choice == Mode.AUTOMATIC:
		return bool(_note("learned", "opengl", false))
	return choice == Mode.OPENGL


## One line for the settings page.
func explain() -> String:
	if not in_opengl():
		return "Now: Vulkan, the best one for most PCs."
	if mode == Mode.AUTOMATIC:
		match str(_note("learned", "why", "")):
			"old": return "Now: OpenGL, because it works better with this graphics card."
			"crash": return "Now: OpenGL, because Vulkan didn't work on this PC."
	return "Now: OpenGL."


## "1.0.56" -> 1.0. Zero if this isn't Vulkan (Windows can also use Direct3D).
static func _vulkan_version() -> float:
	if RenderingServer.get_current_rendering_driver_name() != "vulkan":
		return 0.0
	var p := RenderingServer.get_video_adapter_api_version().split(".")
	return float("%d.%d" % [int(p[0]), int(p[1])]) if p.size() >= 2 else 0.0


## Graphics cards that have Vulkan on paper, but not well enough. The engine's makers name these
## generations for OpenGL only. A driver with the very first Vulkan is just as bad: any driver
## from the last seven years has a newer one.
static func is_old(card: String, vulkan: float) -> bool:
	if vulkan > 0.0 and vulkan < 1.1:
		return true
	var c := card.to_lower().replace("(r)", "").replace("(tm)", "")
	if "nvidia" in c or "geforce" in c or "quadro" in c:
		# GeForce 600 and 700 (Kepler). The 745 and 750 are newer inside, and so is the 840M and up.
		var m := RegEx.create_from_string("\\b(?:gtx|gts|gt|geforce)\\s*([4-7]\\d\\d)(?!\\d)").search(c)
		if m != null:
			return int(m.get_string(1)) not in [745, 750]
		if RegEx.create_from_string("\\bgtx\\s*(870m|880m)|\\bgeforce 9[12]0m\\b|\\bgtx titan(?! x)|\\bquadro k(?!620\\b|1200\\b|2200\\b)\\d").search(c) != null:
			return true
		return "nvk nve" in c or "nvk nvf" in c or "nvk gk" in c
	if "intel" in c:
		# The 3rd and 4th generation of Intel Core (2012 to 2014).
		return "(ivb" in c or "(hsw" in c or "(byt" in c or RegEx.create_from_string("graphics (?:p?4[0-6]00|2500|5000|5100|5200|p5200)\\b").search(c) != null
	return false


# --- Did it start well? --------------------------------------------------------------------

var _crashed_in := ""


## Is there a note of a start that never finished, from a copy that isn't running anymore?
func _last_start_crashed() -> bool:
	_crashed_in = str(_note("start", "phase", ""))
	if _crashed_in == "":
		return false
	var port := int(_note("start", "lock", 0))
	if port <= 0:
		return true
	var u := PacketPeerUDP.new()
	var free := u.bind(port, "127.0.0.1") == OK
	u.close()
	if not free:
		_crashed_in = "" # somebody started the game twice, and the other one is still at it
	return free


func _begin(phase: String) -> void:
	_phase = phase
	_frames = 0
	_since = 0
	if _lock == null:
		_lock = PacketPeerUDP.new()
		if _lock.bind(0, "127.0.0.1") != OK:
			_lock = null
	_notes.set_value("start", "phase", phase)
	_notes.set_value("start", "lock", _lock.get_local_port() if _lock != null else 0)
	_save()


func _forget_start() -> void:
	_phase = ""
	set_process(false)
	if _notes.has_section("start"):
		_notes.erase_section("start")
	if _lock != null:
		_lock.close()
		_lock = null
	_save()


## The menu is there. From now on, count the pictures that make it to the screen.
func menu_shown() -> void:
	if _phase == "menu":
		_since = Time.get_ticks_msec()
		_frames = Engine.get_frames_drawn()
		set_process(true)


## The first match on this graphics card shows a lot of things for the first time.
func match_shown() -> void:
	if _watching and not leaving and not in_opengl() and not _worked("match"):
		_begin("match")
		_since = Time.get_ticks_msec()
		_frames = Engine.get_frames_drawn()
		set_process(true)


func _process(_dt: float) -> void:
	var seconds := (Time.get_ticks_msec() - _since) / 1000.0
	if Engine.get_frames_drawn() - _frames < MENU_FRAMES or seconds < (MENU_SECONDS if _phase == "menu" else MATCH_SECONDS):
		return
	_notes.set_value("vulkan", "card", _card())
	_notes.set_value("vulkan", _phase + "_ok", true)
	_notes.set_value("vulkan", "fails", 0)
	if _phase == "match" and str(_note("learned", "why", "")) == "crash":
		_notes.erase_section("learned") # they tried Vulkan again by hand, and now it works
	_forget_start()


## The game is being closed the normal way, so whatever we were waiting for didn't crash.
func closing() -> void:
	if _phase != "":
		_forget_start()


func _exit_tree() -> void:
	closing()


func _worked(phase: String) -> bool:
	return str(_note("vulkan", "card", "")) == _card() and bool(_note("vulkan", phase + "_ok", false))


## A new driver usually brings a new version, and then it has to prove itself again.
static func _card() -> String:
	return "%s, %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()]


# --- Changing it ---------------------------------------------------------------------------

## The player picked something in the settings. True if the game has to start again for it.
func choose(choice: Mode) -> bool:
	if not _watching:
		return false
	mode = choice
	_notes.set_value("choice", "mode", choice)
	if choice == Mode.VULKAN:
		# A fresh chance. If it goes wrong the game comes back in OpenGL.
		for key: String in ["menu_ok", "match_ok", "fails"]:
			if _notes.has_section_key("vulkan", key):
				_notes.erase_section_key("vulkan", key)
	_save()
	_write_override(should_be_opengl(choice))
	return should_be_opengl(choice) != in_opengl()


func start_again() -> void:
	LogBook.wait()
	_go(should_be_opengl(mode))


func _learn(why: String) -> void:
	_notes.set_value("learned", "opengl", true)
	_notes.set_value("learned", "why", why)
	_notes.set_value("learned", "card", _card())
	NetLog.add("Graphics: OpenGL from now on (%s): %s" % [why, _card()])


func _go(opengl: bool) -> void:
	leaving = true
	_forget_start()
	_write_override(opengl)
	var args := PackedStringArray(["--rendering-method", "gl_compatibility" if opengl else "mobile"])
	args.append_array(OS.get_cmdline_args())
	args.append("--")
	for a in OS.get_cmdline_user_args():
		if a != AGAIN:
			args.append(a)
	args.append(AGAIN)
	print("[graphics] Starting again with ", "OpenGL" if opengl else "Vulkan")
	RenderingServer.render_loop_enabled = false # not a single picture more
	if OS.create_process(OS.get_executable_path(), args) <= 0:
		# Can't start it ourselves. The next start is right anyway.
		RenderingServer.render_loop_enabled = true
		leaving = false
		return
	get_tree().quit()


func _write_override(opengl: bool) -> void:
	if not opengl:
		if FileAccess.file_exists(OVERRIDE):
			DirAccess.remove_absolute(OVERRIDE)
		return
	var f := FileAccess.open(OVERRIDE, FileAccess.WRITE)
	if f != null:
		f.store_string("; Written by the game: use OpenGL on this PC. Settings > Picture > Graphics mode changes it.\n[rendering]\nrenderer/rendering_method=\"gl_compatibility\"\n")


func _note(section: String, key: String, otherwise: Variant) -> Variant:
	return _notes.get_value(section, key, otherwise)


func _save() -> void:
	_notes.save(NOTES)
