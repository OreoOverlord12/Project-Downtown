class_name PadNav
extends CanvasLayer
## Everything a controller needs in the menus, in one place for all pages: where the selection goes,
## going on while a direction is held, coming out at the other end, and the white frame around what is
## selected. If a page takes away what was selected, the closest thing gets selected instead, so a
## controller can never end up with nothing. The arrow keys work the same way.
##
## A page only has to say something if it wants more than that, with set_meta() on a control:
## "tabs": a row of buttons that LB and RB go through. The number says which one is open.
## "tabs_only": after LB or RB the selection stays where it is, instead of going to the new page.
## "start": the Start button presses this one.
## "reading": a text that scrolls. Up and down move it before anything else.
## "keys": what can be typed into a text field: "digits", "code" or "name", see PadKeys.

const FIRST_WAIT := 0.34 ## seconds until holding a direction goes on
const AGAIN := 0.115 ## and then every so many
const FASTEST := 0.055 ## after holding it for a while
const AT_THE_END := 0.38 ## an extra moment before a held direction goes around
const PUSH := 0.55 ## how far the stick has to go
const LET_GO := 0.38
const ROOM := 64.0 ## what stays visible above and below the selection in a page that scrolls
const WHITE := Color(1, 1, 1)
const EDGE := Color(0.02, 0.03, 0.045)

static var live: PadNav

var _frame := Control.new()
var _clip := Control.new() ## cuts the frame off where a page that scrolls ends
var _at := 0 ## what is selected, by its instance id: it can be gone at any time
var _trail: Array[Mark] = [] ## what was selected before, the newest one last
var _column := 0.0 ## going up and down keeps to this line, even past things that are further left or right
var _by_keys := false ## the arrow keys or Tab were used last
var _held := Vector2i.ZERO ## the direction that is being held
var _by_stick := false
var _pad := 0
var _wait := 0.0
var _since := 0.0 ## how long it has been held
var _end_seen := false
var _stick := Vector2.ZERO
var _stick_way := Vector2i.ZERO
var _blocked := false ## until the stick has been let go of once
var _glides: Dictionary[int, float] = {} ## pages that are scrolling to somewhere, by their instance id
var _slide_from := Vector2.ZERO ## where the frame still comes from
var _time := 0.0
var _look := 0
var _tabs: Control
var _start: Button
var _signs_shown := false
var _shield := Control.new() ## while the mouse pointer is put away, nothing below it lights up
var _mouse := false ## the mouse has moved since a controller was used
var _was_caught := -10000 ## when the mouse was last used to look around in a match
var _late := 0 ## clicks that only get to the page at the end of this frame
var _sending := false


## Something that was selected.
class Mark:
	var who: Control
	var middle: Vector2
	var text := ""
	var scope := 0


## What an own search has found.
class Goal:
	var c: Control
	var around := false ## came out at the other end


func _init() -> void:
	layer = 120
	name = "PadNav"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _enter_tree() -> void:
	live = self


func _exit_tree() -> void:
	if live == self:
		live = null


func _ready() -> void:
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_clip)
	_clip.add_child(_frame)
	_frame.draw.connect(_draw_frame)
	_clip.visible = false
	_shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shield.visible = false
	add_child(_shield)
	var signs := Control.new()
	signs.name = "Signs"
	signs.theme = Kit.theme()
	signs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	signs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(signs)
	signs.draw.connect(_draw_signs.bind(signs))


## The next page starts fresh: nothing moves until the stick has been let go of.
static func let_go() -> void:
	if live != null:
		live._held = Vector2i.ZERO
		live._blocked = live._stick.length() > LET_GO


## The same, also if the stick is only on its way back to the middle.
func wait_for_stick() -> void:
	_held = Vector2i.ZERO
	_stick_way = Vector2i.ZERO
	_blocked = Vector2(Input.get_joy_axis(_pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(_pad, JOY_AXIS_LEFT_Y)).length() > 0.2


## True while the frame shows.
func is_shown() -> bool:
	return InputSetup.using_pad or _by_keys


# --- What the player does -------------------------------------------------------------------------


func _input(event: InputEvent) -> void:
	if _sending:
		return
	InputSetup.notice_device(event)
	if event is InputEventMouseMotion:
		if InputSetup.using_pad and Time.get_ticks_msec() - _was_caught < 400:
			return # that was the system, which puts the pointer into the middle of the window after a match
		if (event as InputEventMouseMotion).relative.length() > 1.5:
			_bring_pointer()
		return
	if event is InputEventMouseButton:
		_by_keys = false
		if _shield.visible or _late > 0: # a finger on a touchscreen doesn't move anything first
			_bring_pointer()
			get_viewport().set_input_as_handled()
			_late += 1 # and it may be gone again right away: both stay in order
			_press_again.call_deferred(event.duplicate())
		return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_stick = Vector2.ZERO
		return
	if event is InputEventKey:
		_on_key(event)
	elif event is InputEventJoypadMotion:
		_on_stick(event)
	elif event is InputEventJoypadButton:
		_on_button(event)


func _on_key(event: InputEventKey) -> void:
	if not event.pressed or event.alt_pressed or event.ctrl_pressed or event.meta_pressed or event.shift_pressed:
		if event.pressed and event.keycode == KEY_TAB:
			_by_keys = true
		return
	if event.keycode == KEY_TAB:
		_by_keys = true
		return
	var way: Vector2i = {KEY_UP: Vector2i.UP, KEY_DOWN: Vector2i.DOWN, KEY_LEFT: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT}.get(event.keycode, Vector2i.ZERO)
	if way == Vector2i.ZERO:
		return
	var on := _selected()
	if on == null or (on is LineEdit and way.x != 0): # there they move the caret
		return
	get_viewport().set_input_as_handled()
	if _by_keys or InputSetup.using_pad:
		_push(way, event.echo)
	else:
		_by_keys = true # only shows where we are


func _on_stick(event: InputEventJoypadMotion) -> void:
	if event.axis != JOY_AXIS_LEFT_X and event.axis != JOY_AXIS_LEFT_Y:
		return
	_pad = event.device
	if event.axis == JOY_AXIS_LEFT_X:
		_stick.x = event.axis_value
	else:
		_stick.y = event.axis_value
	var sideways := absf(_stick.x) > absf(_stick.y)
	if _stick_way != Vector2i.ZERO: # a thumb never pushes perfectly straight
		sideways = absf(_stick.x) * (1.4 if _stick_way.x != 0 else 0.7) > absf(_stick.y)
	var way := Vector2i.ZERO
	if maxf(absf(_stick.x), absf(_stick.y)) >= (PUSH if _stick_way == Vector2i.ZERO else LET_GO):
		way = Vector2i(int(signf(_stick.x)), 0) if sideways else Vector2i(0, int(signf(_stick.y)))
	if _selected() == null and _all().is_empty():
		_stick_way = way
		return
	get_viewport().set_input_as_handled()
	if way == _stick_way:
		return
	_stick_way = way
	_mouse = false
	if way == Vector2i.ZERO:
		_blocked = false
		if _by_stick:
			_held = Vector2i.ZERO
	elif not _blocked:
		_by_stick = true
		_hold(way)


func _on_button(event: InputEventJoypadButton) -> void:
	_pad = event.device
	var way: Vector2i = {JOY_BUTTON_DPAD_UP: Vector2i.UP, JOY_BUTTON_DPAD_DOWN: Vector2i.DOWN, JOY_BUTTON_DPAD_LEFT: Vector2i.LEFT,
		JOY_BUTTON_DPAD_RIGHT: Vector2i.RIGHT}.get(event.button_index, Vector2i.ZERO)
	if way != Vector2i.ZERO and not event.pressed:
		if not _by_stick and _held == way:
			_held = Vector2i.ZERO
		return
	if not event.pressed:
		return
	_mouse = false
	var seen := is_shown() and _clip.visible
	var on := _mend()
	if on == null:
		return
	if way != Vector2i.ZERO:
		get_viewport().set_input_as_handled()
		_by_stick = false
		_hold(way)
		return
	match event.button_index:
		JOY_BUTTON_A:
			let_go()
			if not seen: # first show what it would press
				get_viewport().set_input_as_handled()
			elif on is OptionButton:
				get_viewport().set_input_as_handled()
				_open_list(on)
			elif on is LineEdit:
				get_viewport().set_input_as_handled()
				PadKeys.open(_page_of(on), on)
		JOY_BUTTON_B:
			let_go()
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			_look_around()
			if _tabs != null:
				get_viewport().set_input_as_handled()
				_turn_tab(-1 if event.button_index == JOY_BUTTON_LEFT_SHOULDER else 1)
		JOY_BUTTON_START:
			_look_around()
			if _start != null:
				get_viewport().set_input_as_handled()
				let_go()
				_start.pressed.emit()


func _hold(way: Vector2i) -> void:
	_held = way
	_wait = FIRST_WAIT
	_since = 0.0
	_end_seen = false
	_push(way, false)


## A direction, once. "again" while it's being held.
func _push(way: Vector2i, again: bool) -> void:
	var seen := is_shown() and _clip.visible
	var on := _mend()
	if on == null:
		return
	if not seen and InputSetup.using_pad:
		return # now the frame shows where we are, and the next push goes on from there
	if on.has_method("pad_push") and on.call("pad_push", way):
		return
	if on is Slider and way.x != 0:
		_move_slider(on, way.x)
		return
	var page := _scroller_of(on)
	if page != null and not _in_sight(on, page): # it was scrolled away: go on with what can be seen
		var near := _seen_in(page, way)
		if near != null:
			_select(near, way)
			return
	if way.y != 0 and _read_on(way.y, again):
		return
	var goal := _find(on, way)
	if goal.c == null:
		return
	if goal.around:
		if way.y != 0: # there may still be some text to see
			var ahead := _text_ahead(on, null, way.y)
			if (page != null and _scroll_on(page, way.y, again)) or (ahead != null and _scroll_on(ahead, way.y, again)):
				return
		if again and not _end_seen:
			_end_seen = true
			_wait = AT_THE_END
			return
		_end_seen = false
		if way.y != 0:
			_rewind(way.y)
	elif way.y != 0:
		var between := _text_ahead(on, goal.c, way.y)
		if between != null and _scroll_on(between, way.y, again):
			return
	_select(goal.c, way)


## After a while it goes faster, so that a long slider doesn't take forever.
func _move_slider(s: Slider, way: int) -> void:
	var steps := maxf((s.max_value - s.min_value) / maxf(s.step, 0.0001), 1.0)
	var many := 1.0 if _since < 1.0 or _held == Vector2i.ZERO else maxf(1.0, roundf(steps / 45.0))
	s.value += way * maxf(s.step, 0.0001) * many


## LB and RB.
func _turn_tab(by: int) -> void:
	var row := _tabs
	var buttons := _buttons_in(row)
	if buttons.is_empty():
		return
	var on := _selected()
	var on_tab := on != null and row.is_ancestor_of(on)
	var to := posmod(int(row.get_meta("tabs")) + by, buttons.size())
	var spot := _place(buttons[to]).get_center()
	let_go()
	buttons[to].pressed.emit()
	if row.has_meta("tabs_only") and not on_tab:
		return
	# The page has just been built again. Its things only have a place after the next layout.
	await get_tree().process_frame
	await get_tree().process_frame
	_look_around()
	var all := _all()
	if all.is_empty() or _tabs == null:
		return
	var tab: Control = null
	for b in _buttons_in(_tabs):
		if _place(b).get_center().distance_to(spot) < 12.0:
			tab = b
	if tab == null:
		tab = _mend()
	if tab == null:
		return
	if not on_tab:
		_column = _place(tab).get_center().x
		var down := _find(tab, Vector2i.DOWN)
		if down.c != null and not down.around:
			_select(down.c, Vector2i.DOWN, false)
			return
	_select(tab, Vector2i.ZERO, false)


static func _buttons_in(row: Control) -> Array[Button]:
	var list: Array[Button] = []
	for b in row.get_children():
		if b is Button and not b.is_queued_for_deletion() and usable(b):
			list.append(b)
	return list


## The mouse pointer is out of the way while a controller is used, and back as soon as the mouse moves.
func _put_pointer_away() -> void:
	if not _shield.visible:
		_shield.visible = true
		_forget_pointer.call_deferred()
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


## What the pointer rests on only notices that something is above it now when the pointer moves. Until then it
## would stay lit up.
func _forget_pointer() -> void:
	if _shield.visible:
		get_viewport().update_mouse_cursor_state()


## Whatever was below the shield only notices the pointer again now.
func _press_again(event: InputEventMouseButton) -> void:
	_late -= 1
	_sending = true
	var move := InputEventMouseMotion.new()
	move.position = event.position
	move.global_position = event.global_position
	get_viewport().push_input(move, true)
	get_viewport().push_input(event, true)
	_sending = false


func _bring_pointer() -> void:
	_mouse = true
	_shield.visible = false
	if Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- Every frame ------------------------------------------------------------------------------------


func _process(dt: float) -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_was_caught = Time.get_ticks_msec()
		_clip.visible = false
		_shield.visible = false
		_held = Vector2i.ZERO
		_at = 0
		if _signs_shown:
			_look_around()
		return
	_time += dt
	var on := _mend() if InputSetup.using_pad else _selected()
	if InputSetup.using_pad and on != null and not _mouse:
		_put_pointer_away()
	if _held != Vector2i.ZERO and not _still_held():
		_held = Vector2i.ZERO
	if _held != Vector2i.ZERO:
		_since += dt
		_wait -= dt
		if _wait <= 0.0:
			_wait += lerpf(AGAIN, FASTEST, clampf((_since - 0.9) / 1.5, 0.0, 1.0))
			_wait = maxf(_wait, 0.0)
			_push(_held, true)
			on = _selected()
	if InputSetup.using_pad:
		_scroll_with_stick(dt)
	_glide(dt)
	_look -= 1
	if _look <= 0:
		_look_around()
	_put_frame(on, dt)


## A page that opened in the meantime may have swallowed that the button came up again.
func _still_held() -> bool:
	if _by_stick:
		return Vector2(Input.get_joy_axis(_pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(_pad, JOY_AXIS_LEFT_Y)).length() > LET_GO * 0.8
	var button: JoyButton = {Vector2i.UP: JOY_BUTTON_DPAD_UP, Vector2i.DOWN: JOY_BUTTON_DPAD_DOWN, Vector2i.LEFT: JOY_BUTTON_DPAD_LEFT, Vector2i.RIGHT: JOY_BUTTON_DPAD_RIGHT}[_held]
	return Input.is_joy_button_pressed(_pad, button)


# --- What can be selected ---------------------------------------------------------------------------


static func usable(c: Control) -> bool:
	if c == null or not is_instance_valid(c) or not c.is_inside_tree() or c.is_queued_for_deletion() or not c.is_visible_in_tree():
		return false
	if c is ScrollBar or c is ScrollContainer or c.get_focus_mode_with_override() != Control.FOCUS_ALL:
		return false
	if (c is BaseButton and (c as BaseButton).disabled) or (c is LineEdit and not (c as LineEdit).editable):
		return false
	return true


## What has the focus right now, if it can be used.
func _selected() -> Control:
	var on := get_viewport().gui_get_focus_owner()
	return on if usable(on) else null


## Everything on the screen that can be selected. If something covers the rest, only what is in there.
func _all() -> Array[Control]:
	var layers: Dictionary[int, Array] = {}
	_walk(get_tree().root, 0, layers)
	var top := -1000000
	for l in layers:
		top = maxi(top, l)
	var list: Array[Control] = []
	if not layers.is_empty():
		list.assign(layers[top])
	return list


func _walk(n: Node, at: int, layers: Dictionary[int, Array]) -> void:
	for c in n.get_children():
		if c is CanvasItem:
			if not (c as CanvasItem).visible or c.is_queued_for_deletion():
				continue
			if c is Control and usable(c):
				if not layers.has(at):
					layers[at] = []
				layers[at].append(c)
				if c is BaseButton:
					continue # what is inside of a button belongs to it
			_walk(c, at, layers)
		elif c is CanvasLayer:
			if (c as CanvasLayer).visible and c != self and not c.is_queued_for_deletion():
				_walk(c, (c as CanvasLayer).layer, layers)
		elif not (c is Node3D or c is Viewport):
			_walk(c, at, layers)


## Looks for the tabs and for what the Start button does. Not in every frame, this never hurries.
func _look_around() -> void:
	_look = 8
	_tabs = null
	_start = null
	if InputSetup.using_pad and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		for c in _all():
			if c.has_meta("start") and c is Button:
				_start = c
			if _tabs == null and c.get_parent().has_meta("tabs"):
				_tabs = c.get_parent()
	if _signs_shown or _tabs != null or _start != null:
		_signs_shown = _tabs != null or _start != null
		(get_node("Signs") as Control).queue_redraw()


## What is selected. If that's gone, something else gets selected: the same thing in the page that was
## built again, or whatever is closest to where it was.
func _mend() -> Control:
	var on := _selected()
	if on != null:
		if on.get_instance_id() != _at:
			_note(on)
		return on
	var all := _all()
	if all.is_empty():
		_at = 0
		return null
	on = _way_back(all)
	on.grab_focus(not InputSetup.using_pad)
	_note(on)
	_show_in_page(on)
	return on


func _note(on: Control) -> void:
	_at = on.get_instance_id()
	var m := Mark.new()
	m.who = on
	m.middle = _place(on).get_center()
	m.text = _text_of(on)
	m.scope = _scope(on)
	_column = m.middle.x
	_trail.append(m)
	if _trail.size() > 24:
		_trail.pop_front()


func _way_back(all: Array[Control]) -> Control:
	var here := _scope(all[0])
	for i in range(_trail.size() - 1, -1, -1):
		var m := _trail[i]
		if m.scope != here:
			continue
		if is_instance_valid(m.who) and m.who in all:
			return m.who
		var same := all.filter(func(c: Control) -> bool: return m.text != "" and _text_of(c) == m.text)
		var from := same if not same.is_empty() else all
		var best: Control = null
		for c: Control in from:
			if best == null or _place(c).get_center().distance_squared_to(m.middle) < _place(best).get_center().distance_squared_to(m.middle):
				best = c
		return best
	# A page we have never been on, and it didn't say where to start: with the main button.
	for c in all:
		if c.has_meta("start") or c.has_meta("first"):
			return c
	return all[0]


static func _text_of(c: Control) -> String:
	return (c as Button).text if c is Button else ""


## The page or small window that something belongs to.
static func _scope(c: Control) -> int:
	var up: Node = c
	var last: Node = c
	while up is Control:
		if up is Dialog:
			return up.get_instance_id()
		last = up
		up = up.get_parent()
	return last.get_instance_id()


static func _page_of(c: Control) -> Control:
	while c.get_parent() is Control and not c is Dialog:
		c = c.get_parent()
	return c


# --- Where to go ------------------------------------------------------------------------------------


static func _place(c: Control) -> Rect2:
	return c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)


static func _scroller_of(c: Control) -> ScrollContainer:
	var up := c.get_parent()
	while up is Control:
		if up is ScrollContainer:
			return up
		up = up.get_parent()
	return null


## At least most of it can be seen in its page.
static func _in_sight(c: Control, page: ScrollContainer) -> bool:
	var r := _place(c)
	return r.intersection(_place(page)).size.y > r.size.y * 0.6


## The first thing that can be seen in there, seen from the side the player comes from.
func _seen_in(page: ScrollContainer, way: Vector2i) -> Control:
	var list := _all().filter(func(c: Control) -> bool: return page.is_ancestor_of(c) and _in_sight(c, page))
	return _best_row(list, func(c: Control) -> float: return _place(c).position.y * (-1.0 if way.y < 0 else 1.0))


## Two things in a row are beside each other, not above or below, whatever their exact height is. And the
## other way round for things in a column.
static func _beside(a: Control, b: Control, way: Vector2i) -> bool:
	var up := a.get_parent()
	while up != null and not up.is_ancestor_of(b):
		up = up.get_parent()
	return up is HBoxContainer if way.y != 0 else up is VBoxContainer


func _find(from: Control, way: Vector2i) -> Goal:
	var goal := Goal.new()
	var side: Side = {Vector2i.UP: SIDE_TOP, Vector2i.DOWN: SIDE_BOTTOM, Vector2i.LEFT: SIDE_LEFT, Vector2i.RIGHT: SIDE_RIGHT}[way]
	var said := from.get_focus_neighbor(side)
	if not said.is_empty():
		var n := from.get_node_or_null(said) as Control
		if usable(n):
			goal.c = n
			return goal
	var all: Array = _all().filter(func(c: Control) -> bool: return c != from and not from.is_ancestor_of(c))
	var list := all.filter(func(c: Control) -> bool: return not _beside(from, c, way))
	if way.x != 0:
		_find_sideways(from, way.x, all, list, goal)
		return goal
	# First what is in the same page that scrolls, even if it can't be seen yet.
	var page := _scroller_of(from)
	if page != null:
		goal.c = _next_row(from, way.y, list.filter(func(c: Control) -> bool: return _scroller_of(c) == page))
	if goal.c == null:
		goal.c = _next_row(from, way.y, list.filter(func(c: Control) -> bool:
			var its := _scroller_of(c)
			return its == null or (its != page and _in_sight(c, its))))
	if goal.c == null:
		# Pages where everything in this direction is scrolled out of sight
		goal.c = _next_row(from, way.y, list.filter(func(c: Control) -> bool: return _scroller_of(c) != null and _scroller_of(c) != page), true)
	if goal.c == null and not list.is_empty():
		# Around to the other end. If there are lists beside each other at that end, then in our own one.
		goal.around = true
		var far := func(c: Control) -> float: return _unrolled(c, way.y) * way.y
		goal.c = _best_row(list, far)
		var ours := list.filter(func(c: Control) -> bool: return _place(c).position.x <= _column and _place(c).end.x >= _column and _beside(c, goal.c, way))
		if not ours.is_empty():
			goal.c = _best_row(ours, far)
	return goal


## The closest row above or below, and in there what fits best with the line we keep to.
func _next_row(from: Control, way: int, list: Array, rolled := false) -> Control:
	var f := _place(from)
	var gap := func(c: Control) -> float:
		var r := _place(c)
		if rolled: # as if it was at the edge of its page
			var page := _place(_scroller_of(c))
			r.position.y = clampf(r.position.y, page.position.y, page.end.y - r.size.y)
		return r.position.y - f.end.y if way > 0 else f.position.y - r.end.y
	var ahead := list.filter(func(c: Control) -> bool: return gap.call(c) > -minf(f.size.y, c.size.y) * 0.45)
	return _best_row(ahead, gap)


## "far" says how far away something is. All that are about as far as the closest one are a row.
func _best_row(list: Array, far: Callable) -> Control:
	var first: Control = null
	var least := INF
	for c: Control in list:
		var d: float = far.call(c)
		if d < least:
			least = d
			first = c
	if first == null:
		return null
	var high := _place(first).size.y
	var best := first
	var off := INF
	for c: Control in list:
		var r := _place(c)
		if far.call(c) > least + minf(high, r.size.y) * 0.5:
			continue
		var away := maxf(maxf(r.position.x - _column, _column - r.end.x), 0.0) + absf(r.get_center().x - _column) * 0.01
		if away < off:
			off = away
			best = c
	return best


## Where the edge of something is when all pages are scrolled to their beginning, or to their end.
func _unrolled(c: Control, way: int) -> float:
	var r := _place(c)
	var page := _scroller_of(c)
	var y := r.position.y if way > 0 else r.end.y
	if page != null:
		var k := page.get_global_transform_with_canvas().get_scale().y
		y += (page.scroll_vertical if way > 0 else page.scroll_vertical - _longest(page)) * k
	return y


func _find_sideways(from: Control, way: int, all: Array, list: Array, goal: Goal) -> void:
	var f := _place(from)
	var level := func(c: Control) -> bool:
		var r := _place(c)
		return minf(r.end.y, f.end.y) - maxf(r.position.y, f.position.y) > minf(r.size.y, f.size.y) * 0.3
	var ahead := func(c: Control) -> float:
		var r := _place(c)
		return r.position.x - f.end.x if way > 0 else f.position.x - r.end.x
	var seen := func(c: Control) -> bool:
		var page := _scroller_of(c)
		return page == null or page.is_ancestor_of(from) or _in_sight(c, page)
	var best := INF
	for c: Control in list:
		var d: float = ahead.call(c)
		if d < -minf(f.size.x, c.size.x) * 0.4 or not seen.call(c):
			continue
		var off := 0.0
		if not level.call(c): # beside us, but higher or lower
			off = 400.0 + absf(_place(c).get_center().y - f.get_center().y) * 2.0
		if d + off < best:
			best = d + off
			goal.c = c
	if goal.c != null:
		return
	# Around, to the other end of the row.
	best = INF
	for c: Control in all:
		if level.call(c) and seen.call(c):
			var x := _place(c).position.x * way if way > 0 else -_place(c).end.x
			if x < best:
				best = x
				goal.c = c
	goal.around = goal.c != null


func _select(c: Control, way: Vector2i, sound := true) -> void:
	if not usable(c):
		return
	var keep := _column
	var from := _selected()
	var before := _place(from).get_center() if from != null else Vector2.INF
	var page := _scroller_of(c)
	var follows := page != null and page.follow_focus
	if page != null:
		page.follow_focus = false # it jumps, this glides
	c.grab_focus()
	if page != null:
		page.follow_focus = follows
	if c.get_instance_id() != _at:
		_note(c)
	if way.y != 0:
		_column = keep
	_show_in_page(c)
	if before != Vector2.INF:
		_slide_from = before - _place(c).get_center()
		if _slide_from.length() > 420.0:
			_slide_from = Vector2.ZERO
	if sound:
		Sfx.play("ui_hover", -3.0)


# --- Pages that scroll ------------------------------------------------------------------------------


static func _longest(page: ScrollContainer) -> float:
	var bar := page.get_v_scroll_bar()
	return maxf(bar.max_value - bar.page, 0.0)


## Scrolls so far that something can be seen, with a bit of what comes next. The first and the last thing
## bring the whole beginning or end with them, with the headings.
func _show_in_page(c: Control) -> void:
	var page := _scroller_of(c)
	if page == null or _longest(page) <= 0.0:
		return
	var r := page.get_global_transform_with_canvas().affine_inverse() * _place(c)
	var top := r.position.y + page.scroll_vertical
	var end := top + r.size.y
	var high := page.size.y
	var now := float(_glides.get(page.get_instance_id(), page.scroll_vertical))
	var to := clampf(now, minf(end + ROOM - high, top), maxf(top - ROOM, end - high))
	var others := _all().filter(func(o: Control) -> bool: return o != c and page.is_ancestor_of(o))
	if not others.any(func(o: Control) -> bool: return _place(o).get_center().y < _place(c).position.y) and end <= high:
		to = 0.0
	elif not others.any(func(o: Control) -> bool: return _place(o).get_center().y > _place(c).end.y) and _longest(page) - top + r.size.y <= high:
		to = _longest(page)
	_glides[page.get_instance_id()] = clampf(to, 0.0, _longest(page))


func _glide(dt: float) -> void:
	for id: int in _glides.keys():
		var s := instance_from_id(id) as ScrollContainer
		if s == null or not s.is_inside_tree():
			_glides.erase(id)
			continue
		var to := _glides[id]
		var left := to - s.scroll_vertical
		if absf(left) <= 1.0:
			s.scroll_vertical = roundi(to)
			_glides.erase(id)
			continue
		var step := left * (1.0 - exp(-dt * 20.0))
		s.scroll_vertical += roundi(step) if absf(step) >= 1.0 else int(signf(left))


## Moves a text on, if there's more of it in this direction.
func _scroll_on(page: ScrollContainer, way: int, again: bool) -> bool:
	var now := float(_glides.get(page.get_instance_id(), page.scroll_vertical))
	var to := clampf(now + way * (62.0 if again else 110.0), 0.0, _longest(page))
	if absf(to - now) < 2.0:
		return false
	_glides[page.get_instance_id()] = to
	return true


## Going around leaves every page at its beginning, or at its end when going up.
func _rewind(way: int) -> void:
	for page in _pages():
		_glides.erase(page.get_instance_id())
		page.scroll_vertical = 0 if way > 0 else roundi(_longest(page))


## A text that takes up and down for itself, see "reading".
func _read_on(way: int, again: bool) -> bool:
	for page in _pages():
		if page.has_meta("reading") and _scroll_on(page, way, again):
			return true
	return false


## All pages that scroll on what is on top.
func _pages() -> Array[ScrollContainer]:
	var list: Array[ScrollContainer] = []
	var all := _all()
	if all.is_empty():
		return list
	var whole := all[0]
	while whole.get_parent() is Control and not whole is Dialog:
		whole = whole.get_parent()
	for s: ScrollContainer in whole.find_children("*", "ScrollContainer", true, false):
		if s.is_visible_in_tree():
			list.append(s)
	return list


## A page without anything to select in it, between here and where the selection would go. Without "to": all
## the way to the end.
func _text_ahead(from: Control, to: Control, way: int) -> ScrollContainer:
	var a := _place(from).get_center().y
	for page in _pages():
		if page.is_ancestor_of(from) or (to != null and page.is_ancestor_of(to)) or _beside(from, page, Vector2i(0, way)):
			continue
		var y := _place(page).get_center().y
		if (y - a) * way > 0.0 and (to == null or (_place(to).get_center().y - y) * way > 0.0):
			return page
	return null


## The right stick scrolls, like the mouse wheel.
func _scroll_with_stick(dt: float) -> void:
	var push := Input.get_joy_axis(_pad, JOY_AXIS_RIGHT_Y)
	if absf(push) < 0.2:
		return
	var page: ScrollContainer = null
	var on := _selected()
	if on != null:
		page = _scroller_of(on)
	if page == null or _longest(page) <= 0.0:
		for s in _pages():
			if _longest(s) > 0.0 and (page == null or _longest(page) <= 0.0 or s.size.x * s.size.y > page.size.x * page.size.y):
				page = s
	if page == null:
		return
	_glides.erase(page.get_instance_id())
	page.scroll_vertical += roundi(push * absf(push) * 1300.0 * dt)


# --- Lists -------------------------------------------------------------------------------------------


## A drop-down list as a small window of its own, where a controller works like everywhere else.
func _open_list(list: OptionButton) -> void:
	var d := Dialog.open(_page_of(list), _title_of(list), 420)
	var col := Kit.column(6)
	var now: Button = null
	for i in list.item_count:
		if list.is_item_separator(i):
			continue
		var b := Kit.button(list.get_item_text(i), func() -> void:
			d.close()
			if is_instance_valid(list) and i != list.selected:
				list.select(i)
				list.item_selected.emit(i))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.disabled = list.is_item_disabled(i)
		if i == list.selected:
			now = b
			for state: String in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(state, Kit.box(Kit.FIELD_HOVER, 6, 14, 8, Kit.ACCENT))
		col.add_child(b)
	var room := Kit.scroller(col)
	room.custom_minimum_size.y = minf(list.item_count * 50.0 + 12.0, 430.0)
	d.box.add_child(room)
	if now != null:
		now.grab_focus.call_deferred()


static func _title_of(c: Control) -> String:
	var up: Node = c
	for i in 3:
		up = up.get_parent()
		if up == null:
			break
		for l: Label in up.find_children("*", "Label", true, false):
			if l.text != "" and l.is_visible_in_tree():
				return l.text
	return ""


# --- What it looks like ------------------------------------------------------------------------------


func _put_frame(on: Control, dt: float) -> void:
	_clip.visible = on != null and is_shown()
	if not _clip.visible:
		return
	var room := get_viewport().get_visible_rect()
	var up: Node = on.get_parent()
	while up is Control:
		if (up as Control).clip_contents or up is ScrollContainer:
			room = room.intersection(_place(up).grow(7.0))
		up = up.get_parent()
	_clip.position = room.position
	_clip.size = room.size
	_slide_from *= exp(-dt * 26.0)
	if _slide_from.length() < 1.0:
		_slide_from = Vector2.ZERO
	_frame.queue_redraw()


## White with a dark edge on both sides, so it stands out on every color, and it breathes a little.
func _draw_frame() -> void:
	var on := _selected()
	if on == null:
		return
	var r := _place(on)
	r.position += _slide_from - _clip.position
	var k := on.get_global_transform_with_canvas().get_scale().x
	var round_by := _roundness(on) * k
	var beat := 0.5 + 0.5 * sin(_time * 4.2)
	_frame.draw_style_box(Kit.box(Color(WHITE, 0.03 + 0.05 * beat), roundi(round_by), 0, 0), r)
	var glow := StyleBoxFlat.new()
	glow.draw_center = false
	glow.set_corner_radius_all(roundi(round_by + 6.0))
	glow.shadow_color = Color(WHITE, 0.22 + 0.22 * beat)
	glow.shadow_size = 10
	_frame.draw_style_box(glow, r.grow(6.0))
	for ring: Array in [[7.0, 7, Color(EDGE, 0.92)], [5.0, 4, WHITE]]:
		var b := StyleBoxFlat.new()
		b.draw_center = false
		b.border_color = ring[2]
		b.set_border_width_all(ring[1])
		b.set_corner_radius_all(roundi(round_by + ring[0]))
		b.corner_detail = 10
		_frame.draw_style_box(b, r.grow(ring[0]))


static func _roundness(c: Control) -> float:
	if c is ColorWheel:
		return minf(c.size.x, c.size.y) * 0.5
	if c is Button:
		var b := c.get_theme_stylebox("normal") as StyleBoxFlat
		if b != null:
			return minf(b.corner_radius_top_left, c.size.y * 0.5)
	return 6.0


## "LB" and "RB" at the ends of the tabs, "Start" on the button it presses.
func _draw_signs(on: Control) -> void:
	if not InputSetup.using_pad:
		return
	if is_instance_valid(_tabs) and _tabs.is_visible_in_tree():
		var r := _place(_tabs)
		_sign(on, "LB", r.position + Vector2(0, -3))
		_sign(on, "RB", Vector2(r.end.x, r.position.y - 3))
	if is_instance_valid(_start) and _start.is_visible_in_tree():
		var r := _place(_start)
		_sign(on, "Start", Vector2(r.end.x - 14, r.position.y - 3))


func _sign(on: Control, text: String, middle: Vector2) -> void:
	var wide := Kit.semi.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var r := Rect2(middle - Vector2(wide * 0.5 + 7, 10), Vector2(wide + 14, 20))
	var room := get_viewport().get_visible_rect()
	r.position.x = clampf(r.position.x, 2.0, room.size.x - r.size.x - 2.0)
	r.position.y = maxf(r.position.y, 2.0)
	on.draw_style_box(Kit.box(Color(0.90, 0.93, 0.96), 8, 0, 0, EDGE), r)
	on.draw_string(Kit.semi, r.position + Vector2(7, 15), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Kit.INK)
