extends RefCounted

const DEFAULT_PATH := "user://lp3d4-profile.cfg"

var waves_survived := 0
var _path: String


func _init(path := DEFAULT_PATH) -> void:
	_path = path
	if not _path.is_empty() and FileAccess.file_exists(_path):
		var config := ConfigFile.new()
		if config.load(_path) == OK:
			waves_survived = int(config.get_value("milestones", "waves_survived", 0))


func record_wave(number: int) -> void:
	if number <= waves_survived:
		return
	waves_survived = number
	if _path.is_empty():
		return
	var config := ConfigFile.new()
	config.set_value("milestones", "waves_survived", waves_survived)
	var result := config.save(_path)
	if result != OK:
		push_warning("Could not save Last Perimeter milestones: %s" % error_string(result))
