extends RefCounted
## The dialogue file format (D9), reused by the hub later. A file is JSON:
##   id                  text, the dialogue's name
##   chars_per_second    optional number, typewriter speed (default DEFAULT_SPEED)
##   speakers            { speaker id: { "name": shown name, "title": optional } }
##   lines               [ { "speaker": id, "mood": one of MOODS, "text": text } ]
## Portraits follow art/STYLE.md: res://art/portraits/<id>/<id>_<mood>_<closed|open>.png.

const MOODS := ["neutral", "worried", "angry"]
const DEFAULT_SPEED := 45.0


## Reads and checks a dialogue file. Returns {} if the file is missing, not JSON or invalid.
static func load_file(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Dialogue file not found: %s" % path)
		return {}
	var data = JSON.parse_string(file.get_as_text())
	if not data is Dictionary:
		push_error("Dialogue file is not a JSON object: %s" % path)
		return {}
	var problems := validate(data)
	if not problems.is_empty():
		push_error("Dialogue %s: %s" % [path, "; ".join(problems)])
		return {}
	return data


## The list of problems in a dialogue; empty means valid.
static func validate(data: Dictionary) -> Array:
	var problems := []
	if not data.get("id") is String:
		problems.append("missing id")
	var speakers = data.get("speakers")
	if not speakers is Dictionary or speakers.is_empty():
		problems.append("missing speakers")
		speakers = {}
	for id: String in speakers:
		if not speakers[id] is Dictionary or not speakers[id].get("name") is String:
			problems.append("speaker %s has no name" % id)
	var lines = data.get("lines")
	if not lines is Array or lines.is_empty():
		problems.append("no lines")
		return problems
	for index in range(lines.size()):
		var line = lines[index]
		if not line is Dictionary:
			problems.append("line %d is not an object" % index)
			continue
		if not speakers.has(line.get("speaker", "")):
			problems.append("line %d has an unknown speaker" % index)
		if not MOODS.has(line.get("mood", "")):
			problems.append("line %d has an unknown mood" % index)
		if not line.get("text") is String or String(line["text"]).strip_edges().is_empty():
			problems.append("line %d has no text" % index)
	return problems


static func speed_of(data: Dictionary) -> float:
	return maxf(float(data.get("chars_per_second", DEFAULT_SPEED)), 1.0)


static func portrait_path(speaker: String, mood: String, mouth_open: bool) -> String:
	return "res://art/portraits/%s/%s_%s_%s.png" % [speaker, speaker, mood, "open" if mouth_open else "closed"]
