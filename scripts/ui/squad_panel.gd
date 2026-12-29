class_name SquadPanel
extends VBoxContainer
## What's in the Squad window: making one, joining one, and who is in it.

signal join_them ## the leader is in a match already

var squad: Squad
var _shown := ""
var _problem := ""


static func create(p_squad: Squad) -> SquadPanel:
	var p := SquadPanel.new()
	p.squad = p_squad
	p.add_theme_constant_override("separation", 10)
	return p


func _ready() -> void:
	squad.changed.connect(_draw_again)
	squad.ended.connect(func(why: String) -> void:
		_problem = why
		_shown = ""
		_draw_again())
	_draw_again()


func _draw_again() -> void:
	var now := str([squad.state, squad.code, squad.connected(), squad.i_lead(), squad.match_to_join() != null,
			squad.members().map(func(m: Squad.Member) -> Array: return [m.id, m.name, m.turn, m.doing, m.map])])
	if now == _shown:
		return
	_shown = now
	Kit.empty(self)
	match squad.state:
		Squad.State.NONE: _draw_none()
		Squad.State.JOINING:
			_problem = ""
			add_child(Kit.note("Looking for the squad...", Kit.TEXT, 21))
			var stop := Kit.button("Cancel", squad.leave)
			stop.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			add_child(stop)
		Squad.State.IN: _draw_in()


func _draw_none() -> void:
	add_child(Kit.note("Same match, same team, up to %d players." % GameConst.SQUAD_SIZE))
	if _problem != "":
		add_child(Kit.note(_problem, Kit.BAD, 21))
	var make := Kit.button("Make a squad", func() -> void:
		_problem = ""
		squad.make(), true)
	make.set_meta("first", true)
	add_child(make)
	add_child(Kit.spacer(2))
	add_child(Kit.label("Or enter a friend's squad code", 21, Kit.DIM, Kit.semi))
	var field := Kit.text_field("", "Like K7PQ4X", func(_s: String) -> void: pass, 190)
	field.max_length = Squad.LENGTH
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.set_meta("keys", "code")
	field.set_meta("title", "Squad code")
	var go := func(_s := "") -> void:
		var text := field.text.strip_edges().to_upper()
		if text == "":
			field.grab_focus()
		elif not Squad.is_code(text):
			_problem = "That's a game code. It goes under \"Join a friend\"." if OpenListing.is_code(text) else "A squad code has %d letters and numbers." % Squad.LENGTH
			_shown = ""
			_draw_again()
		else:
			_problem = ""
			squad.enter(text)
	field.text_submitted.connect(go)
	var paste := Kit.button("Paste", func() -> void: field.text = _code_in(DisplayServer.clipboard_get().left(400)))
	add_child(Kit.line_of([field, paste, Kit.button("Join", go)], 8))


func _draw_in() -> void:
	_problem = ""
	var big := Kit.label(squad.code, 40, Kit.ACCENT, Kit.bold)
	var copy := Kit.copy_button("Copy", func() -> String: return squad.code)
	add_child(Kit.line_of([big, Kit.spacer(), copy], 16))
	add_child(Kit.note("Friends enter this code under Squad."))
	add_child(people(squad, 21))
	if not squad.connected():
		add_child(Kit.note("Connecting...", Kit.ACCENT))
	elif squad.match_to_join() != null:
		var them := Kit.button("Join their match", func() -> void: join_them.emit(), true)
		add_child(them)
	elif squad.i_lead():
		add_child(Kit.note("You lead. When you start a match, everybody comes along." if squad.has_company() else "When you start a match, your friends come along."))
	else:
		add_child(Kit.note("The leader starts the match. You come along automatically."))
	var out := Kit.button("Leave the squad", squad.leave)
	out.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(out)


## People also copy the whole message that the code came in.
static func _code_in(text: String) -> String:
	for word in text.replace("\n", " ").replace(":", " ").replace(".", " ").replace("\"", " ").split(" ", false):
		if Squad.is_code(word) and word == word.to_upper():
			return word
	return text.strip_edges().left(Squad.LENGTH).to_upper()


## Who is in it and what they're doing, one line each.
static func people(p_squad: Squad, size: int) -> Control:
	var col := Kit.column(4)
	var lead := p_squad.leader()
	for m in p_squad.members():
		var what := "Leader" if m == lead else ""
		match m.doing:
			Squad.Doing.SEARCHING: what = "Joining a match"
			Squad.Doing.PLAYING: what = "Playing%s" % (" on " + MapList.of(m.map).title if m.map != "" else "")
		var name := Kit.label(m.name, size, Kit.GOOD if m.doing != Squad.Doing.PLAYING else Kit.TEXT, Kit.semi)
		name.clip_text = true
		name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(Kit.line_of([name, Kit.label(what, size - 3, Kit.DIM)], 14))
	return col
