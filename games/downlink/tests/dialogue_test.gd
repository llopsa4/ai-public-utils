extends SceneTree
## D9: the radio briefing. The dialogue file format and the opening briefing's content, the
## typewriter, the mouth frames, advancing and skipping through the named actions, the room pause and
## its release, and the box's layout at 1080p. Headless. Run with a window and an absolute directory
## after `--` to also save a 1920×1080 capture of the briefing.

const DialogueData := preload("res://src/dialogue/dialogue_data.gd")
const OPENING := "res://data/dialogue/opening.json"

var box: Control
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_format()
	if change_scene_to_file("res://src/main.tscn") != OK:
		_fail("Could not load the main scene.")
		_finish()
		return
	await scene_changed
	box = current_scene.get_node("Briefing")
	_test_starts_with_room()
	await _test_typewriter_and_mouth()
	await _test_advance_and_close()
	await _test_skip()
	_test_layout()
	await _capture()
	_finish()


# --- the file format -----------------------------------------------------------------------------

func _test_format() -> void:
	var data := DialogueData.load_file(OPENING)
	_check(not data.is_empty(), "the opening briefing loads and validates")
	var lines: Array = data.get("lines", [])
	_check(lines.size() >= 2 and lines.size() <= 3, "the briefing has two or three lines (%d)" % lines.size())
	var named := true
	for line: Dictionary in lines:
		named = named and data["speakers"].has(line["speaker"]) and DialogueData.MOODS.has(line["mood"])
	_check(named, "every line has a known speaker and mood")
	_check(data["speakers"]["ines"]["name"] == "Ines Varga", "the operator is Ines Varga")
	_check(DialogueData.validate({}).size() > 0, "an empty dialogue is invalid")
	var broken := {"id": "x", "speakers": {"a": {"name": "A"}}, "lines": [{"speaker": "b", "mood": "sulking", "text": " "}]}
	_check(DialogueData.validate(broken).size() == 3, "an unknown speaker, mood and empty text are all caught")
	_check(DialogueData.portrait_path("ines", "worried", true) == "res://art/portraits/ines/ines_worried_open.png",
			"portrait files follow art/STYLE.md")
	var Controls := load("res://src/input/controls.gd")
	_check(Controls.defaults().has("dialogue_advance") and Controls.defaults().has("dialogue_skip"),
			"the controls table defines dialogue_advance and dialogue_skip")


# --- the box -------------------------------------------------------------------------------------

func _test_starts_with_room() -> void:
	_check(box.is_open() and paused, "the briefing opens with the room and pauses it")
	_check(box.line_index == 0 and box.speaker_name() == "Ines Varga", "it starts on the first line, spoken by Ines")


func _test_typewriter_and_mouth() -> void:
	_check(box.visible_count() < box.current_text().length(), "the text is still being typed")
	var seen_open := false
	var seen_closed := false
	var last: int = box.visible_count()
	var grows := true
	for _frame in range(40):
		await process_frame
		var count: int = box.visible_count()
		grows = grows and count >= last
		last = count
		if box.is_typing():
			seen_open = seen_open or box.mouth_open()
			seen_closed = seen_closed or not box.mouth_open()
	_check(grows and last > 0, "the typewriter reveals more characters over time")
	_check(seen_open and seen_closed, "the mouth alternates open and closed while typing")
	_check(box.frame_name() in ["neutral_open", "neutral_closed"], "the frame follows the line's mood (%s)" % box.frame_name())
	box.advance()
	_check(not box.is_typing() and box.visible_count() == box.current_text().length(),
			"advance finishes the line being typed")
	_check(box.line_index == 0 and box.frame_name() == "neutral_closed", "the mouth rests closed once the line is done")


func _test_advance_and_close() -> void:
	_press("dialogue_advance")
	_check(box.line_index == 1, "the advance action moves to the second line")
	_check(box.is_typing() and box.visible_count() < 5, "the new line starts typing from the beginning")
	box.advance()
	_press("dialogue_advance")
	_check(box.line_index == 2 and box.current_line()["mood"] == "worried", "the third line is worried")
	box.advance()
	_check(box.frame_name() == "worried_closed", "the worried frame is used")
	var result := []
	box.finished.connect(func(skipped: bool) -> void: result.append(skipped))
	_press("dialogue_advance")
	_check(not box.is_open() and not box.visible, "advancing past the last line closes the box")
	_check(paused, "the room stays paused for a moment after closing")
	for _step in range(6):
		await physics_frame
	_check(not paused and result == [false], "the room runs again, and `finished` reports a normal end")


func _test_skip() -> void:
	_check(box.play_file(OPENING) and paused, "the briefing can be played again")
	box.advance()
	var result := []
	box.finished.connect(func(skipped: bool) -> void: result.append(skipped))
	_press("dialogue_skip")
	_check(not box.is_open(), "the skip action closes the whole briefing")
	for _step in range(6):
		await physics_frame
	_check(not paused and result == [true], "the room runs again, and `finished` reports a skip")
	_check(not box.play({}), "empty dialogue data is refused")
	_check(not paused, "a refused dialogue leaves the room running")
	# A box opened while something else already paused the tree leaves the pause alone.
	paused = true
	box.play_file(OPENING)
	box.skip()
	for _step in range(6):
		await physics_frame
	_check(paused, "a box does not unpause a tree it did not pause")
	paused = false


func _test_layout() -> void:
	box.play_file(OPENING)
	var area := Vector2(1920, 1080)
	var panel: Rect2 = box.panel_rect(area)
	var portrait: Rect2 = box.portrait_rect(area)
	var text: Rect2 = box.text_rect(area)
	_check(Rect2(Vector2.ZERO, area).encloses(panel), "the panel fits inside a 1080p window")
	_check(panel.encloses(portrait) and panel.encloses(text), "the portrait and text sit inside the panel")
	_check(not portrait.intersects(text), "the portrait and text do not overlap")
	_check(portrait.size.x >= 200.0 and text.size.x >= 800.0, "the portrait and text are large enough to read")
	var small: Rect2 = box.panel_rect(Vector2(1280, 720))
	_check(Rect2(Vector2.ZERO, Vector2(1280, 720)).encloses(small), "the panel also fits a 720p window")
	box.skip()


# --- capture -------------------------------------------------------------------------------------

func _capture() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 1 or DirAccess.make_dir_recursive_absolute(arguments[0]) != OK:
		_fail("Pass a writable absolute capture directory after --.")
		return
	for step in range(10):
		await physics_frame  # let the previous skip release the pause
	box.play_file(OPENING)
	box.advance()
	root.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
	for frame in range(20):
		await RenderingServer.frame_post_draw
	var path: String = arguments[0].path_join("briefing-%dx%d.png" % [root.size.x, root.size.y])
	_check(root.get_texture().get_image().save_png(path) == OK, "saved " + path)
	box.skip()


# --- helpers -------------------------------------------------------------------------------------

## Sends a named action to the box the way the engine would.
func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		failures += 1
		push_error("FAIL " + label)


func _fail(message: String) -> void:
	failures += 1
	push_error(message)


func _finish() -> void:
	if failures == 0:
		print("Downlink dialogue test passed.")
		quit()
	else:
		push_error("Downlink dialogue test: %d failure(s)." % failures)
		quit(1)
