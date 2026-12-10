class_name SaveSlots
extends RefCounted
## The three save slots on disk: `user://saves/slot_<n>.json` (%APPDATA%/Platform/saves in the
## export). Writes go to a temporary file first and then replace the slot, so a crash mid-write
## never leaves a half file. A slot that exists but is refused (older format, broken JSON) is kept
## aside as `slot_<n>.json.bad` before anything overwrites it.
##
## Which slot the game plays: `selected` (set by the slot select, P16) or, for a cold start that skips the menus,
## the command line `-- --slot n`. No slot means nothing is saved.

enum Status { EMPTY, OK, REFUSED }

const COUNT := 3
const ARG := "--slot"

## Folder of the slot files; tests point it elsewhere.
static var directory := "user://saves"
## The slot chosen for the next game, 0 for none (then the command line decides).
static var selected := 0


static func path(slot: int) -> String:
	return directory.path_join("slot_%d.json" % slot)


static func valid(slot: int) -> bool:
	return slot >= 1 and slot <= COUNT


## The slot the starting game plays, 0 for none.
static func chosen() -> int:
	if valid(selected):
		return selected
	var args := OS.get_cmdline_user_args()
	var i := args.find(ARG)
	if i >= 0 and i + 1 < args.size() and args[i + 1].is_valid_int() and valid(int(args[i + 1])):
		return int(args[i + 1])
	return 0


static func status(slot: int) -> Status:
	if not FileAccess.file_exists(path(slot)):
		return Status.EMPTY
	return Status.OK if load_slot(slot) != null else Status.REFUSED


## The saved game, or null when the slot is empty or refused.
static func load_slot(slot: int) -> SaveGame:
	if not valid(slot) or not FileAccess.file_exists(path(slot)):
		return null
	var text := FileAccess.get_file_as_string(path(slot))
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	return SaveGame.from_dict(json.data)


static func write(slot: int, save: SaveGame) -> bool:
	if not valid(slot):
		return false
	DirAccess.make_dir_recursive_absolute(directory)
	var target := path(slot)
	if FileAccess.file_exists(target) and load_slot(slot) == null:
		DirAccess.copy_absolute(target, target + ".bad")
	var temp := target + ".tmp"
	var f := FileAccess.open(temp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(save.to_dict(), "\t"))
	f.close()
	return DirAccess.rename_absolute(temp, target) == OK


static func delete(slot: int) -> bool:
	if not valid(slot) or not FileAccess.file_exists(path(slot)):
		return false
	return DirAccess.remove_absolute(path(slot)) == OK
