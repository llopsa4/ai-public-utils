extends RefCounted
## Reads data/weapons.json once and hands out its sections and items (DESIGN §9 and §12).

const PATH := "res://data/weapons.json"

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_data = parsed
		else:
			push_error("Cannot read weapon settings from " + PATH)
	return _data


static func section(section_name: String) -> Dictionary:
	return data().get(section_name, {})


static func item(item_name: String) -> Dictionary:
	return (data()["items"] as Dictionary).get(item_name, {})


static func color(values: Array) -> Color:
	var alpha := float(values[3]) if values.size() > 3 else 1.0
	return Color(float(values[0]), float(values[1]), float(values[2]), alpha)
