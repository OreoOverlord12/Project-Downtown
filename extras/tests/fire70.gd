extends Node
# the burning floor by itself, at a few moments: --out=/tmp/fire70.png
func _ready() -> void: go.call_deferred()
func go() -> void:
	RenderingServer.render_loop_enabled = false; get_tree().root.size = Vector2i(800, 450); get_tree().root.msaa_3d = Viewport.MSAA_2X
	var map: GameMap = load("res://maps/city.tscn").instantiate(); get_tree().root.add_child(map); map.load_look(); map.match_brightness()
	for q in map.find_children("*", "MeshInstance3D", true, false): if q.get_parent() is MapLook and not String(q.name) in ["road0", "street0", "diner", "road1"]: q.visible = false
	var fx := Effects.new(); get_tree().root.add_child(fx); var fv := FireViews.new(); get_tree().root.add_child(fv); fv.setup(fx)
	var b := Wire.message(Protocol.S.FIRE); b.put_u16(5); b.put_u8(1); b.put_u8(0); b.put_u32(1000); b.put_u32(1360); Wire.put_vec3(b, Vector3(3, 0.0, -1.2)); var spots := []
	for x in range(-4, 5): for z in range(-4, 5):
		var at := Vector3(x + z * 0.5, 0, z * 0.866) * 0.9; if at.length() < 3.35: spots.append(at)
	b.put_u8(spots.size()); for at: Vector3 in spots: b.put_8(roundi(at.x * 20)); b.put_8(0); b.put_8(roundi(at.z * 20))
	b.seek(1); fv.on_fire(b); print("views ", fv._views.size(), " spots ", spots.size())
	var cam := Camera3D.new(); get_tree().root.add_child(cam); cam.make_current(); cam.fov = 60; cam.look_at_from_position(Vector3(3, 1.62, 6.5), Vector3(3, 0.6, -1.2)); var frames: Array[Image] = []
	var k := 0
	for view: float in [1012.0, 1100.0, 1130.0, 1160.0]:
		fv.update(0.02, view); k += 1; if k == 3: cam.look_at_from_position(Vector3(3, 1.62, 1.6), Vector3(3, 0.7, -2.2))
		for i in 3: await get_tree().process_frame
		RenderingServer.render_loop_enabled = true; for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw; frames.append(get_tree().root.get_texture().get_image()); RenderingServer.render_loop_enabled = false
	var sheet := Image.create(1600, 900, false, frames[0].get_format()); for i in 4: sheet.blit_rect(frames[i], Rect2i(0, 0, 800, 450), Vector2i(i % 2 * 800, i / 2 * 450))
	sheet.save_png("/tmp/fire70.png"); get_tree().quit()
