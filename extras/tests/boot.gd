extends SceneTree
func _initialize() -> void:
	go.call_deferred()
func go() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--node="):
			var n: Node = (load(a.trim_prefix("--node=")) as GDScript).new()
			n.name = "Test"
			get_root().add_child(n)
