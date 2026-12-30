extends Node
## The player's preferences. Saved on this PC only.

signal changed

static var FILE := "user://testing/settings.cfg" if About.testing() else "user://settings.cfg"
const RULES := 4 ## goes up when the usual match rules change, so old saved ones don't stay around

## How finished pictures get to the screen. Without any of this the screen can switch to a new
## picture halfway down, which splits windows and door frames while you turn ("tearing").
enum Sync { OFF, NO_TEARING, WAIT }

const DEFAULTS := {
	"player_name": "",
	"class_index": 0,
	"look": -1, ## skin color, -1 = pick one on the first start
	"number": -1, ## on the shirt, -1 = pick one on the first start
	"sights": {}, ## what is on which gun, see Sights
	"gear": {}, ## which guns and grenade, see MyGear
	"cosmetics": {}, ## camos and weapon skins, see MyCosmetics
	"rules": RULES,
	"news_seen": "", ## the version whose "What's new" was last closed
	"join_address": "",
	"mouse_sensitivity": 2.5,
	"invert_y": false,
	"stick_sensitivity_x": 5.0,
	"stick_sensitivity_y": 3.6,
	"stick_deadzone": 0.14,
	"stick_invert_y": false,
	"aim_assist": true,
	"vibration": true,
	"aim_sensitivity": 1.0,
	"sprint_toggle": false,
	"pad_sprint_toggle": true, # holding a stick down while steering with it is no fun
	"pad_crouch_toggle": true,
	"pad_aim_toggle": false,
	"crouch_toggle": true,
	"aim_toggle": false,
	"fov": 95.0,
	"camera_shake": true,
	"volume": 0.8,
	"effects_volume": 1.0,
	"ambience": 0.6,
	"music": 0.6,
	"hit_sound": true,
	"chat": true,
	"voice": 1, ## 0 = off, 1 = hold a key to talk, 2 = always on
	"voice_volume": 1.0,
	"noise_filter": true,
	"microphone": "", ## empty = whatever the computer uses
	"window_mode": 1, ## 0 = window, 1 = full screen
	"sync": Sync.NO_TEARING,
	"fps_limit": 240,
	"resolution": 0, ## lines of the 3D picture, 0 = the screen's own resolution
	"quality": 2, ## 0 = low, 1 = medium, 2 = high
	"shadows": 2,
	"antialiasing": 2,
	"brightness": 1.0,
	"ui_scale": 1.0,
	"show_net": true,
	"tags": true,
	"name_size": 1.0,
	"minimap": true,
	"minimap_shape": 0, ## 0 = circle, 1 = square
	"minimap_turns": false, ## with the player. Otherwise north is always up
	"minimap_size": 200.0, ## pixels on the screen, not how much of the map it shows
	"host_port": GameConst.DEFAULT_PORT,
	"host_off": "", ## maps that aren't played when we host, like "city,creekside"
	"host_last": "", ## the last one we hosted: they take turns
	"quick_off": "", ## the same two for Quick Match
	"quick_last": "",
	"host_team_size": 8,
	"host_bot_fill": 6, ## bots fill each team up to this many, 0 = no bots
	"host_team_size_creekside": 12, ## the same for the other maps, see MapList.Entry.setting()
	"host_bot_fill_creekside": 12,
	"host_score_creekside": 100,
	"host_bot_skill": 1,
	"host_score": 50,
	"host_minutes": 15,
	"host_who": 1, ## who can join: 0 = nobody, 1 = friends with the code, 2 = anyone
}

signal sync_checked ## we found out whether the graphics driver can do without tearing

var no_tearing_works := true ## some graphics drivers don't offer it
var _sync_set := -1

var values := {}
var binds := {} ## controls the player changed: "jump/0" is the keyboard, "jump/1" the controller


func _init() -> void:
	values = DEFAULTS.duplicate()


func _ready() -> void:
	if not Graphics.leaving and not OldSaves.only_asked:
		load_file()


func load_file() -> void:
	var cfg := ConfigFile.new()
	var have := cfg.load(FILE) == OK
	if have:
		for key: String in DEFAULTS:
			var v: Variant = cfg.get_value("settings", key, DEFAULTS[key])
			var want := typeof(DEFAULTS[key])
			if typeof(v) == want or (want in [TYPE_INT, TYPE_FLOAT] and typeof(v) in [TYPE_INT, TYPE_FLOAT]):
				values[key] = type_convert(v, want)
		if cfg.has_section("controls"):
			for key in cfg.get_section_keys("controls"):
				var list: Variant = cfg.get_value("controls", key)
				if list is Array:
					binds[key] = list
	if not have or not cfg.has_section_key("settings", "quality"):
		# First start, or the first start of this version.
		_guess_quality()
		if have:
			values.host_team_size = DEFAULTS.host_team_size
			values.host_score = DEFAULTS.host_score
			values.host_minutes = DEFAULTS.host_minutes
			# The old version filled in the computer's login name. Strangers can meet you now,
			# so that is no longer done for you.
			if values.player_name in [OS.get_environment("USERNAME").left(18), OS.get_environment("USER").left(18)]:
				values.player_name = ""
	if have and int(cfg.get_value("settings", "rules", 0)) < RULES:
		values.host_score = DEFAULTS.host_score
		if int(values.host_bot_fill) == 4:
			values.host_bot_fill = DEFAULTS.host_bot_fill # the old usual number
		if cfg.get_value("settings", "host_bots", true) == false:
			values.host_bot_fill = 0
	if have and not cfg.has_section_key("settings", "sync") and cfg.get_value("settings", "vsync", false) == true:
		values.sync = Sync.WAIT # the old switch was on
	values.sync = clampi(int(values.sync), 0, 2)
	if have and not cfg.has_section_key("settings", "name_size"):
		# Names used to be two and a half times as big. A size somebody picked stays the same.
		var old := float(cfg.get_value("settings", "tag_size", 1.0))
		if not is_equal_approx(old, 1.0):
			values.name_size = clampf(snappedf(old / 0.4, 0.1), 0.5, 2.5)
	values.rules = RULES
	if values.news_seen == "":
		# Somebody new has nothing to catch up on.
		values.news_seen = News.BEFORE if have else str(ProjectSettings.get_setting("application/config/version"))
	if values.player_name == "":
		values.player_name = "Player"
	if int(values.look) >= GameConst.LOOKS: # up to 0.9.94 there were older faces too
		values.look = int(values.look) % GameConst.LOOKS
	if int(values.look) < 0:
		values.look = randi() % GameConst.LOOKS
	# Everybody has a shirt number. In older versions you could go without, and then the saved
	# one was the same for everyone.
	if int(values.number) < 0 or int(values.number) > 99 or cfg.get_value("settings", "number_on", true) == false:
		values.number = randi_range(1, 99)
		save_file()


## Laptops and handhelds without a separate graphics card start on medium. The picture
## always starts at the screen's full resolution.
func _guess_quality() -> void:
	var type := RenderingServer.get_video_adapter_type()
	# OpenGL doesn't tell what kind of card it is.
	var card := RenderingServer.get_video_adapter_name().to_lower()
	var intel := Graphics.in_opengl() and "intel" in card and "arc" not in card
	if type == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU or type == RenderingDevice.DEVICE_TYPE_CPU or intel:
		values.quality = 1
		values.shadows = 1
		values.antialiasing = 1


func save_file() -> void:
	var cfg := ConfigFile.new()
	for key: String in values:
		cfg.set_value("settings", key, values[key])
	for key: String in binds:
		cfg.set_value("controls", key, binds[key])
	DirAccess.make_dir_recursive_absolute(FILE.get_base_dir())
	cfg.save(FILE)


func put(key: String, value: Variant) -> void:
	values[key] = value


func num(key: String) -> float:
	return float(values.get(key, 0.0))


func flag(key: String) -> bool:
	return bool(values.get(key, false))


func text(key: String) -> String:
	return String(values.get(key, ""))


## The maps that are left on. The setting has the ones that are off, so a new map is on for everybody.
func maps_on(key: String) -> Array[MapList.Entry]:
	var off := text(key).split(",", false)
	var on: Array[MapList.Entry] = MapList.all().filter(func(e: MapList.Entry) -> bool: return e.id not in off)
	return on if not on.is_empty() else MapList.all()


## How big the window really is, in pixels.
func window_size() -> Vector2i:
	return DisplayServer.window_get_size() if DisplayServer.get_name() != "headless" else Vector2i(1920, 1080)


## How much smaller than the window the 3D picture is drawn, 1 = not at all.
func picture_scale() -> float:
	var lines := num("resolution")
	return 1.0 if lines <= 0.0 else clampf(lines / maxf(window_size().y, 1.0), 0.25, 1.0)


## The size the 3D picture is really drawn at.
func picture_size() -> Vector2i:
	return Vector2i((Vector2(window_size()) * picture_scale()).round())


## Makes window, graphics and sound match the settings.
func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(num("volume"), 0.0001)))
	AudioServer.set_bus_mute(0, num("volume") <= 0.001)
	if DisplayServer.get_name() == "headless":
		changed.emit()
		return
	var full := num("window_mode") > 0.0
	var now := DisplayServer.window_get_mode()
	if full != (now == DisplayServer.WINDOW_MODE_FULLSCREEN or now == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_MAXIMIZED)
	_apply_sync()
	Engine.max_fps = int(num("fps_limit"))
	var vp := get_tree().root
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X][clampi(int(num("antialiasing")), 0, 3)]
	vp.content_scale_factor = clampf(num("ui_scale"), 0.7, 1.5)
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][clampi(int(num("shadows")), 0, 2)], true)
	var quality := clampi(int(num("quality")), 0, 2)
	vp.mesh_lod_threshold = [5.0, 2.0, 1.0][quality]
	vp.anisotropic_filtering_level = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X][quality]
	fit_picture()
	if not vp.size_changed.is_connected(fit_picture):
		vp.size_changed.connect(fit_picture)
	changed.emit()


## "No tearing" always shows the newest finished picture and never holds the game up, so there's
## no limit on the frame rate. Not every graphics driver has it. Where it's missing the engine
## would quietly turn on V-Sync instead, so check, and rather leave it off.
func _apply_sync() -> void:
	var want := int(num("sync"))
	if want == Sync.NO_TEARING and RenderingServer.get_current_rendering_method() == "gl_compatibility":
		no_tearing_works = false
	if want == Sync.NO_TEARING and not no_tearing_works:
		want = Sync.OFF
	if want == _sync_set:
		return
	_sync_set = want
	DisplayServer.window_set_vsync_mode([DisplayServer.VSYNC_DISABLED, DisplayServer.VSYNC_MAILBOX, DisplayServer.VSYNC_ENABLED][want])
	if want != Sync.NO_TEARING:
		return
	for i in 6:
		await get_tree().process_frame
	if _sync_set == Sync.NO_TEARING and DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_MAILBOX:
		no_tearing_works = false
		_apply_sync()
	sync_checked.emit()


## The window can change size at any time, so work out the picture's scale again.
func fit_picture() -> void:
	get_tree().root.scaling_3d_scale = picture_scale()
