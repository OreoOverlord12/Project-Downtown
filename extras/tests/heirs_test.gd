extends Node
# Who becomes the next host? godot --headless --path . --script extras/tests/boot.gd -- --node=res://extras/tests/heirs_test.gd
var bad := 0
func check(what: String, is_so: bool, more := "") -> void:
	if not is_so: bad += 1
	print("%s %s %s" % ["ok " if is_so else "BAD", what, more])
# "people" has [ping to the host, strict, speed, cores]; "lines" has "a-b" -> [ping, loss]
func make(people: Dictionary, lines: Dictionary) -> Heirs:
	var h := Heirs.new()
	for id: int in people:
		var i := h.info(id); i.at -= 60000; i.card.seen = "5.5.%d.2:4000" % id; i.card.varies = people[id][1]; i.card.strict = people[id][1]
		i.speed = people[id][2]; i.cores = people[id][3]
	for k: String in lines:
		var a := int(k.get_slice("-", 0)); var b := int(k.get_slice("-", 1))
		h.info(a).links[b] = lines[k]; h.info(b).links[a] = lines[k]
	return h
func pings(people: Dictionary) -> Dictionary[int, float]:
	var p: Dictionary[int, float] = {}
	for id: int in people: p[id] = people[id][0]
	return p
func _ready() -> void:
	var ok := [30.0, false, 1.5, 8]
	var p := {1: ok, 2: ok, 3: ok}
	var h := make(p, {"1-2": [40.0, 0.0], "1-3": [150.0, 0.0], "2-3": [60.0, 0.0]}); h.work_out(pings(p))
	check("lowest average ping", h.order == [2, 1, 3] or h.order == [2, 3, 1], str(h.order, h.why))
	h = make(p, {"1-2": [40.0, 6.0], "1-3": [50.0, 0.0], "2-3": [45.0, 6.0]}); h.work_out(pings(p))
	check("lost packets count more than a few ms", h.order[0] != 2, str(h.order, h.why))
	h = make(p, {"1-2": [20.0, 0.0], "1-3": [300.0, 0.0], "2-3": [170.0, 0.0]}); h.work_out(pings(p))
	check("not great for one and terrible for another", h.order[0] == 2, str(h.order, h.why))
	var s := {1: [30.0, true, 1.5, 8], 2: [30.0, true, 1.5, 8], 3: ok}
	h = make(s, {"1-2": [-1.0, 0.0], "1-3": [30.0, 0.0], "2-3": [90.0, 0.0]}); h.work_out(pings(s))
	check("somebody who everybody can reach", h.order[0] == 3, str(h.order, h.why))
	var w := {1: [30.0, false, 9.0, 8], 2: ok, 3: ok}
	h = make(w, {"1-2": [20.0, 0.0], "1-3": [20.0, 0.0], "2-3": [120.0, 0.0]}); h.work_out(pings(w))
	check("no slow PC", h.order[0] != 1, str(h.order, h.why))
	w[1] = [30.0, false, 1.5, 2]
	h = make(w, {"1-2": [20.0, 0.0], "1-3": [20.0, 0.0], "2-3": [120.0, 0.0]}); h.work_out(pings(w))
	check("no PC with two cores", h.order[0] != 1, str(h.order, h.why))
	w[1] = [5.0, false, 0.0, 8]
	h = make(w, {"1-2": [10.0, 0.0], "1-3": [10.0, 0.0], "2-3": [120.0, 0.0]}); h.work_out(pings(w))
	check("nobody we know nothing about", h.order[0] != 1, str(h.order, h.why))
	h = make(p, {"1-2": [50.0, 0.0], "1-3": [50.0, 0.0], "2-3": [60.0, 0.0]}); h.work_out(pings(p))
	var first: int = h.order[0]
	for k in [[50.0, 55.0, 48.0], [57.0, 50.0, 50.0], [52.0, 58.0, 49.0]]:
		h.info(1).links = {2: [k[0], 0.0], 3: [k[1], 0.0]}; h.info(2).links = {1: [k[0], 0.0], 3: [k[2], 0.0]}; h.info(3).links = {1: [k[1], 0.0], 2: [k[2], 0.0]}
		h.work_out(pings(p))
	check("no changing of minds over a few ms", h.order[0] == first, str(h.order, h.why))
	h.info(first).can_host = false; h.work_out(pings(p)); check("not somebody who can't", h.order[0] != first and h.order.size() == 3, str(h.order))
	h.forget(h.order[0]); check("forgets people", h.order.size() == 2)
	# Always the same answer everywhere, whatever the order of joining
	var q := {5: ok, 2: ok, 9: ok}; var r := {9: ok, 5: ok, 2: ok}; var l := {"2-5": [50.0, 0.0], "2-9": [50.0, 0.0], "5-9": [50.0, 0.0]}
	h = make(q, l); h.work_out(pings(q)); var g := make(r, l); g.work_out(pings(r)); check("equal people: the lowest number", h.order == g.order and h.order[0] == 2, str(h.order, g.order))
	print("heirs test: %d bad" % bad); get_tree().quit(bad)
