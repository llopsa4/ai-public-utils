class_name SaveGame
extends RefCounted
## Plain-data saves (DESIGN §18): one JSON file per slot holding named sections, one per system
## (calendar now; structures, units, resources and so on as their units land). A section is
## whatever the owning system's to_dict() returns, so a save is readable and diffable.
##
## Slot names: "auto_day", "auto_beat" (autosaves) and "manual_1".."manual_N". Manual saves are
## refused while the clock runs (DESIGN §18: "whenever the game is paused").

const VERSION := 1

var dir: String = "user://saves"
var manual_slots: int = 5


func _init(save_dir: String = "", slots: int = 0) -> void:
	var cfg := GameClock.load_cfg()
	if cfg.has("saves"):
		dir = cfg.saves.dir
		manual_slots = int(cfg.saves.manual_slots)
	if save_dir != "":
		dir = save_dir
	if slots > 0:
		manual_slots = slots


func slot_path(slot: String) -> String:
	return "%s/%s.json" % [dir, slot]


func is_valid_slot(slot: String) -> bool:
	if slot == "auto_day" or slot == "auto_beat":
		return true
	if slot.begins_with("manual_") and slot.substr(7).is_valid_int():
		var n := int(slot.substr(7))
		return n >= 1 and n <= manual_slots
	return false


## Writes a save. Returns OK or an Error. The file is written beside the target and renamed, so
## a crash mid-write never leaves a half-written slot.
func write(slot: String, sections: Dictionary, label: String = "") -> int:
	if not is_valid_slot(slot):
		return ERR_INVALID_PARAMETER
	var err := DirAccess.make_dir_recursive_absolute(dir)
	if err != OK:
		return err
	var doc := {"version": VERSION, "label": label, "sections": sections}
	var tmp := slot_path(slot) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(doc, "\t"))
	f.close()
	if FileAccess.file_exists(slot_path(slot)):
		DirAccess.remove_absolute(slot_path(slot))
	return DirAccess.rename_absolute(tmp, slot_path(slot))


## Reads a slot. Returns the sections dictionary, or an empty one if the slot is missing or bad.
func read(slot: String) -> Dictionary:
	var doc := _read_doc(slot)
	return doc.get("sections", {})


func _read_doc(slot: String) -> Dictionary:
	if not is_valid_slot(slot) or not FileAccess.file_exists(slot_path(slot)):
		return {}
	var json := JSON.new()   # parse() reports errors as a code, unlike parse_string() which logs them
	if json.parse(FileAccess.get_file_as_string(slot_path(slot))) != OK:
		return {}
	var parsed = json.data
	if not (parsed is Dictionary) or int(parsed.get("version", 0)) != VERSION or not (parsed.get("sections") is Dictionary):
		return {}
	return parsed


func exists(slot: String) -> bool:
	return not _read_doc(slot).is_empty()


## Slots that hold a readable save, with their label and calendar date, for a load menu.
func list() -> Array:
	var out: Array = []
	var slots: Array = ["auto_day", "auto_beat"]
	for i in range(1, manual_slots + 1):
		slots.append("manual_%d" % i)
	for s in slots:
		var doc := _read_doc(s)
		if not doc.is_empty():
			out.append({"slot": s, "label": doc.get("label", ""), "date": doc.sections.get("calendar", {}).get("date", "")})
	return out


func delete(slot: String) -> void:
	if is_valid_slot(slot) and FileAccess.file_exists(slot_path(slot)):
		DirAccess.remove_absolute(slot_path(slot))
