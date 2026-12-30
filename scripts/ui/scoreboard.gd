class_name Scoreboard
extends CenterContainer
## Hold Tab (or Back on a controller). After the match it stays, with what the match paid.

var client: GameClient
var _panel := PanelContainer.new()
var _body: HBoxContainer
var _title: Label
var _result: Label ## who won, once the match is over
var _next: Label
var _pay := Kit.column(0) ## what we earned
var _paid_for: Progress.Report
var _vote := MapVote.new() ## on the next map


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var col := Kit.column(12)
	_result = Kit.label("", 46, Color.WHITE, Kit.bold)
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_result)
	_next = Kit.label("", 23, Kit.TEXT, Kit.semi)
	_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_next)
	_vote.client = client
	col.add_child(_vote)
	_pay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pay.visible = false
	col.add_child(_pay)
	_title = Kit.label("", 24, Kit.DIM, Kit.semi)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_title)
	_body = HBoxContainer.new()
	_body.add_theme_constant_override("separation", 28)
	col.add_child(_body)
	_panel.add_child(col)
	Kit.keep_inside(self, _panel)
	client.roster_changed.connect(func() -> void:
		if visible:
			refresh())


## Once the match is over: who won, and when it goes on.
func show_result(winner: int, seconds: int) -> void:
	_result.visible = client.phase == Protocol.Phase.ENDED
	_next.visible = _result.visible
	_title.visible = not _result.visible
	if _result.visible:
		_result.text = ("Your team wins" if winner == client.my_team() else "The other team wins") if winner >= 0 else "It's a tie"
		_result.add_theme_color_override("font_color", GameConst.team_color(winner).lightened(0.25) if winner >= 0 else Color.WHITE)
		var what := "Vote for the next map" if client.can_vote() else "New match"
		_next.text = "%s%s" % [what, ": %d" % seconds if client.can_vote() else " in %d" % seconds] if seconds > 0 else ("New match soon")
	var report := client.tally.report if client.tally != null and _result.visible else null
	_pay.visible = report != null
	if report != _paid_for:
		_paid_for = report
		Kit.empty(_pay)
		if report != null:
			report.shown = true
			_pay.add_child(Earnings.create(report))


func refresh() -> void:
	for c in _body.get_children():
		c.free()
	_title.text = client.server_name
	# Your own team is always on the left.
	_body.add_child(_team(GameConst.on_screen(GameConst.TEAM_BLUE)))
	_body.add_child(_team(GameConst.on_screen(GameConst.TEAM_RED)))


func _team(team: int) -> Control:
	var list: Array = client.roster.values().filter(func(e: GameClient.Entry) -> bool: return e.team == team)
	var many := maxi(list.size(), client.roster.size() - list.size()) > 12 # both sides look the same
	var col := Kit.column(4 if not many else 1)
	col.custom_minimum_size.x = 520
	var color := GameConst.team_color(team).lightened(0.25)
	# Names on the outside, scores next to each other in the middle.
	var head := [Kit.label("Blue" if team == GameConst.my_side else "Red", 34, color, Kit.bold), Kit.spacer(), Kit.label(str(client.scores[team]), 44, color, Kit.bold)]
	if team != GameConst.my_side:
		head.reverse()
	col.add_child(Kit.line_of(head))
	# You can see what your own team plays. The other team keeps that to themselves.
	var ours := team == client.my_team()
	col.add_child(_row(["Player", "Class" if ours else "", "Kills", "Assists", "Deaths", "Damage", "Ping"], Kit.DIM, 17, false, Kit.medium))
	list.sort_custom(func(a: GameClient.Entry, b: GameClient.Entry) -> bool: return a.kills > b.kills or (a.kills == b.kills and a.deaths < b.deaths))
	for e: GameClient.Entry in list:
		var ping := "-" if e.is_bot else (str(roundi(client.ping_ms)) if e.id == client.my_id else str(e.ping))
		var plays := client.defs[e.class_index].display_name if ours else ""
		if not e.deployed:
			plays = "choosing"
		col.add_child(_row([e.name, plays, str(e.kills), str(e.assists), str(e.deaths), str(e.damage), ping], Kit.TEXT if e.alive else Color(Kit.DIM, 0.75), 20 if not many else 18, e.id == client.my_id, Kit.semi, many, client.is_mate(e)))
	return col


func _row(cells: Array, color: Color, size: int, me: bool, font: Font, tight := false, mate := false) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(Color(Kit.ACCENT, 0.20) if me else Color(0, 0, 0, 0), 4, 8, 3 if not tight else 1))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var widths := [0, 72, 40, 52, 52, 62, 40]
	for i in cells.size():
		var l := Kit.label(cells[i], size, color if not mate or i > 0 else Color(Kit.GOOD, color.a), font)
		if i == 0:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.clip_text = true
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		else:
			l.custom_minimum_size.x = widths[i]
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if i > 1 else HORIZONTAL_ALIGNMENT_LEFT
		h.add_child(l)
	p.add_child(h)
	return p
