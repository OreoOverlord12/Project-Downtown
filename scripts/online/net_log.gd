class_name NetLog
extends RefCounted
## Remembers what happened while trying to find or join a game, so a player can copy it and
## send it to whoever is helping them. Internet addresses are left out.

const KEEP := 60

static var lines: Array[String] = []


static func add(text: String) -> void:
	print("[net] ", text)
	lines.append("%6.1f  %s" % [Time.get_ticks_msec() / 1000.0, text])
	if lines.size() > KEEP:
		lines.pop_front()


## Everything worth sending, including the last lines of the match hosted on this PC.
static func report() -> String:
	var out: Array[String] = ["%s %s on %s" % [About.title(), About.version(), OS.get_name()]]
	out.append_array(lines)
	var server := FileAccess.get_file_as_string("user://logs/server.log").split("\n", false)
	if not server.is_empty():
		out.append("--- the match this PC hosted last ---")
		for l in server.slice(maxi(0, server.size() - 30)):
			out.append(l.left(200))
	return hide_addresses("\n".join(out))


## Every address becomes a number, the same address always the same one.
static func hide_addresses(text: String) -> String:
	var any := RegEx.create_from_string("\\b\\d{1,3}(?:\\.\\d{1,3}){3}\\b|\\[?\\b(?:[0-9a-fA-F]{0,4}:){3,}[0-9a-fA-F]{0,4}\\]?")
	var known: Array[String] = []
	var out := ""
	var at := 0
	for m in any.search_all(text):
		var what := m.get_string().trim_prefix("[").trim_suffix("]")
		if what not in known:
			known.append(what)
		out += text.substr(at, m.get_start() - at) + "(address %d)" % (known.find(what) + 1)
		at = m.get_end()
	return out + text.substr(at)
