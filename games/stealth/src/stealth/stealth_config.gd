extends RefCounted
## Reads data/detection.json once and hands out its sections and guard profiles (DESIGN §9).

const PATH := "res://data/detection.json"

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_data = parsed
		else:
			push_error("Cannot read detection settings from " + PATH)
	return _data


static func section(section_name: String) -> Dictionary:
	return data().get(section_name, {})


## The default profile with the named profile's values laid over it. Guard types (S6) add
## their own profiles, such as a tighter cone for the tunnel sentry.
static func profile(profile_name: String) -> Dictionary:
	var profiles: Dictionary = data()["profiles"]
	var merged: Dictionary = (profiles["default"] as Dictionary).duplicate(true)
	if profile_name != "default" and profiles.has(profile_name):
		merged.merge(profiles[profile_name], true)
	return merged


static func color(values: Array) -> Color:
	var alpha := float(values[3]) if values.size() > 3 else 1.0
	return Color(float(values[0]), float(values[1]), float(values[2]), alpha)
