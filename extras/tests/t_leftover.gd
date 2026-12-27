extends Node
# Everything breakable is broken in a random order and then put back, as for a new match: the city has to look exactly like before,
# down to every corner and every spot of light. Needs a (pretend) screen: xvfb-run godot --path . --script res://extras/tests/boot.gd -- --node=t_leftover
var good := 0; var bad := 0
func check(what: String, ok: bool) -> void:
	if ok: good += 1
	else: bad += 1; print("FAILED: ", what)
func looks(pv: PropViews) -> Dictionary:
	var out := {}
	for list: Array in pv._meshes + pv._bare_meshes.map(func(l: Array) -> Array: return l.map(func(m: Array) -> RID: return m[0])):
		for rid: RID in list:
			for s in RenderingServer.mesh_get_surface_count(rid):
				var key := "%d/%d" % [rid.get_id(), s]
				if out.has(key): continue
				var d := RenderingServer.mesh_get_surface(rid, s); out[key] = [hash(d.vertex_data), hash(d.attribute_data)]
	return out
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var map: GameMap = load("res://maps/city.tscn").instantiate(); add_child(map); map.load_look(); var w := SimWorld.new(); w.setup(map.get_world_3d()); map.add_doors(w); map.add_windows(w); map.add_props(w)
	var fx := Effects.new(); add_child(fx); var pv := PropViews.new(); add_child(pv); pv.setup(map, w, fx); pv._wait_for_plans()
	var before := looks(pv); var first := pv._gone.get_data(); check("nothing is gone at first", first.count(0) == first.size()); print(before.size(), " surfaces")
	var rng := RandomNumberGenerator.new()
	for round_ in 3:
		rng.seed = round_ + 1; var ids := range(1, w.props.size() + 1); for i in range(ids.size() - 1, 0, -1): var j := rng.randi_range(0, i); var q: int = ids[i]; ids[i] = ids[j]; ids[j] = q
		for id: int in ids: w.set_prop(w.get_prop(id), true); pv._shape(id - 1, rng.randi_range(1, 2), Vector3.FORWARD); pv._shape(id - 1, 3, Vector3.FORWARD)
		var lit := 0; for i in pv._pieces.things.size() / 4: for c in range(pv._bare.first_lamp_cell[i], pv._bare.first_lamp_cell[i + 1]): var cell := pv._bare.lamp_cells[c]; if pv._gone.get_pixel(cell % pv._bare.cells_across, cell / pv._bare.cells_across).g < 0.9: lit += 1
		check("no lamp still shines", lit == 0); check("shadows are off", pv._gone.get_data().count(255) > 40000)
		var b := StreamPeerBuffer.new(); b.put_u16(0); b.seek(0); pv.on_all(b)
		check("round %d: every spot of light is back" % round_, pv._gone.get_data() == first)
		var now := looks(pv); var other := 0; for k: String in before: if before[k] != now[k]: other += 1; print("  other: ", k)
		check("round %d: every corner is back" % round_, other == 0)
	# what lay on a table that breaks: a black spot goes with it, a fire and pieces of other things end up on the floor
	fx.world = w; var t: SimWorld.Prop = w.props.filter(func(p: SimWorld.Prop) -> bool: return p.def.name == "steel_table" and p.bounds.end.y > 0.6)[0]; var top := t.middle; top.y = t.place.origin.y + t.bounds.end.y; var key := PropViews.mark_key(t.id)
	await get_tree().physics_frame; await get_tree().physics_frame; fx.explosion(top + Vector3(0, 0.1, 0), 4.0); check("a blast leaves its mark on the table", key in fx._mark_pane); fx.shell(top + Vector3(0, 0.3, 0), Vector3.ZERO, false); check("a casing falls on it", absf(fx._shells[-1].floor_y - top.y) < 0.05)
	var fires := FireViews.new(); add_child(fires); fires.setup(fx); var b2 := StreamPeerBuffer.new(); b2.put_u16(1); b2.put_u8(1); b2.put_u8(0); b2.put_u32(0); b2.put_u32(999); Wire.put_vec3(b2, top); b2.put_u8(2); for v: int in [0, 0, 0, 0, 0, 80]: b2.put_8(v)
	b2.seek(0); fires.on_fire(b2); pv.broke.connect(func(p: SimWorld.Prop) -> void: fires.let_go(p, w)); var far: Vector3 = fires._views[0].spots[1]
	var c := PropViews.Change.new(); c.id = t.id; c.stage = 3; c.dir = Vector3.RIGHT; w.set_prop(t, true); pv._change(c); var y := t.place.origin.y
	check("the mark is gone", key not in fx._mark_pane); check("the casing falls on", absf(fx._shells[-1].floor_y - y) < 0.05); check("the fire burns on the floor", absf(fires._views[0].spots[0].y - y) < 0.05 and fires._views[0].spots[1] == far and absf(fires._views[0].node.multimesh.get_instance_transform(0).origin.y + fires._views[0].middle.y - y) < 0.1)
	print(good, " checks, ", bad, " failed"); get_tree().quit(1 if bad > 0 else 0)
