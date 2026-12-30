class_name MapVote
extends VBoxContainer
## The vote on the next map, on the results screen: click a map, press its number, or pick it with a controller.

const WIDTH := 176.0

var client: GameClient
var _row := HBoxContainer.new()
var _cards: Array[MapCard] = []
var _ready_at := 0


func _init() -> void:
	add_theme_constant_override("separation", 6)
	_row.add_theme_constant_override("separation", 12)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_row)
	visible = false


func _ready() -> void:
	client.ballot_changed.connect(refresh)
	client.match_changed.connect(refresh) # the list comes a moment before the news that the match is over
	refresh()


func refresh() -> void:
	var list := client.ballot if client.phase == Protocol.Phase.ENDED else ([] as Array[GameClient.Choice])
	visible = list.size() > 1
	if not visible:
		_cards.clear()
		Kit.empty(_row)
		return
	if _cards.map(func(c: MapCard) -> MapList.Entry: return c.map) != list.map(func(c: GameClient.Choice) -> MapList.Entry: return c.map):
		_build(list)
	for i in list.size():
		var c := _cards[i]
		c.set_on(i == client.my_vote)
		c.set_mark(str(list[i].votes) if list[i].votes > 0 else "")
		c.set_note("1 vote" if list[i].votes == 1 else ("%d votes" % list[i].votes if list[i].votes > 0 else "No votes yet"))
		c.shut("" if list[i].fits else "%d players max" % list[i].seats)


func _build(list: Array[GameClient.Choice]) -> void:
	_cards.clear()
	Kit.empty(_row)
	_ready_at = Time.get_ticks_msec() + (1200 if InputSetup.using_pad else 500) # whoever is still shooting or jumping doesn't vote with that
	for i in list.size():
		var c := MapCard.create(list[i].map, WIDTH, false, true)
		c.pressed.connect(_pick.bind(i))
		var key := Kit.label(str(i + 1), 19, Kit.TEXT, Kit.semi)
		var sign := PanelContainer.new()
		sign.add_theme_stylebox_override("panel", Kit.box(Color(Kit.INK, 0.78), 5, 8, 0))
		sign.add_child(key)
		sign.position = Vector2(12, 12)
		sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(sign)
		_cards.append(c)
		_row.add_child(c)
	if InputSetup.using_pad:
		_cards[0].grab_focus.call_deferred()


func _pick(i: int) -> void:
	if Time.get_ticks_msec() < _ready_at or i >= client.ballot.size() or not client.ballot[i].fits:
		return
	if i != client.my_vote:
		Sfx.play("ui_click")
	client.vote(i)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or not is_visible_in_tree() or client.typing or not client.can_vote():
		return
	var i := key.physical_keycode - KEY_1
	if i >= 0 and i < _cards.size():
		get_viewport().set_input_as_handled()
		_pick(i)
