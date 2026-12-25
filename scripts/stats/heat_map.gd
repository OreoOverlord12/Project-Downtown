class_name HeatMap
extends RefCounted
## Counts what happened where on a map, floor by floor, in squares of half a meter. Feed it pages
## one by one, then ask for a picture of any class and floor.

enum Show { TIME, PATHS, KILLS, DEATHS }

var plan: MapPlan
var columns := 0
var rows := 0
var classes := 0
var _grids: Array[PackedFloat32Array] = [] ## by what, class and floor
var _left := 0
var _top := 0


func _init(p_plan: MapPlan, class_count: int) -> void:
	plan = p_plan
	classes = class_count
	columns = roundi(plan.area.size.x / MatchLog.CELL)
	rows = roundi(plan.area.size.y / MatchLog.CELL)
	_left = roundi(plan.area.position.x / MatchLog.CELL)
	_top = roundi(plan.area.position.y / MatchLog.CELL)
	for i in Show.size() * classes * floors():
		var g := PackedFloat32Array()
		g.resize(columns * rows)
		_grids.append(g)


func floors() -> int:
	return plan.floor_heights.size()


func _index(what: int, cls: int, level: int) -> int:
	return (what * classes + cls) * floors() + level


## Adds one match. "code" limits it to one player; "ours" says which of our classes the page's
## classes are.
func add(page: LogPage, stats: LogStats, who: LogStats.Who, code: String, against: LogStats.Against) -> void:
	var ours := stats.class_map(page)
	_add_deaths(page, ours, who, code, against)
	if not is_equal_approx(page.cell, MatchLog.CELL):
		return
	var raw := page.places()
	var size := raw.size()
	var at := 0
	while at + 3 <= size:
		var whose := raw[at]
		var cls := raw[at + 1]
		var n := raw[at + 2]
		at += 3
		if n < 0 or at + n * 3 > size:
			return
		var is_bot := whose == MatchLog.BOTS
		if is_bot == (who == LogStats.Who.BOTS) and (is_bot or (whose < page.codes.size() and (code == "" or page.codes[whose] == code))) \
				and cls >= 0 and cls < ours.size() and ours[cls] >= 0:
			_add_group(raw, at, n, ours[cls])
		at += n * 3


func _add_group(raw: PackedInt32Array, at: int, n: int, cls: int) -> void:
	var levels := floors()
	var time: Array[PackedFloat32Array] = []
	var paths: Array[PackedFloat32Array] = []
	for f in levels:
		# Take them out while they're being filled, so that they aren't copied every time.
		time.append(_take(_index(Show.TIME, cls, f)))
		paths.append(_take(_index(Show.PATHS, cls, f)))
	var s := 0
	var left := _left + 2048
	var top := _top + 2048
	for i in n:
		s += raw[at + i]
		var x := (s & 4095) - left
		var y := ((s >> 12) & 4095) - top
		var f := s >> 24
		if x >= 0 and y >= 0 and x < columns and y < rows and f < levels:
			var k := y * columns + x
			time[f][k] += raw[at + n + i] * GameConst.DT
			paths[f][k] += raw[at + n * 2 + i]
	for f in levels:
		_grids[_index(Show.TIME, cls, f)] = time[f]
		_grids[_index(Show.PATHS, cls, f)] = paths[f]


func _take(i: int) -> PackedFloat32Array:
	var g := _grids[i]
	_grids[i] = PackedFloat32Array()
	return g


func _add_deaths(page: LogPage, ours: PackedInt32Array, who: LogStats.Who, code: String, against: LogStats.Against) -> void:
	var d := page.deaths
	for i in range(0, d.size(), LogPage.DEATH):
		var killer := d[i + 1]
		var victim := d[i + 3]
		if victim < 0 or victim >= page.codes.size():
			continue
		if _wanted(page, victim, who, code) and (killer < 0 or _opponent(page, killer, against)) and d[i + 4] >= 0 and d[i + 4] < ours.size() and ours[d[i + 4]] >= 0:
			_mark(Show.DEATHS, ours[d[i + 4]], Vector3(d[i + 10], d[i + 11], d[i + 12]) * 0.1)
		if killer >= 0 and killer < page.codes.size() and _wanted(page, killer, who, code) and _opponent(page, victim, against) \
				and (LogStats.by_gun(d[i + 5], d[i + 6]) or d[i + 5] == Protocol.Kill.CHARGE) and d[i + 2] >= 0 and d[i + 2] < ours.size() and ours[d[i + 2]] >= 0:
			_mark(Show.KILLS, ours[d[i + 2]], Vector3(d[i + 7], d[i + 8], d[i + 9]) * 0.1)


static func _wanted(page: LogPage, i: int, who: LogStats.Who, code: String) -> bool:
	return page.codes[i] == "" if who == LogStats.Who.BOTS else (page.codes[i] != "" and (code == "" or page.codes[i] == code))


static func _opponent(page: LogPage, i: int, against: LogStats.Against) -> bool:
	return against == LogStats.Against.EVERYONE or (page.codes[i] == "") == (against == LogStats.Against.BOTS)


func _mark(what: Show, cls: int, at: Vector3) -> void:
	var x := floori(at.x / MatchLog.CELL) - _left
	var y := floori(at.z / MatchLog.CELL) - _top
	if x >= 0 and y >= 0 and x < columns and y < rows:
		_grids[_index(what, cls, plan.floor_at(at.y))][y * columns + x] += 1.0


# --- Answers --------------------------------------------------------------------------------


## The counts of one floor. "cls" -1 adds all classes together.
func grid(what: Show, cls: int, level: int) -> PackedFloat32Array:
	if cls >= 0:
		return _grids[_index(what, cls, level)]
	var out := PackedFloat32Array()
	out.resize(columns * rows)
	for c in classes:
		var g := _grids[_index(what, c, level)]
		for i in g.size():
			if g[i] > 0.0:
				out[i] += g[i]
	return out


## Everything on one floor, added up.
func sum(what: Show, cls: int, level: int) -> float:
	var out := 0.0
	for c in classes:
		if cls < 0 or cls == c:
			for v in _grids[_index(what, c, level)]:
				out += v
	return out


## How much of it is within "reach" meters of a spot.
func around(g: PackedFloat32Array, x: float, z: float, reach: float) -> float:
	var out := 0.0
	var cx := x / MatchLog.CELL - _left
	var cy := z / MatchLog.CELL - _top
	var r := reach / MatchLog.CELL
	for y in range(maxi(0, floori(cy - r)), mini(rows, ceili(cy + r))):
		for x2 in range(maxi(0, floori(cx - r)), mini(columns, ceili(cx + r))):
			if Vector2(x2 + 0.5 - cx, y + 0.5 - cy).length() <= r:
				out += g[y * columns + x2]
	return out


## A picture of the counts for the screen: softened, then from 0 (nothing) to 1 (the busiest).
func image(g: PackedFloat32Array, soft: float) -> Image:
	var blurred := _blur(g, soft / MatchLog.CELL)
	# One corner where everybody waits would make everything else look empty, so the scale ends a
	# little below the very highest.
	var used := PackedFloat32Array()
	for v in blurred:
		if v > 0.0001:
			used.append(v)
	used.sort()
	var top := maxf(used[int((used.size() - 1) * 0.995)], 0.0001) if not used.is_empty() else 1.0
	var bytes := PackedByteArray()
	bytes.resize(columns * rows)
	for i in blurred.size():
		if blurred[i] > 0.0:
			bytes[i] = roundi(sqrt(minf(blurred[i] / top, 1.0)) * 255.0)
	return Image.create_from_data(columns, rows, false, Image.FORMAT_R8, bytes)


func _blur(g: PackedFloat32Array, size: float) -> PackedFloat32Array:
	var r := ceili(size * 2.5)
	var weights := PackedFloat32Array()
	var whole := 0.0
	for i in range(-r, r + 1):
		weights.append(exp(-0.5 * i * i / (size * size)))
		whole += weights[-1]
	for i in weights.size():
		weights[i] /= whole
	# Spread every used square instead of collecting for every square: most of the map is empty.
	var across := PackedFloat32Array()
	across.resize(columns * rows)
	for y in rows:
		var line := y * columns
		for x in columns:
			var v := g[line + x]
			if v > 0.0:
				for k in range(maxi(-r, -x), mini(r, columns - 1 - x) + 1):
					across[line + x + k] += v * weights[k + r]
	var out := PackedFloat32Array()
	out.resize(columns * rows)
	for y in rows:
		var line := y * columns
		for x in columns:
			var v := across[line + x]
			if v > 0.0:
				for k in range(maxi(-r, -y), mini(r, rows - 1 - y) + 1):
					out[line + x + k * columns] += v * weights[k + r]
	return out
