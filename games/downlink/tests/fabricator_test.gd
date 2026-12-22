extends SceneTree
## D42: the Fabricator (DESIGN §19). Checks data/fabricator.json against the design (four tracks, three
## ranks, costs 30/60/100), buying (the costs, refusal without enough Salvage, MAX after rank 3, each
## purchase saved), each track's effect on a freshly built leader, stacking with a run boost, Field repair
## at each room start (not above max hull), ranks surviving a save-and-load round trip, and the panel at
## the base (it opens in the zone and holds the drone, greys Buy when short, MAX when full, Esc and Close
## nudge the drone out, the pause menu never stacks on it). Saves go to a test file under user://.
## In a windowed run, pass an absolute directory after -- to save captures of the panel.

const WindowCapture := preload("res://tests/window_capture.gd")
const SaveGame := preload("res://src/game/save_game.gd")
const RoomLayout := preload("res://src/level/room_layout.gd")
const Hull := preload("res://src/combat/hull.gd")
const LeaderScene := preload("res://src/ship/leader_ship.tscn")
const BASE := "res://src/base/base.tscn"
const RESULT := preload("res://src/game/result.tscn")
const TEST_SAVE := "user://fabricator_test_save.json"
## Written out on purpose, so a change to data/fabricator.json fails the test.
const TRACKS := ["hull", "charge", "dash", "repair"]
const COSTS := [30, 60, 100]
## The change per rank: hull +10%, charge refill time -8%, dash cooldown -10%, field repair +5% hull.
const DELTAS := {"hull": 0.10, "charge": -0.08, "dash": -0.10, "repair": 0.05}

var _failures := 0
var _run: Node
var _capture_directory := ""


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	create_timer(120.0).timeout.connect(_timed_out)
	if DisplayServer.get_name() != "headless":
		var arguments := OS.get_cmdline_user_args()
		if arguments.size() == 1 and DirAccess.make_dir_recursive_absolute(arguments[0]) == OK:
			_capture_directory = arguments[0]
	SaveGame.path = TEST_SAVE
	SaveGame.erase()
	_run = root.get_node_or_null("RunState")
	if _run == null:
		push_error("The RunState autoload is missing.")
		quit(1)
		return
	_check_data()
	_check_buying()
	_check_report()
	await _check_effects()
	_check_stacking()
	_check_save_round_trip()
	await _check_field_repair()
	await _check_panel()
	_run.autosave = false
	_run.reset_progress()
	SaveGame.erase()
	if _failures > 0:
		quit(1)
		return
	print("Downlink fabricator test passed.")
	quit()


# --- data ------------------------------------------------------------------------------------------

func _check_data() -> void:
	_check(_run.fabricator_tracks() == TRACKS, "four tracks: hull, charge, dash, repair")
	_check(_run.fabricator_max_rank() == 3, "each track has three ranks")
	for id: String in TRACKS:
		_check(is_equal_approx(float(_run.fabricator_track(id)["delta"]), DELTAS[id]),
			"%s changes by %s a rank" % [id, DELTAS[id]])
	var costs: Array = _run.fabricator_data["costs"]
	var costs_match := costs.size() == COSTS.size()
	for index in mini(costs.size(), COSTS.size()):
		costs_match = costs_match and int(costs[index]) == COSTS[index]
	_check(costs_match, "ranks cost 30, 60 and 100")
	var total := 0
	for cost: int in COSTS:
		total += cost
	_check(total * TRACKS.size() == 760, "all four tracks cost 760 Salvage")


# --- buying ----------------------------------------------------------------------------------------

func _check_buying() -> void:
	_run.reset_progress()
	_run.autosave = true
	for id: String in TRACKS:
		_check(_run.fabricator_rank(id) == 0 and _run.fabricator_cost(id) == 30, id + " starts at rank 0, costing 30")
	_check(not _run.can_buy_rank("hull") and not _run.buy_rank("hull"), "no Salvage buys nothing")
	_run.salvage = 29
	_check(not _run.can_buy_rank("hull") and not _run.buy_rank("hull") and _run.salvage == 29
		and _run.fabricator_rank("hull") == 0, "29 Salvage cannot buy a 30 rank, and nothing is spent")
	_run.salvage = 30
	_check(_run.buy_rank("hull") and _run.fabricator_rank("hull") == 1 and _run.salvage == 0,
		"30 Salvage buys rank 1 and spends it")
	_check(_run.fabricator_cost("hull") == 60, "rank 2 costs 60")
	_run.salvage = 59
	_check(not _run.buy_rank("hull") and _run.fabricator_rank("hull") == 1, "59 Salvage cannot buy rank 2")
	_run.salvage = 70
	_check(_run.buy_rank("hull") and _run.fabricator_rank("hull") == 2 and _run.salvage == 10,
		"rank 2 takes 60 and keeps the change")
	_check(_run.fabricator_cost("hull") == 100, "rank 3 costs 100")
	_run.salvage = 99
	_check(not _run.buy_rank("hull"), "99 Salvage cannot buy rank 3")
	_run.salvage = 400
	_check(_run.buy_rank("hull") and _run.fabricator_rank("hull") == 3 and _run.salvage == 300,
		"rank 3 takes 100")
	_check(_run.fabricator_is_max("hull") and _run.fabricator_cost("hull") == -1, "a full track is MAX")
	_check(not _run.can_buy_rank("hull") and not _run.buy_rank("hull") and _run.salvage == 300
		and _run.fabricator_rank("hull") == 3, "a MAX track refuses with Salvage to spare")
	_check(_run.fabricator_rank("charge") == 0, "buying one track leaves the others alone")
	_check(not _run.can_buy_rank("missing") and not _run.buy_rank("missing"), "an unknown track cannot be bought")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	_check(_ranks_are(saved["fabricator"], {"hull": 3}) and int(saved["salvage"]) == 300, "each purchase is saved")
	var recovered: int = _run.run_salvage
	_run.salvage = 100
	_run.buy_rank("charge")
	_check(_run.run_salvage == recovered, "spending leaves the run's recovered Salvage as it was")
	_run.autosave = false


func _check_report() -> void:
	_run.reset_progress()
	var report: Control = RESULT.instantiate()
	root.add_child(report)
	_run.salvage = 29
	_check(report.report_text().ends_with("Salvage balance  29\nFabricator upgrade from 30\nNeed 1 more Salvage"),
		"the report shows the balance and how much more Salvage the cheapest rank needs")
	_run.salvage = 30
	_check(report.report_text().ends_with("Fabricator upgrade available from 30"),
		"the report shows that an upgrade is available when the balance covers a rank")
	_run.fabricator = {"hull": 3, "charge": 2, "dash": 3, "repair": 1}
	_check(report.report_text().ends_with("Fabricator upgrade from 60\nNeed 30 more Salvage"),
		"the report skips maxed tracks and uses the cheapest remaining rank")
	_run.fabricator = {"hull": 3, "charge": 3, "dash": 3, "repair": 3}
	_check(report.report_text().ends_with("Fabricator fully upgraded"), "the report handles a maxed Fabricator")
	report.free()
	_run.reset_progress()


# --- effects ---------------------------------------------------------------------------------------

func _check_effects() -> void:
	_run.reset_progress()
	var plain: Node3D = LeaderScene.instantiate()
	root.add_child(plain)
	var base := _stats(plain)
	plain.free()
	for id in ["hull", "charge", "dash"]:
		for rank in range(1, 4):
			_run.fabricator = {id: rank}
			var leader: Node3D = LeaderScene.instantiate()
			root.add_child(leader)
			_run.apply_upgrades(leader)
			var stats := _stats(leader)
			var expected := base.duplicate()
			var stat: String = {"hull": "max_hull", "charge": "seconds_per_segment", "dash": "dash_cooldown"}[id]
			expected[stat] = float(base[stat]) * (1.0 + DELTAS[id] * rank)
			_check(_match(stats, expected), "%s rank %d changes only its stat: %s" % [id, rank, stats])
			leader.free()
	_run.fabricator = {"repair": 3}
	var repairing: Node3D = LeaderScene.instantiate()
	root.add_child(repairing)
	_run.apply_upgrades(repairing)
	_check(_match(_stats(repairing), base), "Field repair changes no leader stat")
	repairing.free()
	_check(is_equal_approx(_run.field_repair_amount(100.0), 15.0), "Field repair rank 3 restores 15% of 100 hull")
	_run.fabricator = {"repair": 1}
	_check(is_equal_approx(_run.field_repair_amount(100.0), 5.0), "Field repair rank 1 restores 5%")
	_run.fabricator = {"hull": 9}
	_check(_run.fabricator_rank("hull") == 3 and _run.fabricator_rank("dash") == 0, "a rank beyond the data is held to MAX")
	_run.reset_progress()
	await process_frame


func _check_stacking() -> void:
	_run.reset_progress()
	var plain: Node3D = LeaderScene.instantiate()
	root.add_child(plain)
	var base := _stats(plain)
	plain.free()
	_run.fabricator = {"hull": 2, "dash": 1, "charge": 3}
	_run.upgrades_taken.assign(["hull", "dash"])
	var leader: Node3D = LeaderScene.instantiate()
	root.add_child(leader)
	_run.apply_upgrades(leader)
	var expected := base.duplicate()
	# Fabricator ranks (hull +20%, dash -10%, charge -24%) times the run boosts (hull x1.2, dash x0.7).
	expected["max_hull"] = float(base["max_hull"]) * 1.2 * 1.2
	expected["dash_cooldown"] = float(base["dash_cooldown"]) * 0.9 * 0.7
	expected["seconds_per_segment"] = float(base["seconds_per_segment"]) * 0.76
	_check(_match(_stats(leader), expected), "Fabricator ranks stack with run boosts: %s" % [_stats(leader)])
	_check(is_equal_approx(Hull.of(leader).hull, Hull.of(leader).max_hull), "the extra hull arrives filled")
	leader.free()
	_run.upgrades_taken.clear()
	_run.reset_progress()


# --- saving ----------------------------------------------------------------------------------------

func _check_save_round_trip() -> void:
	_run.reset_progress()
	_run.autosave = true
	_run.salvage = 12
	_run.fabricator = {"hull": 2, "charge": 3, "dash": 1}
	_check(_run.save(), "the ranks are written")
	_run.reset_progress()
	_check(_run.fabricator_rank("hull") == 0, "a reset forgets the ranks")
	_check(_run.load_save(), "the save loads")
	_check(_run.fabricator_rank("hull") == 2 and _run.fabricator_rank("charge") == 3 and _run.fabricator_rank("dash") == 1
		and _run.fabricator_rank("repair") == 0 and _run.salvage == 12, "ranks and Salvage survive a save and load")
	var leader: Node3D = LeaderScene.instantiate()
	root.add_child(leader)
	var plain: Node3D = LeaderScene.instantiate()
	root.add_child(plain)
	var base := _stats(plain)
	plain.free()
	_run.apply_upgrades(leader)
	_check(is_equal_approx(_stats(leader)["max_hull"], float(base["max_hull"]) * 1.2),
		"the loaded ranks apply to the next run's leader")
	leader.free()
	_run.autosave = false
	_run.reset_progress()
	SaveGame.erase()


# --- Field repair in real rooms --------------------------------------------------------------------

func _check_field_repair() -> void:
	_run.reset_progress()
	_run.fabricator = {"repair": 2}
	_run.run_count = 1
	# The hull is read the moment the room opens, before any enemy can hit it.
	_run.enter_next_room(40.0)
	await scene_changed
	var leader := _leader()
	_check(is_equal_approx(Hull.of(leader).hull, 50.0), "Field repair 2 adds 10 to the 40 hull carried into room 2: %s" % Hull.of(leader).hull)
	await _settle()
	_run.enter_next_room(95.0)
	await scene_changed
	_check(is_equal_approx(Hull.of(_leader()).hull, Hull.of(_leader()).max_hull),
		"Field repair stops at max hull (95 + 10 is 100)")
	await _settle()
	_run.fabricator = {}
	_run.enter_next_room(40.0)
	await scene_changed
	_check(is_equal_approx(Hull.of(_leader()).hull, 40.0), "with no Field repair the carried hull is unchanged")
	await _settle()
	_run.reset_progress()


# --- the panel at the base -------------------------------------------------------------------------

func _check_panel() -> void:
	SaveGame.erase()
	_run.reset_progress()
	_run.autosave = true
	_run.run_count = 1
	_run.salvage = 29
	await _open(BASE)
	await _settle()
	var flow := _flow()
	var panel: Control = current_scene.get_node("FabricatorPanel")
	var menu: Control = current_scene.get_node("PauseMenu")
	var hud: Control = current_scene.get_node("CombatHud")
	var building: Node3D = flow.buildings["fabricator"]
	_check(not panel.is_open() and not paused, "the panel starts closed")
	await _place(building.zone_centre)
	_check(panel.is_open() and paused, "entering the Fabricator's zone opens the panel and holds the base")
	_check(not flow.can_pause() and not menu.can_open(), "the pause menu cannot stack on the panel")
	for id: String in TRACKS:
		_check(panel.buy_button(id).disabled and panel.buy_button(id).text == "Buy rank 1",
			"%s's Buy is greyed with 29 Salvage" % id)
		_check(panel.rows[id]["cost"].text == "30", id + " shows its 30 cost")
	_check(root.gui_get_focus_owner() == panel.close_button(), "Close takes the focus when nothing can be bought")
	var held := _leader().global_position
	for step in range(10):
		await physics_frame
	_check(_leader().global_position == held, "the drone is held still while the panel is open")
	_press_key(KEY_ESCAPE)
	await physics_frame
	_check(not panel.is_open() and not paused and not menu.is_open(), "Esc closes the panel without opening the pause menu")
	await _settle_out(flow)
	_check(not building.zone_contains(_leader().global_position), "closing nudges the drone out of the zone")

	_run.salvage = 130
	await _place(building.zone_centre)
	_check(panel.is_open() and panel.buy_button("hull").disabled == false, "the panel reopens, and Buy lights up with 130 Salvage")
	_check(panel.salvage_text() == "Salvage 130", "the panel shows the Salvage")
	panel.buy_button("hull").pressed.emit()
	_check(_run.fabricator_rank("hull") == 1 and _run.salvage == 100, "clicking Buy buys the rank")
	_check(panel.rows["hull"]["cost"].text == "60" and panel.salvage_text() == "Salvage 100",
		"the panel moves to the next cost and Salvage")
	_check(panel.buy_button("hull").text == "Buy rank 2"
		and panel.rows["hull"]["row"].find_child("Text", true, false).text == "Per rank · +10% max hull",
		"the panel shows which rank is next and what each rank adds")
	_check((panel.rows["hull"]["pips"][0] as ColorRect).color != (panel.rows["hull"]["pips"][1] as ColorRect).color,
		"rank pip 1 lights, pip 2 does not")
	_check(hud.salvage_text() == "100" and hud.salvage_gain_text() == "", "the HUD counter drops, with no +n")
	_press_key(KEY_3)
	_check(_run.fabricator_rank("dash") == 1 and _run.salvage == 70, "the key 3 buys the third track")
	_press_key(KEY_1)
	_check(_run.fabricator_rank("hull") == 2 and _run.salvage == 10, "the key 1 buys the first track again")
	_check(panel.buy_button("hull").disabled and panel.buy_button("charge").disabled, "Buy greys out when Salvage runs short")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	_check(_ranks_are(saved["fabricator"], {"hull": 2, "dash": 1}) and int(saved["salvage"]) == 10,
		"the purchases are saved")
	_run.salvage = 1000
	panel.refresh()
	panel.buy_button("hull").pressed.emit()
	_check(_run.fabricator_rank("hull") == 3 and panel.buy_button("hull").text == "MAX"
		and panel.buy_button("hull").disabled and panel.rows["hull"]["cost"].text == "", "a full track reads MAX")
	var lit := 0
	for pip: ColorRect in panel.rows["hull"]["pips"]:
		lit += 1 if pip.color == panel.rows["hull"]["pips"][0].color else 0
	_check(lit == 3, "a full track has all three pips lit")
	panel.buy_button("hull").pressed.emit()
	_check(_run.salvage == 900, "MAX buys nothing more (Salvage stays %d)" % _run.salvage)
	# A mixed state for the review capture: one rank of hull, a full dash track, 80 Salvage.
	_run.fabricator = {"hull": 1, "dash": 3}
	_run.salvage = 80
	panel.refresh()
	_check(root.get_visible_rect().encloses((panel.get_node("%Panel") as Control).get_global_rect()),
		"the panel fits inside the canvas")
	_check(not panel.buy_button("hull").disabled and not panel.buy_button("charge").disabled
		and panel.buy_button("dash").disabled and panel.buy_button("dash").text == "MAX",
		"a mixed state: Buy where 80 Salvage reaches, MAX on the full track")
	await _capture("fabricator-panel")
	panel.close_button().pressed.emit()
	await physics_frame
	_check(not panel.is_open() and not paused, "Close shuts the panel")
	await _settle_out(flow)
	_check(not building.zone_contains(_leader().global_position) and not panel.is_open(),
		"the panel does not reopen while the drone stays outside")
	_press_key(KEY_ESCAPE)
	_check(menu.is_open() and paused, "Esc now opens the pause menu")
	menu.close()
	await _wait_until_running()
	_run.autosave = false


# --- helpers ---------------------------------------------------------------------------------------

func _stats(leader: Node3D) -> Dictionary:
	var abilities: Node = leader.get_node("Abilities")
	return {
		"max_hull": Hull.of(leader).max_hull,
		"seconds_per_segment": abilities.bar.seconds_per_segment,
		"dash_cooldown": float(leader.settings["dash"]["cooldown"]),
	}


## Whether saved ranks (JSON numbers come back as floats) equal `expected`.
func _ranks_are(saved: Dictionary, expected: Dictionary) -> bool:
	if saved.size() != expected.size():
		return false
	for key in expected:
		if not saved.has(key) or int(saved[key]) != int(expected[key]):
			return false
	return true


func _match(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for key in a:
		if not b.has(key) or not is_equal_approx(float(a[key]), float(b[key])):
			return false
	return true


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


## Waits until a scene reached through a fade runs again (the fade finishes and the pause lifts).
func _settle() -> void:
	for step in range(480):
		await physics_frame
		if not paused and not _run.is_transitioning() and _run.fade_alpha() == 0.0:
			return


func _wait_until_running() -> void:
	await _settle()


func _canyon() -> Node3D:
	return current_scene.get_node("RoomViewport/CanyonRoom")


func _leader() -> Node3D:
	return _canyon().get_node("Leader")


func _flow() -> Node:
	return current_scene.get_node("BaseFlow")


func _place(spot: Vector2, frames := 3) -> void:
	var leader := _leader()
	leader.global_position = RoomLayout.to_world([spot.x, spot.y], leader.global_position.y)
	leader.velocity = Vector3.ZERO
	for step in range(frames):
		await physics_frame


## Gives the base a few ticks to see the drone outside the zone.
func _settle_out(_flow_node: Node) -> void:
	for step in range(3):
		await physics_frame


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


func _capture(name: String) -> void:
	if _capture_directory.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var path := _capture_directory.path_join(name + ".png")
	_check(WindowCapture.save(root, path) == OK, "saved " + path)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok   " + message)
	else:
		_failures += 1
		push_error(message)


func _timed_out() -> void:
	push_error("The Fabricator test did not finish in time.")
	quit(1)
