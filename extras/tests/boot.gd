extends SceneTree
# Starts a test that needs the game's autoloads: --script res://extras/tests/boot.gd -- --node=res://extras/tests/t_net70.gd
# Everything is unlocked for it (in the folder for tests, see progress_lab.gd). With --new=1 it starts as a new player.
func _initialize() -> void:
	go.call_deferred()
func go() -> void:
	if not "--new=1" in OS.get_cmdline_user_args() and ResourceLoader.exists("res://extras/tests/progress_lab.gd"):
		load("res://extras/tests/progress_lab.gd").everything()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--node="):
			var script := load(a.trim_prefix("--node=")) as GDScript
			if script == null or not script.can_instantiate():
				print("can't start ", a)
				quit(1)
				return
			var n: Node = script.new()
			n.name = "Test"
			get_root().add_child(n)
