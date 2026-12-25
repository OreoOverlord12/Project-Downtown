extends Node
var main: Node
func shot(n: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/%s.png" % n)
	print("shot ", n, " at ", Time.get_ticks_msec())
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	main = load("res://main.tscn").instantiate()
	add_child(main)
	print("menu ready after ", Time.get_ticks_msec(), " ms")
	await wait(0.5); await shot("menu")
	main.stage.map.visible = false
	main.menu.show_host(); await wait(0.3); await shot("host")
	main.menu.show_join(); await wait(0.6); await shot("join")
	main.menu.show_settings(); await wait(0.3); await shot("set0")
	var page: SettingsPage = main.menu._holder.get_child(0)
	page._show_tab(1); await wait(0.3); await shot("set1")
	(page._holder.get_child(0) as ScrollContainer).scroll_vertical = 500; await wait(0.2); await shot("set1b")
	page._show_tab(2); await wait(0.2); (page._holder.get_child(0) as ScrollContainer).scroll_vertical = 420; await wait(0.3); await shot("set2")
	page._show_tab(3); await wait(0.3); await shot("set3")
	print("done"); get_tree().quit()
