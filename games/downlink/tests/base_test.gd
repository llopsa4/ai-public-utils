extends SceneTree
## D40: the surface base and the run flow around it (DESIGN §19). Checks data/base.json's layout, that
## the Fabricator is sealed before the first arrival and open after it, the arrival (full hull, weapons
## locked, no enemies, name tags), the zone signals, the Launch pad's ring (it fills, flying off cancels
## it, a full ring fades to room 1 of a new run) and that Continue lands at the base once a run has
## ended. It saves to a test file under user://, never the player's save.

const SaveGame := preload("res://src/game/save_game.gd")
const RoomLayout := preload("res://src/level/room_layout.gd")
const Hull := preload("res://src/combat/hull.gd")
const DialogueData := preload("res://src/dialogue/dialogue_data.gd")
const BASE := "res://src/base/base.tscn"
const MISSION := "res://src/game/mission.tscn"
const TITLE := "res://src/game/title.tscn"
const TEST_SAVE := "user://base_test_save.json"
const IDS := ["pad", "fabricator", "armory", "lounge", "garage"]

var _failures := 0
var _run: Node
var _entered: Array[String] = []
var _left: Array[String] = []


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	create_timer(90.0).timeout.connect(_timed_out)
	SaveGame.path = TEST_SAVE
	SaveGame.erase()
	_run = root.get_node_or_null("RunState")
	if _run == null:
		push_error("The RunState autoload is missing.")
		quit(1)
		return
	_check_data()
	_check_sealed_before_arrival()
	await _check_arrival()
	await _check_weapons_locked()
	await _check_tags()
	await _check_zones()
	await _check_pad()
	await _check_second_arrival()
	await _check_ines()
	await _check_pause()
	await _check_continue()
	_run.autosave = false
	SaveGame.erase()
	if _failures > 0:
		quit(1)
		return
	print("Downlink base test passed.")
	quit()


# --- data ------------------------------------------------------------------------------------------

func _check_data() -> void:
	var base: Dictionary = _run.base
	var buildings: Dictionary = base["buildings"]
	_check(buildings.keys() == IDS, "the base has the pad, Fabricator, Armory, Lounge and Garage")
	_check(is_equal_approx(float(base["pad_ring_seconds"]), 1.5), "the pad's ring takes 1.5 seconds")
	var arrival := _spot(base["arrival"])
	var bounds := RoomLayout.ARENA_HALF_SIZE
	for id: String in IDS:
		var entry: Dictionary = buildings[id]
		var fits := true
		for corner in _corners(entry):
			var at := RoomLayout.to_screen(corner)
			fits = fits and absf(at.x) <= bounds.x and absf(at.y) <= bounds.y
		_check(fits, id + " fits on the shelf")
		var zone := Vector2(float(entry["zone"][0]), float(entry["zone"][1]))
		var radius := float(entry["zone"][2])
		_check(absf(zone.x) + radius <= bounds.x and absf(zone.y) + radius <= bounds.y, id + "'s zone fits on the shelf")
		_check(zone.distance_to(arrival) > radius, "the arrival spot is outside " + id + "'s zone")
		for other: String in IDS:
			if other == id:
				continue
			_check(_spot(entry["spot"]).distance_to(_spot(buildings[other]["spot"])) >= 12.0,
				"%s and %s have open travel space between them" % [id, other])
			var other_zone := Vector2(float(buildings[other]["zone"][0]), float(buildings[other]["zone"][1]))
			_check(zone.distance_to(other_zone) > radius + float(buildings[other]["zone"][2]),
				"%s's zone is apart from %s's" % [id, other])
			if id != "pad":
				_check(not _in_footprint(other_zone, entry) or other == id,
					"%s's zone is outside %s's footprint" % [other, id])
		if id != "pad":
			_check(not _in_footprint(zone, entry), id + "'s zone is clear of its own footprint")
			_check(not _in_footprint(arrival, entry), "the arrival spot is clear of " + id)
	for rock: String in base["cover"]:
		var at := _spot(base["cover"][rock]) * RoomLayout.ARENA_SCALE
		for id: String in IDS:
			var entry: Dictionary = buildings[id]
			var zone := Vector2(float(entry["zone"][0]), float(entry["zone"][1]))
			_check(at.distance_to(zone) > float(entry["zone"][2]) + 1.0, "%s leaves %s's zone clear" % [rock, id])
			_check(not _in_footprint(at, entry, 1.0), "%s stands clear of %s" % [rock, id])


func _check_sealed_before_arrival() -> void:
	_run.reset_progress()
	_check(_run.building_open("pad"), "the Launch pad is open from the start")
	_check(not _run.building_open("fabricator"), "the Fabricator is sealed before the first arrival")
	for id in ["armory", "lounge", "garage"]:
		_check(not _run.building_open(id), id + " is sealed")


# --- the arrival -----------------------------------------------------------------------------------

func _check_arrival() -> void:
	_run.reset_progress()
	_run.autosave = true
	_run.run_count = 1
	_run.run_in_progress = true
	await _open(BASE)
	var flow := _flow()
	_check(flow.first_arrival, "the first arrival is reported")
	_check(_run.has_unlock("fabricator") and _run.building_open("fabricator"),
		"the first arrival opens the Fabricator")
	_check(not _run.run_in_progress, "the run is over once the drone is at the base")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	_check(saved["unlocks"].has("fabricator") and not saved["run_in_progress"], "the arrival is saved")
	var buildings: Dictionary = flow.buildings
	_check(buildings["pad"].open and buildings["fabricator"].open, "the pad and Fabricator stand open")
	for id in ["armory", "lounge", "garage"]:
		_check(not buildings[id].open, id + " stands sealed")
	for id: String in IDS:
		var building: Node3D = buildings[id]
		var visual := building.get_node("Visual")
		var lamps := visual.find_children("Light*", "MeshInstance3D")
		_check(not lamps.is_empty(), id + " has light meshes")
		for lamp: MeshInstance3D in lamps:
			var material := lamp.material_override as StandardMaterial3D
			var emitting := material != null and material.emission_enabled
			_check(emitting == building.open, id + " lighting matches its open state")
		var shutter := visual.find_child("Shutter") as MeshInstance3D
		if id == "pad":
			_check(shutter == null, "the pad has no shutter")
		else:
			_check(shutter != null, id + " has a shutter")
			if shutter != null:
				if building.open:
					_check(shutter.scale.y < 0.1, id + " shutter is raised")
				else:
					_check(is_equal_approx(shutter.scale.y, 1.0), id + " shutter is closed")
	_check(_canyon().get_node("Enemies").get_child_count() == 0, "the base has no enemies")
	var leader := _leader()
	_check(RoomLayout.to_screen(leader.global_position).distance_to(_spot(_run.base["arrival"])) < 0.05,
		"the drone arrives at the arrival spot")
	var hull := Hull.of(leader)
	_check(is_equal_approx(hull.fraction(), 1.0), "a new drone starts at full hull")
	_check(is_equal_approx(_run.carried_hull, -1.0), "no hull is carried to the base")


func _check_weapons_locked() -> void:
	var leader := _leader()
	var abilities: Node = leader.get_node("Abilities")
	var charge: float = abilities.bar.charge
	var fired := [0]
	abilities.used.connect(func(_ability: RefCounted, _slot: String) -> void: fired[0] += 1)
	_check(abilities.locked, "the base locks the drone's weapons")
	_check(not abilities.request("primary", Vector3.ZERO), "a request to fire does nothing")
	Input.action_press("fire_primary")
	for step in range(6):
		await physics_frame
	Input.action_release("fire_primary")
	_check(fired[0] == 0 and is_equal_approx(abilities.bar.charge, charge), "a click spends no charge")
	var hud: Control = current_scene.get_node("CombatHud")
	_check(hud.weapons_locked() and not hud.primary_ready(), "the cockpit shows WEAPONS LOCKED, with no ready notch")
	_check(hud.salvage_text() == str(_run.salvage), "the Salvage counter stays")
	_check(leader.has_method("request_dash") and leader.dash_ready(), "the dash stays available")


func _check_tags() -> void:
	var buildings: Dictionary = _flow().buildings
	await _place(_spot(_run.base["arrival"]))
	for id in IDS:
		_check(not buildings[id].get_node("Tag").visible, id + "'s tag is hidden from the arrival spot")
	await _place(_building_approach("pad", 4.0))
	_check(buildings["pad"].get_node("Tag").visible, "the pad's tag shows as the drone approaches")
	await _place(_building_approach("armory", 2.0))
	_check(buildings["armory"].get_node("Tag").visible and buildings["armory"].tag_text() == "SEALED",
		"a sealed building's tag reads SEALED near it")
	await _place(_building_approach("fabricator", 2.0))
	_check(buildings["fabricator"].get_node("Tag").visible and buildings["fabricator"].tag_text() == "FABRICATOR",
		"an open building's tag shows its name")
	_check(buildings["pad"].tag_text() == "LAUNCH PAD", "the pad's tag names it")


func _check_zones() -> void:
	var flow := _flow()
	flow.zone_entered.connect(func(id: String) -> void: _entered.append(id))
	flow.zone_left.connect(func(id: String) -> void: _left.append(id))
	await _place(_building_approach("fabricator", 1.4))
	_check(_entered.is_empty() and not current_scene.get_node("FabricatorPanel").is_open(),
		"the upgrade panel stays closed on the approach outside the smaller door zone")
	await _place(_building_zone("fabricator"))
	_check(_entered == ["fabricator"], "entering the Fabricator's zone is announced: %s" % [_entered])
	# D42: the zone opens the Fabricator's panel, which holds the base; closing it nudges the drone out.
	current_scene.get_node("FabricatorPanel").close()
	for step in range(3):
		await physics_frame
	_check(_left == ["fabricator"], "leaving the Fabricator's zone is announced: %s" % [_left])
	await _place(_spot(_run.base["arrival"]))
	_entered.clear()
	for id in ["armory", "lounge", "garage"]:
		await _place(_building_zone(id))
	_check(_entered.is_empty(), "sealed buildings announce nothing: %s" % [_entered])
	_check(not _flow().is_launching, "the sealed zones do not launch")


# --- the Launch pad --------------------------------------------------------------------------------

func _check_pad() -> void:
	var flow := _flow()
	var pad: Node3D = flow.buildings["pad"]
	await _place(_building_zone("pad"), 0)
	for step in range(30):
		await physics_frame
	_check(flow.ring > 0.3 and flow.ring < 0.7, "hovering on the pad fills the ring (%.2f after half a second)" % flow.ring)
	_check(pad.lit_segments() > 0 and pad.lit_segments() < pad.segment_count(), "the ring's segments light in turn")
	await _place(Vector2(0.0, 0.0), 2)
	_check(flow.ring == 0.0 and pad.lit_segments() == 0 and not flow.is_launching, "flying off cancels the ring")
	_check(_run.run_count == 1, "no run has started yet")

	await _place(_building_zone("pad"), 0)
	var guard := 0
	while not flow.is_launching and guard < 200:
		await physics_frame
		guard += 1
	_check(flow.is_launching and guard >= 80 and guard <= 120, "a full ring (after about 1.5 s: %d ticks) launches" % guard)
	await scene_changed
	_check(current_scene.scene_file_path == MISSION, "the pad fades to the mission")
	_check(_run.run_count == 2 and _run.room_index == 0 and _run.run_in_progress and _run.run_rooms == 0,
		"the launch starts run 2 at room 1")
	var briefing: Control = current_scene.get_node("Briefing")
	_check(briefing.is_open() == paused, "the room's own briefing pause is the only pause")
	briefing.skip()
	var waited := 0
	while paused and waited < 60:
		await physics_frame
		waited += 1
	_check(not paused, "the first room runs once the briefing is skipped")


func _check_second_arrival() -> void:
	_run.run_kills = 5
	_run.end_run()
	await _open(BASE)
	_check(not _flow().first_arrival and _run.building_open("fabricator"),
		"a later arrival is not the first and the Fabricator stays open")
	_check(_leader().get_node("Abilities").locked, "the second arrival locks weapons again")
	_check(not paused, "the base runs")


# --- Ines at the base (D43) ------------------------------------------------------------------------

func _check_ines() -> void:
	_check_ines_files()
	await _check_arrival_lines()
	await _check_fabricator_line()
	await _check_launch_lines()
	_quiet = true
	_run.reset_progress()
	_run.run_count = 1
	await _open(BASE)  # the later checks run at a base whose lines are already heard


func _check_ines_files() -> void:
	var ids: Array[String] = ["opening", "base_link_lost", "base_canyons_clear", "fabricator_first"]
	ids.append_array(_run.LAUNCH_LINES)
	for id in ids:
		var data := DialogueData.load_file("res://data/dialogue/%s.json" % id)
		_check(not data.is_empty(), id + " loads and validates")
	for id: String in ["base_link_lost", "base_canyons_clear"]:
		var arrival := DialogueData.load_file("res://data/dialogue/%s.json" % id)
		_check(arrival["lines"].size() >= 2 and arrival["lines"].size() <= 3, id + " is two or three lines")
		_check(String(arrival["lines"][1]["text"]).contains("Salvage") and String(arrival["lines"][1]["text"]).contains("Fabricator"),
			id + " explains Salvage and points out the Fabricator")
	_check(DialogueData.load_file("res://data/dialogue/fabricator_first.json")["lines"].size() == 1,
		"the first Fabricator panel brings one line")
	_check(_run.LAUNCH_LINES.size() == 5, "the launch pool has five lines")
	for id: String in _run.LAUNCH_LINES:
		_check(DialogueData.load_file("res://data/dialogue/%s.json" % id)["lines"].size() == 1, id + " is one line")
	_check(not String(DialogueData.load_file("res://data/dialogue/opening.json")["lines"].map(
		func(line: Dictionary) -> String: return line["text"]).reduce(func(a: String, b: String) -> String: return a + b)).contains("Salvage"),
		"the opening briefing says nothing about Salvage")
	# The pick never repeats the last line, and reaches all five.
	_run.last_launch_line = ""
	var seen := {}
	var previous := ""
	var repeated := false
	for step in range(300):
		var id: String = _run.pick_launch_line()
		repeated = repeated or id == previous
		previous = id
		seen[id] = true
	_check(not repeated and seen.size() == 5, "a launch line never repeats the last, and all five come up")
	_run.last_launch_line = "launch_3"
	_check(_run.pick_launch_line(0.0) == "launch_1" and _run.pick_launch_line(0.99) != "launch_1",
		"a roll picks among the other four")
	_run.reset_progress()
	_check(_run.last_launch_line == "", "a new game forgets the last launch line")
	_check(_run.arrival_line() == "base_link_lost", "a run that was not cleared brings the Link lost arrival")
	_run.lines_heard["canyons_clear"] = true
	_check(_run.arrival_line() == "base_canyons_clear", "a cleared Canyons brings the Canyons clear arrival")
	_run.link_dropped = true
	_check(_run.arrival_line() == "base_link_lost", "a link drop brings the Link lost arrival")
	_run.reset_progress()


## Waits for the base's or room's box to open, up to `frames` physics ticks.
func _wait_for_box(frames := 700) -> bool:
	var box: Control = current_scene.get_node("Briefing")
	for step in range(frames):
		if box.is_open():
			return true
		await physics_frame
	return box.is_open()


## Skips the open box and waits until the room runs again.
func _skip_box() -> void:
	current_scene.get_node("Briefing").skip()
	for step in range(60):
		await physics_frame
		if not paused:
			return


func _check_arrival_lines() -> void:
	_quiet = false
	_run.reset_progress()
	_run.run_count = 1
	_run.lines_heard["canyons_clear"] = true
	await _open(BASE)
	_check(_flow().first_arrival, "the first arrival is reported")
	_check(not paused, "the base runs until the fade ends")
	_check(await _wait_for_box(), "the first arrival plays Ines's lines once the fade ends")
	var box: Control = current_scene.get_node("Briefing")
	_check(box.data["id"] == "base_canyons_clear" and paused, "after a Canyons clear the arrival is the Canyons clear version")
	_check(_run.lines_heard.has("base_canyons_clear") and not _run.lines_heard.has("base_link_lost"), "that line is marked heard")
	await _skip_box()
	_check(not paused, "the base runs after the arrival lines")

	_run.reset_progress()
	_run.run_count = 1
	await _open(BASE)
	_check(await _wait_for_box() and current_scene.get_node("Briefing").data["id"] == "base_link_lost",
		"after Link lost the arrival is the Link lost version")
	await _skip_box()
	await _open(BASE)
	_check(not _flow().first_arrival, "the next arrival is not the first")
	_check(not await _wait_for_box(400), "a later arrival plays no arrival line")


func _check_fabricator_line() -> void:
	_run.reset_progress()
	_run.run_count = 1
	_run.unlock("fabricator")
	_run.lines_heard["base_link_lost"] = true
	await _open(BASE)
	for step in range(480):
		await physics_frame
		if _run.fade_alpha() == 0.0 and not _run.is_transitioning():
			break
	var box: Control = current_scene.get_node("Briefing")
	var panel: Control = current_scene.get_node("FabricatorPanel")
	var menu: Control = current_scene.get_node("PauseMenu")
	await _place(_building_zone("fabricator"))
	await physics_frame
	_check(box.is_open() and box.data["id"] == "fabricator_first" and not panel.is_open(),
		"the first entry into the Fabricator's zone brings Ines's line before the panel")
	_check(_run.lines_heard.has("fabricator_first"), "that line is marked heard")
	_press_key(KEY_ESCAPE)
	for step in range(10):
		await physics_frame
	_check(not box.is_open() and panel.is_open() and not menu.is_open(),
		"Esc skips the line, then the panel opens, and the pause menu stays shut")
	panel.close()
	for step in range(3):
		await physics_frame
	await _place(_spot(_run.base["arrival"]))
	await _place(_building_zone("fabricator"))
	await physics_frame
	_check(panel.is_open() and not box.is_open(), "the next entry opens the panel with no line")
	panel.close()
	for step in range(3):
		await physics_frame


func _check_launch_lines() -> void:
	_run.reset_progress()
	_run.run_count = 1
	_run.unlock("fabricator")
	_run.lines_heard["base_link_lost"] = true
	await _open(BASE)
	_run.launch()
	await scene_changed
	var box: Control = current_scene.get_node("Briefing")
	_check(box.is_open() and box.data["id"] == "opening" and box.data["lines"].size() == 3,
		"the first launch of a save plays the full opening briefing")
	_check(_run.lines_heard.has("opening"), "the opening is marked heard")
	await _skip_box()
	var played: Array[String] = []
	for launch in range(4):
		_run.end_run()
		await _open(BASE)
		_run.launch()
		await scene_changed
		box = current_scene.get_node("Briefing")
		var id: String = box.data["id"] if box.is_open() else ""
		_check(id.begins_with("launch_") and box.data["lines"].size() == 1 and id == _run.last_launch_line,
			"launch %d plays one short line: %s" % [launch + 2, id])
		_check(played.is_empty() or id != played[-1], "it is not the line before")
		played.append(id)
		await _skip_box()
	_check(not _run.lines_heard.has(played[0]), "launch lines are not marked heard, they may return")


## D41: at the base Esc offers Resume and Quit to title only, holds the base still, and Quit to title
## saves and opens the title.
func _check_pause() -> void:
	var menu: Control = current_scene.get_node("PauseMenu")
	var leader := _leader()
	for step in range(240):  # the fade in from the launch has to clear: Esc does not pause during a fade
		if _run.fade_alpha() == 0.0:
			break
		await physics_frame
	_check(not menu.is_open() and not paused, "the base's pause menu starts closed")
	var camera := leader.get_viewport().get_camera_3d()
	var canyon := leader.get_parent()
	var right: CollisionShape3D = canyon.get_node("Bounds/Right")
	var bottom: CollisionShape3D = canyon.get_node("Bounds/Bottom")
	var half_width := RoomLayout.to_screen(right.position).x - (right.shape as BoxShape3D).size.x * 0.5
	var half_depth := RoomLayout.to_screen(bottom.position).y - (bottom.shape as BoxShape3D).size.z * 0.5
	_check(is_equal_approx(half_width * half_depth / (12.0 * 11.0), 5.0),
		"the base has five times its original playable area")
	var zoom := camera.size
	await _place(Vector2(13.5, 0))
	var projected := camera.unproject_position(leader.global_position)
	_check(absf(projected.x - float(camera.get_viewport().size.x) * 0.5) < 1.0 and camera.size == zoom,
		"the camera follows the drone past the old boundary at the same zoom")
	_press_key(KEY_F9)
	var destroy: Button = menu.get_node("%DestroyEnemies")
	_check(menu.is_open() and paused and destroy.visible and destroy.disabled,
		"the base debug panel disables the enemy wipe")
	_press_key(KEY_F9)
	await _wait_until_running()
	leader.velocity = Vector3(6.0, 0.0, 0.0)
	var at := leader.global_position
	_press_key(KEY_ESCAPE)
	_check(menu.is_open() and paused, "Esc pauses the base")
	_check(menu.resume_button.visible and menu.quit_button.visible and not menu.abandon_button.visible,
		"the base's menu offers Resume and Quit to title, with no Abandon run")
	_check(root.gui_get_focus_owner() == menu.resume_button, "Resume has keyboard focus at the base")
	for step in range(10):
		await physics_frame
	_check(leader.global_position == at, "the drone stands still while the menu is open")
	_press_key(KEY_ESCAPE)
	await _wait_until_running()
	_check(not menu.is_open() and not paused, "Esc resumes the base")
	_run.salvage = 37
	_press_key(KEY_ESCAPE)
	menu.quit_button.pressed.emit()
	await scene_changed
	_check(current_scene.scene_file_path == TITLE, "Quit to title opens the title from the base")
	await _wait_until_running()
	_check(not paused, "the title runs after Quit to title")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	_check(saved["salvage"] == 37 and not saved["run_in_progress"], "Quit to title saves the base state")


func _wait_until_running() -> void:
	for step in range(240):
		await physics_frame
		if not paused and not _run.is_transitioning():
			return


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


func _check_continue() -> void:
	_run.autosave = true
	_run.reset_progress()
	_run.run_count = 2
	_run.unlock("fabricator")
	_run.run_in_progress = true
	_run.save()
	_run.reset_progress()
	_run.autosave = false
	await _open(TITLE)
	var primary: Button = current_scene.get_node("%Primary")
	_check(primary.text == "Continue", "the title offers Continue with a save")
	primary.pressed.emit()
	await scene_changed
	_check(current_scene.scene_file_path == BASE, "Continue lands at the base after a mid-run quit")
	_check(_run.link_dropped and _run.run_count == 2 and not _run.run_in_progress,
		"the quit run counts as a link drop and has ended")

	_run.autosave = true
	_run.reset_progress()
	_run.run_count = 0
	_run.save()
	_run.reset_progress()
	_run.autosave = false
	await _open(TITLE)
	current_scene.get_node("%Primary").pressed.emit()
	await scene_changed
	_check(current_scene.scene_file_path == MISSION, "Continue starts run 1 when no run has begun")
	_check(_run.run_count == 1, "that run is run 1")


# --- helpers ---------------------------------------------------------------------------------------

## Ines's base lines (D43) pause the base; the other checks open it with them already heard, and the
## D43 checks in base_test.gd turn `_quiet` off.
var _quiet := true


func _open(path: String) -> void:
	if _quiet and path == BASE:
		for id: String in ["base_link_lost", "base_canyons_clear", "fabricator_first"]:
			_run.lines_heard[id] = true
	if change_scene_to_file(path) != OK:
		push_error("Could not open " + path)
		quit(1)
		return
	await scene_changed
	await physics_frame


func _canyon() -> Node3D:
	return current_scene.get_node("RoomViewport/CanyonRoom")


func _leader() -> Node3D:
	return _canyon().get_node("Leader")


func _flow() -> Node:
	return current_scene.get_node("BaseFlow")


## Puts the drone at a [u, v] spot at rest and lets `frames` physics ticks pass.
func _place(spot: Vector2, frames := 2) -> void:
	var leader := _leader()
	leader.global_position = RoomLayout.to_world([spot.x, spot.y], leader.global_position.y)
	leader.velocity = Vector3.ZERO
	for step in range(frames):
		await physics_frame
	if frames == 0:
		await physics_frame


func _spot(value: Array) -> Vector2:
	return Vector2(float(value[0]), float(value[1]))


func _building_zone(id: String) -> Vector2:
	return _spot(_run.base["buildings"][id]["zone"])


func _building_approach(id: String, distance: float) -> Vector2:
	var zone := _building_zone(id)
	var arrival := _spot(_run.base["arrival"])
	return zone + zone.direction_to(arrival) * distance


## The footprint's half extents on the ground in world x and z (a box follows the world axes).
func _half(entry: Dictionary) -> Vector2:
	var width := float(entry["size"][0]) * 0.5
	var depth := float(entry["size"][1]) * 0.5
	if entry["shape"] == "disc":
		return Vector2(width, width)
	return Vector2(depth, width) if entry["front"] == "right" else Vector2(width, depth)


## The four ground corners of a building's footprint, in world space.
func _corners(entry: Dictionary) -> Array[Vector3]:
	var centre := RoomLayout.to_world(entry["spot"])
	var half := _half(entry)
	var corners: Array[Vector3] = []
	for sign_x in [-1.0, 1.0]:
		for sign_z in [-1.0, 1.0]:
			corners.append(centre + Vector3(sign_x * half.x, 0.0, sign_z * half.y))
	return corners


## Whether a [u, v] point lies over a building's footprint, grown by `margin`.
func _in_footprint(point: Vector2, entry: Dictionary, margin := 0.0) -> bool:
	var offset := RoomLayout.to_world([point.x, point.y]) - RoomLayout.to_world(entry["spot"])
	var half := _half(entry)
	if entry["shape"] == "disc":
		return Vector2(offset.x, offset.z).length() <= half.x + margin
	return absf(offset.x) <= half.x + margin and absf(offset.z) <= half.y + margin


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok   " + message)
	else:
		_failures += 1
		push_error(message)


func _timed_out() -> void:
	push_error("The base test did not finish in time.")
	quit(1)
