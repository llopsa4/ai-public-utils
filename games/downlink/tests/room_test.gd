extends SceneTree

const Damage := preload("res://src/combat/damage.gd")
const Hull := preload("res://src/combat/hull.gd")

var _failures := 0
var _capture_directory := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(15.0).timeout.connect(_timed_out)
	if DisplayServer.get_name() != "headless":
		var arguments := OS.get_cmdline_user_args()
		if arguments.size() != 1 or DirAccess.make_dir_recursive_absolute(arguments[0]) != OK:
			push_error("Pass an absolute capture directory after --.")
			quit(1)
			return
		_capture_directory = arguments[0]

	var title_path: String = ProjectSettings.get_setting("application/run/main_scene")
	if change_scene_to_file(title_path) != OK:
		push_error("Could not load the configured title scene.")
		quit(1)
		return
	await scene_changed
	_check(current_scene.get_node("%Title").text == "Downlink", "the game opens on the title")
	_check(root.gui_get_focus_owner() == current_scene.get_node("%Primary"), "Play has keyboard focus")
	_check(current_scene.get_node("%Quit").text == "Quit", "the title offers Quit")
	await _capture("title")

	_press_key(KEY_ENTER)
	await scene_changed
	_check_fresh_room()
	var briefing: Control = current_scene.get_node("Briefing")
	for index in range(briefing.data["lines"].size()):
		_check(briefing.line_index == index, "the briefing reaches line %d" % (index + 1))
		_press_key(KEY_ENTER)
		_press_key(KEY_ENTER)
	await _wait_for_fight()

	var leader := _leader()
	var charge: RefCounted = leader.get_node("Abilities").bar
	charge.spend(2)
	Hull.of(leader).take_damage(Damage.new(25.0))
	var fighters := get_nodes_in_group("fighters")
	for fighter in fighters.slice(0, -1):
		var hull := Hull.of(fighter)
		hull.take_damage(Damage.new(hull.max_hull))
	await physics_frame
	_check(not paused and not _result().visible, "surviving fighters keep the room active")
	var last_hull := Hull.of(fighters.back())
	last_hull.take_damage(Damage.new(last_hull.max_hull))
	await physics_frame
	_check_ending("Room clear")
	await _capture("room-clear")

	_press_key(KEY_ENTER)
	await scene_changed
	_check_fresh_room()
	_press_key(KEY_ESCAPE)
	await _wait_for_fight()
	var leader_hull := Hull.of(_leader())
	leader_hull.take_damage(Damage.new(leader_hull.max_hull))
	await physics_frame
	_check_ending("Link lost")
	await _capture("link-lost")

	_press_key(KEY_ENTER)
	await scene_changed
	_check_fresh_room()
	_press_key(KEY_ESCAPE)
	await _wait_for_fight()
	# All casualties occur in one tick. A dead leader cannot clear the room.
	for fighter in get_nodes_in_group("fighters"):
		var hull := Hull.of(fighter)
		hull.take_damage(Damage.new(hull.max_hull))
	leader_hull = Hull.of(_leader())
	leader_hull.take_damage(Damage.new(leader_hull.max_hull))
	await physics_frame
	_check_ending("Link lost")

	# The result's Quit button must terminate the tree before the next timer.
	if _failures > 0:
		quit(1)
		return
	print("Downlink room test passed.")
	create_timer(0.1).timeout.connect(_quit_failed)
	_result().get_node("%Quit").pressed.emit()


func _check_fresh_room() -> void:
	var briefing: Control = current_scene.get_node("Briefing")
	var leader := _leader()
	_check(paused and briefing.is_open() and briefing.line_index == 0, "a fresh room opens at briefing line one")
	_check(not _result().visible, "the result menu stays hidden until the fight ends")
	_check(get_nodes_in_group("fighters").size() == 3, "a fresh room has all three fighters")
	_check(Hull.of(leader).fraction() == 1.0, "a fresh leader has full hull")
	var charge: RefCounted = leader.get_node("Abilities").bar
	_check(charge.full_segments() == charge.segments, "a fresh leader has full charge")


func _wait_for_fight() -> void:
	for step in range(3):
		await physics_frame
	_check(not paused and not current_scene.get_node("Briefing").is_open(), "closing the briefing starts combat")


func _check_ending(headline: String) -> void:
	var result := _result()
	_check(result.visible and paused, "the ending pauses combat")
	_check(result.get_node("%Title").text == headline, "the ending reads " + headline)
	_check(result.get_node("%Primary").text == "Restart", "the ending offers Restart")
	_check(result.get_node("%Quit").text == "Quit", "the ending offers Quit")
	_check(root.gui_get_focus_owner() == result.get_node("%Primary"), "Restart has keyboard focus")


func _capture(name: String) -> void:
	if _capture_directory.is_empty():
		return
	await RenderingServer.frame_post_draw
	var path := _capture_directory.path_join(name + ".png")
	_check(root.get_texture().get_image().save_png(path) == OK, "saved " + path)


func _leader() -> Node3D:
	return current_scene.get_node("RoomViewport/CanyonRoom/Leader")


func _result() -> Control:
	return current_scene.get_node("Result")


func _press_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok   " + message)
	else:
		_failures += 1
		push_error(message)


func _timed_out() -> void:
	push_error("Room flow did not finish in time.")
	quit(1)


func _quit_failed() -> void:
	push_error("Quit failed to exit from the result menu.")
	quit(1)
