class_name Earnings
extends VBoxContainer
## What a match paid, in one line: on the scoreboard after the match. Everything is there right away; only
## the sum counts up for a moment, and nobody has to wait for it or press anything.

const COUNT := 0.9 ## seconds
const LATER := 0.6 ## after the sound of the win

var _report: Progress.Report
var _sum: Label
var _age := 0.0
var _heard := false


static func create(r: Progress.Report) -> Earnings:
	var e := Earnings.new()
	e._report = r
	e.add_theme_constant_override("separation", 10)
	return e


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _report.first_match:
		add_child(_unlocked())
	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", Kit.box(Color(Kit.FIELD, 0.75), 8, 18, 8, Color(Tokenz.GOLD, 0.45)))
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strip)
	_sum = Kit.label("", 30, Tokenz.GOLD, Kit.bold)
	_sum.custom_minimum_size.x = _sum.get_theme_font("font").get_string_size(Tokenz.gain(_report.pay.total()), HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 8.0
	var line: Array = [Kit.line_of([Tokenz.icon(44), _pair("Match earnings", _sum)], 10), Kit.spacer()]
	for part in parts(_report):
		line.append(_pair(part[0], Kit.label(part[1], 23, Kit.TEXT, Kit.semi)))
		line.append(Kit.spacer())
	line.append(_pair("Balance", Kit.label(Tokenz.text(_report.after), 23, Kit.TEXT, Kit.semi)))
	strip.add_child(Kit.line_of(line, 6))
	_process(0.0)


## What it's made of, as [words, amount]. Leaves out what's zero.
static func parts(r: Progress.Report) -> Array[Array]:
	var p := r.pay
	var f := r.facts
	var out: Array[Array] = []
	if p.finished > 0:
		var share := f.played < Catalog.WHOLE_MATCH and not f.endless
		out.append(["Time played" if f.endless or f.cut_off else ("Finish, %d%%" % roundi(100.0 * p.finished / Catalog.PAY_FINISHED) if share else "Finished"), "+%s" % Tokenz.number(p.finished)])
	if p.damage > 0:
		out.append(["%s damage" % Tokenz.number(f.damage), "+%s" % Tokenz.number(p.damage)])
	if p.kills > 0:
		out.append(["%d %s" % [f.kills, "kill" if f.kills == 1 else "kills"], "+%s" % Tokenz.number(p.kills)])
	if p.assists > 0:
		out.append(["%d %s" % [f.assists, "assist" if f.assists == 1 else "assists"], "+%s" % Tokenz.number(p.assists)])
	if p.win > 0:
		out.append(["Win", "+%s" % Tokenz.number(p.win)])
	if p.trimmed > 0:
		out.append(["Limit per minute", "-%s" % Tokenz.number(p.trimmed)])
	return out


static func _pair(title: String, value: Label) -> Control:
	var c := Kit.column(-5)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(value)
	c.add_child(Kit.label(title, 17, Kit.DIM))
	return c


func _unlocked() -> Control:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", Kit.box(Color(Kit.ACCENT, 0.92), 8, 18, 6))
	var line := Kit.line_of([Kit.tick(24), Kit.label("All characters unlocked", 27, Kit.INK, Kit.bold), Kit.label("%s: choose one" % InputSetup.hint("pick_class"), 21, Kit.INK, Kit.semi)], 12)
	(line as HBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(line)
	return p


func _process(dt: float) -> void:
	_age += dt
	var part := clampf((_age - LATER) / COUNT, 0.0, 1.0)
	_sum.text = Tokenz.gain(roundi(_report.pay.total() * (1.0 - pow(1.0 - part, 3.0))))
	if _age >= LATER and not _heard:
		_heard = true
		if _report.first_match:
			Sfx.play("unlocked", -3.0)
		if _report.fresh > 0:
			Sfx.play("tokens_in", -7.0)
	if part >= 1.0:
		set_process(false)
