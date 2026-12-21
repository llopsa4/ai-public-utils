extends SceneTree
## D39: the save file and the title. Round-trips every field, sets an unreadable save aside as .bak,
## counts a run still in progress as a link drop (keeping its Salvage), erases the save on New game
## and checks the title's Continue, New game and its confirmation. It writes only to a test file under
## user://, never the player's save.

const SaveGame := preload("res://src/game/save_game.gd")
const TEST_SAVE := "user://save_test.json"
const TITLE := "res://src/game/title.tscn"

var _failures := 0
var _run: Node


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	SaveGame.path = TEST_SAVE
	SaveGame.erase()
	_run = root.get_node_or_null("RunState")
	if _run == null:
		push_error("The RunState autoload is missing.")
		quit(1)
		return
	_check_round_trip()
	_check_unreadable_files()
	_check_autosave_gate()
	_check_run_flag_and_link_drop()
	await _check_title_without_save()
	await _check_title_with_save()
	SaveGame.erase()
	if _failures > 0:
		quit(1)
		return
	print("Downlink save test passed.")
	quit()


func _check_round_trip() -> void:
	_run.reset_progress()
	_run.autosave = true
	_run.run_count = 4
	_run.rooms_cleared_total = 19
	_run.unlock("route_choice")
	_run.unlock("autocannon")
	_run.hear_line("turret")
	_run.hear_line("canyons_clear")
	_run.salvage = 312
	_run.fabricator = {"hull": 2, "dash": 1}
	_run.run_in_progress = false
	_check(_run.save() and FileAccess.file_exists(TEST_SAVE), "a save writes the file")
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	_check(int(file["version"]) == SaveGame.VERSION, "the file carries its version")
	_run.reset_progress()
	_check(_run.run_count == 0 and _run.salvage == 0 and _run.unlocks.is_empty() and _run.fabricator.is_empty(),
		"reset clears the progress")
	_check(_run.load_save(), "the save loads")
	_check(_run.run_count == 4 and _run.rooms_cleared_total == 19 and _run.salvage == 312,
		"the counts survive a round trip")
	_check(_run.unlocks == {"route_choice": true, "autocannon": true}, "unlocks survive: %s" % _run.unlocks)
	_check(_run.lines_heard == {"turret": true, "canyons_clear": true}, "heard lines survive: %s" % _run.lines_heard)
	_check(_run.fabricator == {"hull": 2, "dash": 1}, "Fabricator ranks survive: %s" % _run.fabricator)
	_check(not _run.run_in_progress and not _run.link_dropped, "a finished run is no link drop")
	_check(not _run.hear_line("turret"), "a heard line stays heard after loading")


func _check_unreadable_files() -> void:
	var backup := TEST_SAVE + ".bak"
	_run.reset_progress()
	_run.salvage = 50
	var bad_files := {
		"garbage": "this is not json {",
		"a list": "[1, 2, 3]",
		"a newer version": '{"version": 99, "run_count": 1}',
		"a missing field": '{"version": 1, "run_count": 1}',
		"a wrong type": '{"version": 1, "run_count": "x", "rooms_cleared": 0, "salvage": 0, "unlocks": [], '
			+ '"lines_heard": [], "fabricator": {}, "run_in_progress": false}',
	}
	for label: String in bad_files:
		SaveGame.erase()
		var file := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
		file.store_string(bad_files[label])
		file.close()
		_check(not _run.load_save() and _run.salvage == 50, "%s is not loaded and changes nothing" % label)
		_check(not FileAccess.file_exists(TEST_SAVE) and FileAccess.file_exists(backup),
			"%s is kept as .bak" % label)
		_check(FileAccess.get_file_as_string(backup) == bad_files[label], "%s .bak keeps the bytes" % label)
	_run.autosave = true
	_check(_run.save() and not SaveGame.read().is_empty(), "a fresh save starts after a .bak")
	_check(FileAccess.file_exists(backup), "the .bak stays beside the fresh save")
	_run.reset_progress()


func _check_autosave_gate() -> void:
	SaveGame.erase()
	_run.reset_progress()
	_run.autosave = false
	_run.begin_room()
	_run.room_cleared()
	_run.end_run()
	_check(not SaveGame.exists(), "nothing is written until saving is turned on")


func _check_run_flag_and_link_drop() -> void:
	SaveGame.erase()
	_run.reset_progress()
	_run.autosave = true
	_run.begin_room()
	_check(_run.run_count == 1 and _run.run_in_progress and SaveGame.read()["run_in_progress"],
		"starting a run saves it as in progress")
	_run.room_cleared()
	_run.room_cleared()
	_check(SaveGame.read()["rooms_cleared"] == 2, "each room clear is saved")
	_run.add_salvage(40)
	# The player quits here: the last clear's Salvage is on disk and the flag is still set.
	_check(SaveGame.read()["salvage"] == 0, "Salvage since the last save is not yet on disk")
	_run.save()
	_check(SaveGame.read()["salvage"] == 40, "a save keeps the Salvage")
	_run.reset_progress()
	_check(_run.load_save(), "a save with a run in progress loads")
	_check(_run.link_dropped and not _run.run_in_progress, "the run in progress counts as a link drop")
	_check(_run.salvage == 40 and _run.rooms_cleared_total == 2 and _run.run_count == 1,
		"a link drop keeps Salvage, rooms cleared and the run count")
	_check(not SaveGame.read()["run_in_progress"], "the link drop is saved, so it counts once")
	_run.reset_progress()
	_run.load_save()
	_check(not _run.link_dropped, "a second load is no link drop")
	_run.begin_room()
	_run.end_run()
	_check(not SaveGame.read()["run_in_progress"] and SaveGame.read()["run_count"] == 2,
		"ending a run clears its flag")
	# New game.
	_run.new_game()
	_check(not SaveGame.exists() and _run.salvage == 0 and _run.run_count == 0 and _run.rooms_cleared_total == 0,
		"New game erases the save and the progress")


func _check_title_without_save() -> void:
	SaveGame.erase()
	_run.reset_progress()
	_run.autosave = false
	_check(change_scene_to_file(TITLE) == OK, "the title opens")
	await scene_changed
	var title := current_scene
	_check(title.get_node("%Primary").text == "New game", "no save: the primary button is New game")
	_check(not title.get_node("%NewGame").visible, "no save: there is no second New game button")
	title.get_node("%Primary").pressed.emit()
	await scene_changed
	_check(_run.autosave and _run.run_count == 1 and SaveGame.read()["run_in_progress"],
		"New game without a save starts run 1 with saving on")


func _check_title_with_save() -> void:
	SaveGame.erase()
	_run.reset_progress()
	_run.autosave = true
	_run.run_count = 3
	_run.rooms_cleared_total = 12
	_run.salvage = 77
	_run.run_in_progress = true
	_run.save()
	_run.reset_progress()
	_run.autosave = false
	_check(change_scene_to_file(TITLE) == OK, "the title opens with a save")
	await scene_changed
	var title := current_scene
	var primary: Button = title.get_node("%Primary")
	var new_game: Button = title.get_node("%NewGame")
	var confirm: Control = title.get_node("%Confirm")
	_check(primary.text == "Continue" and new_game.visible and new_game.text == "New game",
		"a save: the title offers Continue and New game")
	_check(root.gui_get_focus_owner() == primary, "Continue has keyboard focus")
	new_game.pressed.emit()
	_check(confirm.visible and not primary.is_visible_in_tree() and SaveGame.exists(),
		"New game asks before erasing and erases nothing yet")
	_check(root.gui_get_focus_owner() == title.get_node("%Cancel"), "Cancel has keyboard focus")
	title.get_node("%Cancel").pressed.emit()
	_check(not confirm.visible and primary.is_visible_in_tree() and SaveGame.read()["salvage"] == 77,
		"Cancel keeps the save")
	primary.pressed.emit()
	_check(_run.salvage == 77 and _run.link_dropped and _run.rooms_cleared_total == 12 and _run.autosave,
		"Continue loads the save; the run left in progress was a link drop")
	await scene_changed
	_check(current_scene.scene_file_path == "res://src/base/base.tscn" and _run.run_count == 3 and _run.salvage == 77,
		"Continue lands at the base after a run, with the Salvage kept")
	# Back at the title: New game, confirmed, erases the old save before the new run saves its own.
	_run.autosave = true
	_check(change_scene_to_file(TITLE) == OK, "the title opens again")
	await scene_changed
	title = current_scene
	title.get_node("%NewGame").pressed.emit()
	title.get_node("%Erase").pressed.emit()
	_check(_run.salvage == 0 and _run.rooms_cleared_total == 0, "Erase starts over with no progress")
	await scene_changed
	var saved := SaveGame.read()
	_check(saved["salvage"] == 0 and saved["rooms_cleared"] == 0 and saved["run_count"] == 1,
		"the old save is gone and the new game saves its own")


func _check(condition: bool, label: String) -> void:
	if condition:
		return
	_failures += 1
	push_error("FAILED: " + label)
