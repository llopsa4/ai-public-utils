extends RefCounted
## The local slice checkpoint. Replace the previous file only after the new data is written.

const PATH := "user://slice-checkpoint.cfg"
const VERSION := 1


static func read(path: String) -> Dictionary:
	var file := ConfigFile.new()
	if file.load(path) != OK or file.get_value("slice", "version", 0) != VERSION:
		return {}
	var state: Variant = file.get_value("slice", "checkpoint", {})
	if not state is Dictionary or state.get("id") not in ["CP0", "CP1", "CP2"]:
		return {}
	if state["id"] == "CP1" and state.get("entry") not in ["gate", "east", "west"]:
		return {}
	for field: String in ["record", "guards", "ammo"]:
		if not state.get(field, {}) is Dictionary:
			return {}
	for field: String in ["collected", "played_calls"]:
		if not state.get(field, []) is Array:
			return {}
	return state


static func write(path: String, state: Dictionary) -> Error:
	var file := ConfigFile.new()
	file.set_value("slice", "version", VERSION)
	file.set_value("slice", "checkpoint", state)
	var pending := "%s.%d.tmp" % [path, OS.get_process_id()]
	var result := file.save(pending)
	if result == OK:
		result = DirAccess.rename_absolute(ProjectSettings.globalize_path(pending),
			ProjectSettings.globalize_path(path))
		if result != OK:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(pending))
	return result
