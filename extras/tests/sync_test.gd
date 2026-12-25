extends Node
# Does "no tearing" really get set, and is the frame rate free?
func _ready() -> void:
	for want in [1, 0, 2, 1]:
		Settings.values["sync"] = want; Settings.apply(); await get_tree().create_timer(1.0).timeout
		print("sync ", want, " -> mode ", DisplayServer.window_get_vsync_mode(), " works ", Settings.no_tearing_works, " renderer ", RenderingServer.get_current_rendering_method(), " fps ", Engine.get_frames_per_second(), " limit ", Engine.max_fps)
	get_tree().quit()
