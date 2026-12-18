extends RefCounted
## Reads a dialogue file from data/dialogue/ (DESIGN §15 and §16) and hands out its calls.
##
## A call is {"frequency": String, "lines": [{"speaker", "emotion", "text"}]}. Speakers map an id to
## a display name, a portrait set (art/portraits/<portrait>_<emotion>.png) and a screen side.

const DEFAULT_PATH := "res://data/dialogue/slice.json"

var _data: Dictionary = {}


static func load_file(path: String = DEFAULT_PATH) -> RefCounted:
	var loaded: RefCounted = (load("res://src/comms/dialogue_data.gd") as GDScript).new()
	loaded._data = _parse(path)
	return loaded


static func _parse(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("Cannot read dialogue from " + path)
	return {}


func setting(key: String) -> Variant:
	return (_data.get("settings", {}) as Dictionary).get(key)


func has_call(call_id: String) -> bool:
	return (_data.get("calls", {}) as Dictionary).has(call_id)


func call_data(call_id: String) -> Dictionary:
	return (_data.get("calls", {}) as Dictionary).get(call_id, {})


func speaker(speaker_id: String) -> Dictionary:
	return (_data.get("speakers", {}) as Dictionary).get(speaker_id, {})


func portrait_path(speaker_id: String, emotion: String) -> String:
	return "res://art/portraits/%s_%s.png" % [speaker(speaker_id).get("portrait", speaker_id), emotion]


## Lists every problem in the file: unknown speakers, missing portraits, empty text.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	for call_id: String in (_data.get("calls", {}) as Dictionary):
		var lines: Array = call_data(call_id).get("lines", [])
		if lines.is_empty():
			found.append("%s has no lines." % call_id)
		for index in lines.size():
			var line: Dictionary = lines[index]
			var who := str(line.get("speaker", ""))
			if speaker(who).is_empty():
				found.append("%s line %d: unknown speaker '%s'." % [call_id, index, who])
			elif not ResourceLoader.exists(portrait_path(who, str(line.get("emotion", "neutral")))):
				found.append("%s line %d: no portrait for %s %s." % [call_id, index, who, line.get("emotion")])
			if str(line.get("text", "")).strip_edges().is_empty():
				found.append("%s line %d has no text." % [call_id, index])
	return found
