extends SceneTree
# Up to 0.7.1 Carl's SMG was his main gun and the launcher his second one. Pages from then have to land on the right guns.
func _init() -> void:
	var fails := 0
	for v: String in ["0.7.1", "0.7.2"]:
		var old := v == "0.7.1"; var K := Protocol.Kill; var H := Protocol.HOW_PISTOL; var deaths := []; var names := ["Jim", "Bob", "Tucker", "James", "Carl"]
		for q: Array in [[K.LAUNCHER, H if old else 0], [K.LAUNCHER, H if old else 0], [K.GUN if old else K.PISTOL, 0 if old else H], [K.FIRE, 0]]: deaths.append([100, 0, 4, 1, 0, q[0], q[1], 0, 0, 0, 100, 0, 0])
		deaths.append([100, 1, 0, 0, 4, K.PISTOL, H, 0, 0, 0, 100, 0, 0]) # Jim's pistol stays a pistol
		var p := LogPage.from({"format": MatchLog.FORMAT, "match": "x", "when": 1, "game": v, "map": "m", "classes": names, "players": [["a", 0, 0], ["b", 1, 0]], "lives": [[0, 4, 0, 6000, 1, 1, 0], [1, 0, 0, 6000, 1, 1, 0]], "deaths": deaths, "specials": []})
		var s := LogStats.new(PackedStringArray(names)); s.add(p); var all: Array[LogStats.Player] = []; all.assign(s.people.values())
		var kills := func(c: int, g: int) -> int: return LogStats._sum(s.gun(all, c, g).kills, LogStats.Against.EVERYONE)
		var got := [kills.call(4, 0), kills.call(4, LogStats.GUNS), kills.call(0, LogStats.GUNS)]; print(v, " launcher, old SMG, Jim's pistol: ", got); fails += int(got != [2, 1, 1])
	print("failed: ", fails); quit(fails)
