class_name Text
extends RefCounted
## Every word on screen, read from text.cfg. That file explains itself.
## It is read line by line, so a mistake in one line leaves the others alone.

const FILE := "res://text.cfg"

static var _lines := {}  # "section.key" -> words, in the order of the file
static var _missed := {}


static func of(key: String, blanks := {}) -> String:
	_open()
	if not _lines.has(key):
		if not _missed.has(key):
			_missed[key] = true
			push_warning("text.cfg has no line for %s" % key)
		return key.get_slice(".", 1).replace("_", " ")
	var line := Settings.with_keys(_lines[key])
	return line if blanks.is_empty() else line.format(blanks)


## Something about one of the four characters.
static func who(character: int, key: String, blanks := {}) -> String:
	return of("%s.%s" % [Rules.CHARS[character].id, key], blanks)


## A whole section, top to bottom.
static func section(name: String) -> Array[String]:
	_open()
	var out: Array[String] = []
	for key: String in _lines:
		if key.begins_with(name + "."):
			out.append(Settings.with_keys(_lines[key]))
	return out


static func has(key: String) -> bool:
	_open()
	return _lines.has(key)


static func _open() -> void:
	if _lines.is_empty():
		_lines = read(FileAccess.get_file_as_string(FILE))


static func read(text: String) -> Dictionary:
	var out := {}
	var part := ""
	for line in text.trim_prefix("\ufeff").split("\n"):
		line = line.strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		if line.begins_with("[") and line.ends_with("]"):
			part = line.substr(1, line.length() - 2).strip_edges()
			continue
		var at := line.find("=")
		if at > 0:
			out[part + "." + line.left(at).strip_edges()] = line.substr(at + 1).strip_edges().replace("\\n", "\n")
	return out
