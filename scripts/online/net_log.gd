class_name NetLog
extends RefCounted
## Remembers what happened while trying to find or join a game, so a player can copy it and
## send it to whoever is helping them. Internet addresses are shortened.

const KEEP := 60

static var lines: Array[String] = []


static func add(text: String) -> void:
	print("[net] ", text)
	lines.append("%6.1f  %s" % [Time.get_ticks_msec() / 1000.0, text])
	if lines.size() > KEEP:
		lines.pop_front()


## Everything worth sending, including the last lines of the match hosted on this PC.
static func report() -> String:
	var out: Array[String] = ["Class Shooter %s on %s" % [ProjectSettings.get_setting("application/config/version"), OS.get_name()]]
	out.append_array(lines)
	var server := FileAccess.get_file_as_string("user://logs/server.log").split("\n", false)
	if not server.is_empty():
		out.append("--- the match this PC hosted last ---")
		for l in server.slice(maxi(0, server.size() - 30)):
			out.append(l.left(200))
	return hide_addresses("\n".join(out))


## 203.0.113.7 becomes 203.0.x.x. Addresses inside a home mean nothing outside it and stay.
static func hide_addresses(text: String) -> String:
	var v4 := RegEx.create_from_string("\\b(\\d{1,3})\\.(\\d{1,3})\\.(\\d{1,3})\\.(\\d{1,3})\\b")
	var out := ""
	var at := 0
	for m in v4.search_all(text):
		out += text.substr(at, m.get_start() - at)
		out += m.get_string() if RouterHelper._is_private(m.get_string()) else "%s.%s.x.x" % [m.get_string(1), m.get_string(2)]
		at = m.get_end()
	out += text.substr(at)
	return RegEx.create_from_string("\\[([0-9a-fA-F]{1,4}:[0-9a-fA-F]{1,4}):[0-9a-fA-F:]+\\]").sub(out, "[$1:x]", true)
