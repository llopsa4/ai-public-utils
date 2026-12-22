extends SceneTree
## D9: the radio briefing. The dialogue file format and the opening briefing's content, the
## typewriter, the mouth frames, advancing and skipping through the named actions, the room pause and
## its release, and the box's layout at 1080p. D31: Ines's run lines, their files and their triggers in
## live rooms (each enemy debut, the autocannon, the first route choice and "Canyons clear"), each
## once per session. Headless. Run with a window and an absolute directory
## after `--` to also save a 1920×1080 capture of the briefing.

const WindowCapture := preload("res://tests/window_capture.gd")
const Console := preload("res://art/ui/console.gd")

const DialogueData := preload("res://src/dialogue/dialogue_data.gd")
const OPENING := "res://data/dialogue/opening.json"
const Damage := preload("res://src/combat/damage.gd")
const Hull := preload("res://src/combat/hull.gd")
const MISSION := "res://src/game/mission.tscn"
const RUN_LINES := ["route_choice", "autocannon", "turret", "interceptor", "gunship", "canyons_clear"]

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
	await _test_layout()
	await _test_run_line_files()
	await _capture()
	await _test_run_lines()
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
	var panel: PanelContainer = box.get_node("Panel")
	var portrait: Control = box.get_node("%Portrait")
	var speaker: Label = box.get_node("%Speaker")
	var body: Label = box.get_node("%Body")
	var hint: Label = box.get_node("%Controls")
	for index in range(box.data["lines"].size()):
		box.advance()
		await process_frame
		await process_frame
		_check(body.get_line_count() > 0 and body.get_line_count() == body.get_visible_line_count(),
			"briefing line %d fits without clipping" % (index + 1))
		var panel_rect := panel.get_global_rect()
		for control: Control in [portrait, speaker, body, hint]:
			_check(panel_rect.encloses(control.get_global_rect()), "%s fits inside the panel" % control.name)
		_check(not portrait.get_global_rect().intersects(body.get_global_rect())
			and not speaker.get_global_rect().intersects(body.get_global_rect())
			and not body.get_global_rect().intersects(hint.get_global_rect()), "the briefing content stays separate")
		for area: Vector2 in [Vector2(1280, 800), Vector2(1920, 1080)]:
			_check(Console.fit_rect(area, Console.GRID).encloses(Console.window_rect(panel_rect, area)),
				"briefing line %d fits the %dx%d feed" % [index + 1, area.x, area.y])
		if index + 1 < box.data["lines"].size():
			box.advance()
	box.skip()


# --- Ines's run lines (D31) ----------------------------------------------------------------------

## Each run line file loads, holds one or two of Ines's lines, and every line fits the box.
func _test_run_line_files() -> void:
	var body: Label = box.get_node("%Body")
	for id: String in RUN_LINES:
		var path := "res://data/dialogue/%s.json" % id
		var data := DialogueData.load_file(path)
		var lines: Array = data.get("lines", [])
		var by_ines := true
		for line: Dictionary in lines:
			by_ines = by_ines and line["speaker"] == "ines"
		_check(data.get("id") == id and lines.size() >= 1 and lines.size() <= 2 and by_ines,
			"the %s run line is one or two lines by Ines" % id)
		if data.is_empty():
			continue
		box.play(data)
		var fits := true
		for index in range(lines.size()):
			box.advance()
			await process_frame
			await process_frame
			fits = fits and body.get_line_count() > 0 and body.get_line_count() == body.get_visible_line_count()
			if index + 1 < lines.size():
				box.advance()
		_check(fits, "the %s run line fits the box without clipping" % id)
		box.skip()
	for _step in range(6):
		await physics_frame


## Plays rooms reached through a beacon and checks which line opens in each.
func _test_run_lines() -> void:
	var run: Node = root.get_node("RunState")
	await _open_room(run, 3)
	var line: String = await _next_line()
	_check(line == "turret", "the first turrets bring the turret line (room 3)")
	_check(paused and run.lines_heard.has("turret"), "a run line pauses the room and is marked heard")
	await _skip_line()
	_check(not paused, "the room runs again after the line")

	await _open_room(run, 3)
	line = await _next_line()
	_check(line == "", "the turret line plays once per session")

	await _open_room(run, 5, ["ravager"])
	line = await _next_line()
	_check(line == "autocannon", "the first room with the autocannon brings the swap line")
	var expected: Array = DialogueData.load_file("res://data/dialogue/autocannon.json")["lines"].duplicate()
	expected.append_array(DialogueData.load_file("res://data/dialogue/interceptor.json")["lines"])
	_check(_box().data["lines"] == expected, "lines due together (autocannon, then interceptor) play as one dialogue")
	await _skip_line()

	await _open_room(run, 4)
	line = await _next_line()
	_check(line == "", "room 4's turrets are no longer a debut")
	_destroy_all()
	for step in range(240):
		await physics_frame
		if _flow().beacon != null:
			break
	line = await _next_line()
	_check(line == "route_choice" and _flow().beacons.size() == 2,
		"the first two lit beacons bring the route choice line")
	await _skip_line()
	_check(not paused and _flow().beacon != null, "the beacons stay lit after the line")

	await _open_room(run, 7)
	line = await _next_line()
	_check(line == "gunship", "the first gunship brings the gunship line (room 7)")
	await _skip_line()
	_destroy_all()
	for step in range(240):
		await physics_frame
		if _flow().wave_index == 1:
			break
	line = await _next_line()
	_check(_flow().wave_index == 1 and line == "", "the finale's second wave brings no repeat")
	_destroy_all()
	var result: Control = current_scene.get_node("Result")
	line = await _next_line(240)
	_check(line == "canyons_clear" and not result.visible,
		"clearing room 7 brings the Canyons clear line before the end screen")
	await _skip_line()
	_check(result.visible and result.get_node("%Title").text == "Canyons clear",
		"the Canyons clear screen follows the line")
	var heard: Array = run.lines_heard.keys()
	heard.sort()
	var all_lines: Array = RUN_LINES.duplicate()
	all_lines.sort()
	_check(heard == all_lines, "every run line has played once")
	paused = false


## Opens room `number` as if reached through a beacon, carrying `weapons`.
func _open_room(run: Node, number: int, weapons: Array[String] = []) -> void:
	for _step in range(6):
		await physics_frame
	paused = false
	run.run_count = maxi(run.run_count, 1)
	run.room_index = number - 1
	run.set("_next_room_pending", true)
	run.carried_hull = -1.0
	run.upgrades_taken.clear()
	run.weapons_taken.assign(weapons)
	if change_scene_to_file(MISSION) != OK:
		_fail("Could not load the mission scene.")
		return
	await scene_changed


## The id of the next dialogue the room's box opens within `frames` frames, or "" if none.
func _next_line(frames := 30) -> String:
	for _frame in range(frames):
		await process_frame
		if _box().is_open():
			return String(_box().data["id"])
	return ""


func _skip_line() -> void:
	_box().skip()
	for _step in range(6):
		await physics_frame


func _destroy_all() -> void:
	for enemy in current_scene.get_node("RoomViewport/CanyonRoom/Enemies").get_children():
		var hull := Hull.of(enemy)
		if hull != null and hull.is_alive():
			hull.take_damage(Damage.new(hull.max_hull))


func _box() -> Control:
	return current_scene.get_node("Briefing")


func _flow() -> Node:
	return current_scene.get_node("RoomFlow")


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
	_check(WindowCapture.save(root, path) == OK, "saved " + path)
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
