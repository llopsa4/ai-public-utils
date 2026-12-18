extends RefCounted
## Reads data/sensor.json once and hands out its sections (DESIGN §11 and §13).

const PATH := "res://data/sensor.json"

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_data = parsed
		else:
			push_error("Cannot read sensor and HUD settings from " + PATH)
	return _data


static func section(section_name: String) -> Dictionary:
	return data().get(section_name, {})


static func color(values: Array) -> Color:
	var alpha := float(values[3]) if values.size() > 3 else 1.0
	return Color(float(values[0]), float(values[1]), float(values[2]), alpha)
