extends SceneTree
## Radio calls (S14): the dialogue file is valid, the call pauses the game, text types out,
## Accept finishes a line and then moves on, Skip ends the call, a call can resume from a saved
## line, and the trigger plays the call once.

const Controls := preload("res://src/player/controls.gd")
const Dialogue := preload("res://src/comms/dialogue_data.gd")
const RadioCall := preload("res://src/comms/radio_call.gd")
const CallTrigger := preload("res://src/comms/call_trigger.gd")

var _failures: Array[String] = []
var _finished: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Controls.register_defaults()
	_test_data()
	await _test_call_flow()
	await _test_skip_and_resume()
	await _test_input()
	await _test_trigger()
	if _failures.is_empty():
		print("Red Earth comms test passed.")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _screen() -> RadioCall:
	var existing := get_first_node_in_group("radio_call")
	if existing != null:
		existing.free()
	var screen := RadioCall.new()
	root.add_child(screen)
	_finished.clear()
	screen.finished.connect(func(id: String, skipped: bool) -> void: _finished.append([id, skipped]))
	return screen


func _test_data() -> void:
	var data := Dialogue.load_file()
	_check(data.problems().is_empty(), "The dialogue file has problems: %s" % ", ".join(data.problems()))
	_check(data.has_call("rice_store"), "The slice has the rice_store call.")
	var call: Dictionary = data.call_data("rice_store")
	_check((call["lines"] as Array).size() == 4, "The rice_store call has four lines.")
	_check(not str(call["frequency"]).is_empty(), "The call shows a radio frequency.")
	for line: Dictionary in call["lines"]:
		for character in str(line["text"]):
			_check(character.unicode_at(0) < 128, "Line text is plain ASCII (DESIGN §16): " + str(line["text"]))


func _test_call_flow() -> void:
	var screen := _screen()
	await process_frame
	_check(not screen.active and not paused, "Nothing shows before a call starts.")
	_check(not screen.start("nonexistent"), "An unknown call does not start.")
	_check(screen.start("rice_store"), "The rice_store call starts.")
	_check(paused and screen.active, "A call pauses the game.")
	_check(not screen.start("rice_store"), "A call cannot start while another runs.")
	_check(screen.typed_count() == 0, "A line starts with no text typed.")
	screen.tick(0.25)
	var partial := screen.typed_count()
	_check(partial > 0 and partial < screen.line_text().length(), "Text types out over time.")
	screen.tick(0.25)
	_check(screen.typed_count() > partial, "Typing continues as time passes.")
	screen.advance()
	_check(screen.line_done() and screen.line_index == 0, "Accept first finishes the line being typed.")
	screen.advance()
	_check(screen.line_index == 1 and screen.typed_count() == 0, "Accept again moves to the next line.")
	screen.advance()
	screen.advance()
	screen.advance()
	_check(screen.line_index == 2 and screen.active, "Skipping typing does not skip lines.")
	screen.advance()
	screen.advance()
	_check(screen.line_index == 3, "The last line is reached.")
	screen.advance()
	_check(not screen.active and not paused, "Accepting the last line ends the call and resumes the game.")
	_check(_finished == [["rice_store", false]], "The call reports that it finished, not skipped.")
	_check(screen.has_played("rice_store"), "A finished call counts as played.")
	_check(screen.progress().is_empty(), "No progress is saved when no call runs.")


func _test_skip_and_resume() -> void:
	var screen := _screen()
	paused = true
	screen.start("rice_store")
	screen.advance()
	screen.advance()
	_check(screen.progress() == {"call": "rice_store", "line": 1}, "Progress names the call and line.")
	screen.skip()
	_check(not screen.active and paused, "Skip ends the call and keeps a pause that was already on.")
	_check(_finished == [["rice_store", true]], "Skip reports skipped.")
	_check(screen.has_played("rice_store"), "A skipped call counts as played.")
	paused = false

	var other := _screen()
	_check(other.start("rice_store", 2), "A call resumes from a saved line.")
	_check(other.line_index == 2 and other.line_text().begins_with("..."), "The resumed call starts on the saved line.")
	other.skip()
	other.restore_played(["rice_store"])
	_check(other.has_played("rice_store") and other.played_calls() == ["rice_store"], "Played calls are restored.")
	other.restore_played([])
	_check(not other.has_played("rice_store"), "Restoring an empty list clears played calls.")
	await process_frame


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)


func _test_input() -> void:
	var screen := _screen()
	screen.start("rice_store")
	_key(KEY_SPACE)
	await process_frame
	_check(screen.line_done(), "Space finishes the line.")
	_key(KEY_SPACE)
	await process_frame
	_check(screen.line_index == 1, "Space moves to the next line.")
	_key(KEY_ESCAPE)
	await process_frame
	_check(not screen.active and _finished == [["rice_store", true]], "Escape skips the call.")
	_check(not paused, "Escape resumes the game.")


func _test_trigger() -> void:
	var screen := _screen()
	var trigger := CallTrigger.new()
	trigger.call_id = "rice_store"
	trigger.radius = 3.0
	root.add_child(trigger)
	trigger.global_position = Vector3(34.0, -4.0, -76.0)
	_check(not trigger.check(Vector3(34.0, -4.0, -70.0)) and not screen.active, "Outside the radius the call does not start.")
	_check(trigger.check(Vector3(34.0, -4.0, -74.0)) and screen.active, "Inside the radius the call starts.")
	screen.skip()
	_check(not trigger.check(Vector3(34.0, -4.0, -76.0)) and not screen.active, "The trigger fires once.")

	var again := CallTrigger.new()
	root.add_child(again)
	again.global_position = trigger.global_position
	_check(not again.check(trigger.global_position) and not screen.active, "A call that has played does not play again.")
	await process_frame
