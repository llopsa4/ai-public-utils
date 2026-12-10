class_name Loc
extends RefCounted
## Keyed text (DESIGN §14). Every string the player sees comes from data/text/<lang>.json by key;
## code never holds display text. A missing key falls back to the fallback language, then to the
## key itself (so a gap is visible, never a crash). Placeholders are {name}, filled from a dictionary.

const DIR := "res://data/text"

static var language: String = ""
static var _tables: Dictionary = {}   ## lang -> {key: text}
static var _index: Dictionary = {}


static func index() -> Dictionary:
	if _index.is_empty():
		_index = _read("%s/index.json" % DIR)
	return _index


static func languages() -> Array:
	return index().get("languages", [])


static func table(lang: String) -> Dictionary:
	if not _tables.has(lang):
		_tables[lang] = _read("%s/%s.json" % [DIR, lang])
	return _tables[lang]


## Switches language. Refused (returns false) for a language that is not listed.
static func set_language(lang: String) -> bool:
	if not languages().has(lang):
		return false
	language = lang
	return true


static func current() -> String:
	return language if language != "" else str(index().get("default", "en"))


static func has_key(key: String, lang: String = "") -> bool:
	return table(lang if lang != "" else current()).has(key)


static func t(key: String, args: Dictionary = {}) -> String:
	var text = table(current()).get(key)
	if text == null:
		text = table(str(index().get("fallback", "en"))).get(key, key)
	return str(text).format(args)


## Forgets cached files (tests, or after editing a file at run time).
static func reload() -> void:
	_tables.clear()
	_index = {}


static func _read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Loc: cannot open " + path)
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}
