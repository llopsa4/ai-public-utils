extends WorldEnvironment

const PRESETS_PATH := "res://data/fog.json"

@export_enum("jungle", "tunnel") var starting_preset: String = "jungle"

var _presets: Dictionary


func _ready() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PRESETS_PATH))
	if data is not Dictionary:
		push_error("Cannot read fog presets from " + PRESETS_PATH)
		return
	_presets = data
	environment = environment.duplicate()
	apply_preset(starting_preset)


func apply_preset(preset_name: String) -> bool:
	var preset: Dictionary = _presets.get(preset_name, {})
	if preset.is_empty():
		return false
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Color.html(preset["color"])
	environment.fog_depth_begin = preset["begin"]
	environment.fog_depth_end = preset["end"]
	environment.fog_density = preset["density"]
	return true
