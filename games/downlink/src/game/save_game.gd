extends RefCounted
## The save file (D39, DESIGN §19 *Saving*): one versioned JSON in `user://`. It holds the run count,
## rooms cleared, unlock ids, Ines's heard lines, Salvage, Fabricator ranks and the run-in-progress flag.
## This class only reads, validates and writes the file; RunState owns what goes in it.
## A file that cannot be read is renamed to `.bak` (replacing an older one) and counts as no save.
## Tests point `path` at a temp file and never touch the player's save.

const VERSION := 1
const DEFAULT_PATH := "user://save.json"

static var path := DEFAULT_PATH


static func exists() -> bool:
	return FileAccess.file_exists(path)


## The saved data, or an empty dictionary when there is no save or it cannot be read (in which case the
## file is kept as `.bak`).
static func read() -> Dictionary:
	if not exists():
		return {}
	var json := JSON.new()
	var data := {}
	if json.parse(FileAccess.get_file_as_string(path)) == OK:
		data = _validated(json.data)
	if data.is_empty():
		_keep_backup()
	return data


## Writes `data` (the fields below, without the version) through a temp file, so a crash mid-write
## leaves the old save whole. True when the file was written.
static func write(data: Dictionary) -> bool:
	var body := data.duplicate()
	body["version"] = VERSION
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		push_error("Downlink could not write its save (error %d)." % FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify(body, "\t"))
	file.close()
	if exists():
		DirAccess.remove_absolute(path)
	var error := DirAccess.rename_absolute(temp, path)
	if error != OK:
		push_error("Downlink could not finish its save (error %d)." % error)
	return error == OK


## Deletes the save and its `.bak`.
static func erase() -> void:
	for file in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)


## The file as a clean dictionary, or empty if it is not a version-1 save with every field the right type.
static func _validated(parsed: Variant) -> Dictionary:
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var raw: Dictionary = parsed
	if not _is_count(raw.get("version")) or int(raw["version"]) != VERSION:
		return {}
	var data := {}
	for key: String in ["run_count", "rooms_cleared", "salvage"]:
		if not _is_count(raw.get(key)):
			return {}
		data[key] = int(raw[key])
	for key: String in ["unlocks", "lines_heard"]:
		if typeof(raw.get(key)) != TYPE_ARRAY:
			return {}
		var ids: Array[String] = []
		for id: Variant in raw[key]:
			if typeof(id) != TYPE_STRING:
				return {}
			ids.append(id)
		data[key] = ids
	if typeof(raw.get("fabricator")) != TYPE_DICTIONARY:
		return {}
	var ranks := {}
	for track: Variant in raw["fabricator"]:
		if typeof(track) != TYPE_STRING or not _is_count(raw["fabricator"][track]):
			return {}
		ranks[track] = int(raw["fabricator"][track])
	data["fabricator"] = ranks
	if typeof(raw.get("run_in_progress")) != TYPE_BOOL:
		return {}
	data["run_in_progress"] = raw["run_in_progress"]
	return data


static func _is_count(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and value >= 0 and value == floorf(value)


static func _keep_backup() -> void:
	var backup := path + ".bak"
	if FileAccess.file_exists(backup):
		DirAccess.remove_absolute(backup)
	DirAccess.rename_absolute(path, backup)
