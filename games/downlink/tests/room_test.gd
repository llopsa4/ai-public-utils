extends SceneTree
## D10, D27, D28 and D31: the title, the briefing and the Canyons run. Clears rooms 1-7 through the exit
## beacons with scripted input and reaches "Canyons clear", then checks that a new run and "Link
## lost" both start again at room 1. From room 4 the run takes the Upgrade route (picked by click),
## the Repair route, and the Upgrade route again (picked by key), and checks that the upgrades last
## for the rest of the run only. Ines's run lines (D31) are skipped as they open, and the test checks
## the room each was first heard in. Pass an absolute directory after -- in a windowed run to save
## captures, or --quit-from-title to test Quit on the title only.
## Salvage (D38): each kind pays its value on every kill, the Salvage route adds its lump, the HUD
## counter follows, the total survives Link lost and a new run, and the run tally resets with the run.

const WindowCapture := preload("res://tests/window_capture.gd")

const Damage := preload("res://src/combat/damage.gd")
const Hull := preload("res://src/combat/hull.gd")
const RoomLayout := preload("res://src/level/room_layout.gd")
const BASE_SCENE := "res://src/base/base.tscn"
const RoomFlow := preload("res://src/game/room_flow.gd")
const SaveGame := preload("res://src/game/save_game.gd")
## The save this test writes, apart from the player's.
const TEST_SAVE := "user://room_test_save.json"

## Fraction of the leader's hull lost in room 1, so the next rooms show the carried damage stage.
const ROOM_ONE_DAMAGE := 0.4
## Hull fraction the leader is brought down to before it takes the Repair route.
const BEFORE_REPAIR := 0.3
const LeaderScene := preload("res://src/ship/leader_ship.tscn")
const BEACON_SCENE := "res://src/game/exit_beacon.tscn"
## What each enemy kind pays when destroyed (DESIGN §19), written out here on purpose: the test must
## catch a change to data/enemies.json.
const KILL_VALUES := {"fighter": 3, "turret": 4, "interceptor": 4, "gunship": 15}
const SALVAGE_ROUTE := 25

var _failures := 0
var _capture_directory := ""
var _quit_from_title := false
var _run_state: Node
## The leader's upgradeable stats with no upgrades.
var _base_stats := {}
## The room each of Ines's run lines was first heard in, by line id.
var _line_rooms := {}
## Run-line dialogues opened (and skipped) so far.
var _lines_opened := 0
## Salvage the test expects, from the kills and routes it makes: the session total and this run's.
var _expected_total := 0
var _expected_run := 0
var _expected_kills := 0
var _kinds_checked := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(150.0).timeout.connect(_timed_out)
	if DisplayServer.get_name() != "headless":
		var arguments := OS.get_cmdline_user_args()
		if arguments.size() == 1 and arguments[0] == "--quit-from-title":
			_quit_from_title = true
		elif arguments.size() == 1 and DirAccess.make_dir_recursive_absolute(arguments[0]) == OK:
			_capture_directory = arguments[0]
		else:
			push_error("Pass an absolute capture directory or --quit-from-title after --.")
			quit(1)
			return

	SaveGame.path = TEST_SAVE
	SaveGame.erase()
	_run_state = root.get_node_or_null("RunState")
	if _run_state == null:
		push_error("The RunState autoload is missing.")
		quit(1)
		return
	_check_room_data()
	await _check_weapon_offer()
	_check_salvage_data()
	_run_state.rng.seed = 28
	await _check_each_upgrade()
	# The run's routes are fixed so each beacon is known: Upgrade and Repair now, Salvage and Repair in
	# run 2.
	_run_state.rewards["route_pool"] = ["upgrade", "repair"]

	var title_path: String = ProjectSettings.get_setting("application/run/main_scene")
	if change_scene_to_file(title_path) != OK:
		push_error("Could not load the configured title scene.")
		quit(1)
		return
	await scene_changed
	_check_title()
	_check(root.gui_get_focus_owner() == current_scene.get_node("%Primary"), "New game has keyboard focus on a title with no save")
	_check(current_scene.get_node("%Primary").text == "New game" and not current_scene.get_node("%NewGame").visible,
		"a title with no save offers New game and no Continue")
	_check(current_scene.get_node("%Quit").text == "Quit", "the title offers Quit")
	_press_key(KEY_TAB)
	_check(root.gui_get_focus_owner() == current_scene.get_node("%Quit"), "Tab moves focus to Quit")
	_press_key(KEY_LEFT)
	_check(root.gui_get_focus_owner() == current_scene.get_node("%Primary"), "Left returns focus to New game")
	await _capture("title")
	if _quit_from_title:
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		_quit_with(current_scene.get_node("%Quit"), "Downlink title Quit test passed.")
		return
	_check(_run_state.run_count == 0, "no run has started on the title")

	# Run 1, room 1: the briefing, then damage and a spent charge to carry forward.
	_press_key(KEY_ENTER)
	await scene_changed
	_check_fresh_room(1, 0)
	var briefing: Control = current_scene.get_node("Briefing")
	for index in range(briefing.data["lines"].size()):
		_check(briefing.line_index == index, "the briefing reaches line %d" % (index + 1))
		_press_key(KEY_ENTER)
		if index == 1:
			await _capture("briefing")
			_click_at(briefing.get_node("%Body").get_global_rect().get_center())
		else:
			_press_key(KEY_ENTER)
	await _wait_for_fight()
	await _check_pause_menu()

	var leader := _leader()
	_check(_stats_match(_leader_stats(leader), _base_stats), "run 1 starts without upgrades")
	var hud: Control = current_scene.get_node("CombatHud")
	_check(hud.salvage_text() == "0" and hud.salvage_gain_text() == "", "the HUD counts 0 Salvage at the start")
	leader.get_node("Abilities").bar.spend(2)
	var leader_hull := Hull.of(leader)
	leader_hull.take_damage(Damage.new(leader_hull.max_hull * ROOM_ONE_DAMAGE))
	var enemies := _enemies()
	for enemy in enemies.slice(0, -1):
		_destroy(enemy)
	await physics_frame
	_check(not paused and not _result().visible and _flow().beacon == null,
		"surviving fighters keep the room active")
	_destroy(enemies.back())
	_check(_run_state.run_kills == 3 and _run_state.salvage == 3 * KILL_VALUES["fighter"],
		"room 1's three fighters pay 9 Salvage")
	_check(hud.salvage_text() == "9" and hud.salvage_gain_text() == "+9",
		"the HUD shows 9 Salvage and the +9 just gained")
	await _wait_for_beacon()
	_check_beacon(1)
	await _capture("beacon")
	await _take_beacon("")

	# Rooms 2-7 of run 1. Rooms 4-6 offer two routes.
	var taken: Array[String] = []
	for number in range(2, _run_state.room_count() + 1):
		_check_room_entry(number, 1)
		await _wait_for_fight()
		if number == 2:
			var hull := Hull.of(_leader())
			_check(hull.fraction() < 1.0 and hull.stage == Hull.Stage.DAMAGED,
				"room 1's damage carries into room 2 with its damage stage")
		_check(_stats_match(_leader_stats(_leader()), _expected_stats(taken)),
			"room %d's leader carries the run's %d upgrade(s)" % [number, taken.size()])
		await _clear_waves(number)
		if number == 4:
			var first_spot: Array = _run_state.current_room()["exits"][0]
			var pilot := _leader()
			var at := RoomLayout.expand_position(RoomLayout.to_world(first_spot, pilot.global_position.y))
			pilot.global_position = at
			pilot.velocity = Vector3.ZERO
		if number < _run_state.room_count():
			await _wait_for_beacon()
			_check_beacon(number)
			await _check_preview(number)
			match number:
				4:
					_check(not _flow().beacon.is_taken() and _flow().preview_shown(),
						"lighting a beacon under the leader leaves both route previews available")
					await _capture("routes")
					await _capture_preview_sizes()
					taken.append(await _take_upgrade_route(0, false, "hull"))
				5:
					await _take_repair_route()
				6:
					taken.append(await _take_upgrade_route(1, true))
				_:
					await _take_beacon("")

	await _wait_for_ending()
	_check_ending("Canyons clear", "Return to base")
	_check(_result().report_text().begins_with("Rooms cleared  7\n"), "the Canyons clear report counts all seven rooms")
	_check(_run_state.rooms_cleared_total == 7 and _run_state.run_count == 1,
		"clearing room 7 counts seven rooms in run 1")
	var plan := _salvage_plan()
	_check(plan["salvage"] >= 120 and plan["salvage"] <= 130, "a full Canyons run pays about 125 Salvage (%d)" % plan["salvage"])
	_check(_run_state.run_kills == plan["kills"] and _run_state.run_salvage == plan["salvage"]
		and _run_state.salvage == plan["salvage"] and _expected_total == plan["salvage"],
		"run 1 recovers %d Salvage from %d kills (%d from %d)" % [plan["salvage"], plan["kills"],
		_run_state.run_salvage, _run_state.run_kills])
	var expected_lines := {"turret": 3, "route_choice": 4, "interceptor": 5, "gunship": 7, "canyons_clear": 7}
	_check(_run_state.lines_heard.has("opening"), "the opening briefing was played and is marked heard (D43)")
	_line_rooms.erase("opening")
	_check(_line_rooms == expected_lines and _lines_opened == expected_lines.size(),
		"Ines's run lines play at their triggers, one dialogue each: %s" % _line_rooms)
	await _capture("canyons-clear")
	_click(_result().get_node("%Primary"))
	await scene_changed
	_check(current_scene.scene_file_path == BASE_SCENE, "Return to base opens the base after Canyons clear")
	_check(not paused, "the base runs after Canyons clear")

	# Run 2 starts at room 1 with a full hull and no upgrades, then loses the link in room 2.
	await _launch_from_base()
	_check_fresh_room(2, 7)
	_check(_run_state.upgrades_taken.is_empty() and _stats_match(_leader_stats(_leader()), _base_stats),
		"run 2 drops run 1's upgrades")
	_press_key(KEY_ESCAPE)
	await _wait_for_fight()
	for enemy in _enemies():
		_destroy(enemy)
	await _wait_for_beacon()
	await _take_beacon("")
	for number in range(2, 4):
		_check_room_entry(number, 2)
		await _wait_for_fight()
		for enemy in _enemies():
			_destroy(enemy)
		await _wait_for_beacon()
		await _take_beacon("")
	_run_state.rewards["route_pool"] = ["salvage", "weapon"]  # run 2 offers the weapon: both summaries
	_check_room_entry(4, 2)
	await _wait_for_fight()
	for enemy in _enemies():
		_destroy(enemy)
	await _wait_for_beacon()
	await _check_preview(4)
	await _capture("salvage-route")
	await _take_salvage_route()
	_check_room_entry(5, 2)
	await _wait_for_fight()
	var before_loss: int = _run_state.salvage
	leader_hull = Hull.of(_leader())
	leader_hull.take_damage(Damage.new(leader_hull.max_hull))
	await _wait_for_ending()
	_check_ending("Link lost", "Return to base")
	_check(_run_state.salvage == before_loss and _run_state.salvage == _expected_total
		and _run_state.run_salvage == _expected_run,
		"Link lost keeps all %d Salvage (this run recovered %d)" % [_run_state.salvage, _run_state.run_salvage])
	await _capture("link-lost")

	# Return to base and launch begin run 3 at room 1.
	_click(_result().get_node("%Primary"))
	await scene_changed
	_check(current_scene.scene_file_path == BASE_SCENE, "Return to base opens the base after Link lost")
	await _launch_from_base()
	_check_fresh_room(3, 11)
	_press_key(KEY_ESCAPE)
	_check(not current_scene.get_node("Briefing").is_open() and not current_scene.get_node("PauseMenu").is_open(),
		"Esc during a dialogue skips it and does not pause")
	await _wait_for_fight()
	# All casualties occur in one tick. A dead leader cannot clear the room.
	for enemy in _enemies():
		_destroy(enemy)
	leader_hull = Hull.of(_leader())
	leader_hull.take_damage(Damage.new(leader_hull.max_hull))
	await _wait_for_ending()
	_check_ending("Link lost", "Return to base")
	_check(_flow().beacon == null, "no beacon lights when the leader dies with the last fighter")
	_check(_lines_opened == expected_lines.size(), "no run line plays again in later runs")
	_check(_run_state.salvage == _expected_total and _run_state.run_salvage == _expected_run
		and _run_state.run_kills == _expected_kills, "run 3's kills are paid even as the link is lost")

	await _check_abandon()
	await _check_quit_to_title()
	await _check_debug_clear()
	_finish("Downlink room test passed.")


# --- the run ---------------------------------------------------------------------------------------

func _check_room_data() -> void:
	var data: Dictionary = _run_state.data
	var rooms: Array = data["rooms"]
	_check(rooms.size() == 7, "the Canyons run has seven rooms")
	var layouts := {}
	for index in range(rooms.size()):
		var room: Dictionary = rooms[index]
		_check(data["layouts"].has(room["layout"]), "room %d uses a known cover layout" % (index + 1))
		layouts[room["layout"]] = true
		var waves: Array = room["waves"]
		_check(waves.size() == (2 if index == rooms.size() - 1 else 1),
			"room %d has %s" % [index + 1, "two waves" if index == rooms.size() - 1 else "one wave"])
		for wave: Dictionary in waves:
			var count := _wave_size(wave)
			_check(count >= 2 and count <= 5, "room %d waves hold 2-5 enemies" % (index + 1))
			for side: String in wave["sides"]:
				_check(data["spawn_edges"].has(side), "room %d enters from known sides" % (index + 1))
	_check(layouts.size() >= 3 and layouts.size() <= 4, "the run uses 3-4 cover layouts")


## The Salvage data (D38): every kind's value, the lump, the route pool and the run's tally. The
## session state is put back afterwards.
func _check_salvage_data() -> void:
	var saved := [_run_state.salvage, _run_state.run_kills, _run_state.run_salvage,
		_run_state.run_count, _run_state.room_index]
	for kind: String in KILL_VALUES:
		_check(_run_state.salvage_for(kind) == KILL_VALUES[kind],
			"a %s is worth %d Salvage in data/enemies.json" % [kind, KILL_VALUES[kind]])
	var entry: Dictionary = _run_state.rewards["rewards"]["salvage"]
	_check(_run_state.route_salvage() == SALVAGE_ROUTE and entry["icon"] == "stack"
		and _run_state.rewards["route_pool"].has("salvage"), "the Salvage route is a 25 lump in the route pool")
	var gains: Array[int] = []
	var listener := func(_total: int, gained: int) -> void: gains.append(gained)
	_run_state.salvage_changed.connect(listener)
	var start: int = _run_state.salvage
	var kills: int = _run_state.run_kills
	_check(_run_state.record_kill("gunship") == 15 and _run_state.salvage == start + 15
		and _run_state.run_kills == kills + 1, "a kill adds its Salvage and counts once")
	_run_state.add_salvage(SALVAGE_ROUTE)
	_run_state.add_salvage(0)
	_check(_run_state.salvage == start + 40 and _run_state.run_salvage == saved[2] + 40
		and _run_state.run_kills == kills + 1 and gains == [15, SALVAGE_ROUTE],
		"a lump adds Salvage without a kill, and nothing is added for nothing")
	_run_state.salvage_changed.disconnect(listener)
	_run_state.run_count = 2
	_run_state.room_index = int(_run_state.rewards["route_from_room"]) - 1
	_check(_offers("salvage"), "a route room can offer Salvage")
	_run_state.begin_room()  # not through a beacon, so a new run
	_check(_run_state.run_kills == 0 and _run_state.run_salvage == 0 and _run_state.salvage == start + 40,
		"a new run resets the kill and Salvage tally but keeps the total")
	_run_state.salvage = saved[0]
	_run_state.run_kills = saved[1]
	_run_state.run_salvage = saved[2]
	_run_state.run_count = saved[3]
	_run_state.room_index = saved[4]


## The kills and Salvage a full run pays if every enemy of every wave is destroyed.
func _salvage_plan() -> Dictionary:
	var kills := 0
	var salvage := 0
	for room: Dictionary in _run_state.data["rooms"]:
		for wave: Dictionary in room["waves"]:
			for kind: String in wave["enemies"]:
				kills += int(wave["enemies"][kind])
				salvage += int(wave["enemies"][kind]) * KILL_VALUES[kind]
	return {"kills": kills, "salvage": salvage}


## Whether any of 30 route draws for the current room includes `reward`.
func _offers(reward: String) -> bool:
	for draw in range(30):
		if _run_state.route_rewards().has(reward):
			return true
	return false


## The New weapon route (D29): offered only from run 2 and at most once per run. Taking it gives the
## leader the Ravager role for the rest of the run, and a new run drops it. The session state is put
## back afterwards.
func _check_weapon_offer() -> void:
	var saved_run: int = _run_state.run_count
	var saved_room: int = _run_state.room_index
	var saved_unlocks: Dictionary = _run_state.unlocks.duplicate()
	var route_room := int(_run_state.rewards["route_from_room"]) - 1
	_run_state.room_index = route_room
	_run_state.run_count = 1
	_check(not _run_state.is_offered("weapon") and not _offers_weapon(), "run 1 never offers the new weapon")
	_run_state.run_count = 2
	_check(_run_state.is_offered("weapon") and _offers_weapon(), "run 2 offers the new weapon")
	_check(not _run_state.rewards.has("route_spots") and (_run_state.current_room()["exits"] as Array).size() == 2
		and _run_state.route_rewards().size() == (_run_state.current_room()["exits"] as Array).size(),
		"with three rewards in the pool a route room still lights one beacon per fixed exit")
	var leader: Node3D = LeaderScene.instantiate()
	root.add_child(leader)
	_run_state.take_weapon(leader)
	var abilities: Node = leader.get_node("Abilities")
	_check(abilities.has_role("ravager") and abilities.active_role.id == "striker",
		"the new weapon adds the autocannon and keeps the missile active")
	_check(not _run_state.is_offered("weapon") and not _offers_weapon(), "the new weapon is offered at most once per run")
	leader.free()
	var next_room: Node3D = LeaderScene.instantiate()
	root.add_child(next_room)
	_run_state.apply_upgrades(next_room)
	_check(next_room.get_node("Abilities").has_role("ravager"), "the autocannon carries into the run's next rooms")
	next_room.free()
	_run_state.begin_room()  # not through a beacon, so a new run
	_run_state.room_index = route_room
	_check(_run_state.weapons_taken.is_empty() and _offers_weapon(), "a new run drops the autocannon and offers it again")
	_run_state.run_count = saved_run
	_run_state.room_index = saved_room
	_run_state.unlocks = saved_unlocks
	await process_frame


## Whether any of 30 route draws for the current room includes the New weapon.
func _offers_weapon() -> bool:
	for draw in range(30):
		if _run_state.route_rewards().has("weapon"):
			return true
	return false


## Applies each upgrade alone to a fresh leader: it must change its own stat by its factor and leave
## the others alone.
func _check_each_upgrade() -> void:
	var plain: Node3D = LeaderScene.instantiate()
	root.add_child(plain)
	_base_stats = _leader_stats(plain)
	plain.free()
	for id: String in _run_state.rewards["upgrades"]:
		var leader: Node3D = LeaderScene.instantiate()
		root.add_child(leader)
		_run_state.upgrades_taken.assign([id])
		_run_state.apply_upgrades(leader)
		var stats := _leader_stats(leader)
		_check(_stats_match(stats, _expected_stats([id])) and not _stats_match(stats, _base_stats),
			"the %s upgrade changes only its stat: %s" % [id, stats])
		leader.free()
	_run_state.upgrades_taken.clear()
	await process_frame


## The leader stats an upgrade can change (data/rewards.json).
func _leader_stats(leader: Node3D) -> Dictionary:
	var abilities: Node = leader.get_node("Abilities")
	var missile: RefCounted = abilities.ability("primary")
	return {
		"max_hull": Hull.of(leader).max_hull,
		"seconds_per_segment": abilities.bar.seconds_per_segment,
		"missile_damage": float(missile.params["hit_damage"]),
		"missile_splash": float(missile.params["splash_damage"]),
		"dash_cooldown": float(leader.settings["dash"]["cooldown"]),
	}


## The base stats with the upgrades `ids` applied.
func _expected_stats(ids: Array[String]) -> Dictionary:
	var stats := _base_stats.duplicate()
	for id in ids:
		for effect: Dictionary in _run_state.upgrade(id)["effects"]:
			var factor := float(effect["multiply"])
			var stat: String = effect["stat"]
			stats[stat] *= factor
			if stat == "missile_damage":
				stats["missile_splash"] *= factor
	return stats


func _stats_match(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for key in a:
		if not b.has(key) or not is_equal_approx(float(a[key]), float(b[key])):
			return false
	return true


func _wave_size(wave: Dictionary) -> int:
	var count := 0
	for kind: String in wave["enemies"]:
		count += int(wave["enemies"][kind])
	return count


func _check_title() -> void:
	_check(current_scene.get_node("%Title").text == "Downlink", "the game opens on the title")


## D41: Esc pauses the room behind the glass menu (Resume, Abandon run, Quit to title), nothing moves while
## it is open, and Esc or Resume lets the room run again.
func _check_pause_menu() -> void:
	var menu := _pause_menu()
	var leader := _leader()
	_check(not menu.is_open() and not paused, "the pause menu starts closed over a running room")
	leader.velocity = Vector3(6.0, 0.0, 0.0)
	var leader_at := leader.global_position
	var enemy_at := _enemies().map(func(enemy: Node3D) -> Vector3: return enemy.global_position)
	_press_key(KEY_ESCAPE)
	_check(menu.is_open() and paused, "Esc pauses a running room")
	_check(menu.resume_button.visible and menu.abandon_button.visible and menu.quit_button.visible,
		"in a run the menu offers Resume, Abandon run and Quit to title")
	_check(root.gui_get_focus_owner() == menu.resume_button, "Resume has keyboard focus")
	_check(root.get_visible_rect().encloses(menu.get_node("%Panel").get_global_rect()),
		"the pause menu fits inside the canvas")
	for step in range(20):
		await physics_frame
	_check(leader.global_position == leader_at, "the leader stands still while the menu is open")
	var still := true
	var living := _enemies()
	for index in range(living.size()):
		still = still and living[index].global_position == enemy_at[index]
	_check(still, "the enemies stand still while the menu is open")
	_check(not menu.open(), "an open menu does not open again")
	await _capture("pause-menu")
	_press_key(KEY_ESCAPE)
	await _wait_until_running()
	_check(not menu.is_open() and not paused, "Esc closes the menu and the room runs again")
	_press_key(KEY_ESCAPE)
	_check(menu.is_open() and paused, "Esc pauses again")
	_click(menu.resume_button)
	await _wait_until_running()
	_check(not menu.is_open() and not paused, "Resume lets the room run again")


func _check_debug_clear() -> void:
	_run_state.autosave = false
	_run_state.room_index = _run_state.room_count() - 1
	_run_state._next_room_pending = true
	change_scene_to_file("res://src/game/mission.tscn")
	await scene_changed
	await _wait_for_fight()
	var menu := _pause_menu()
	var kills: int = _run_state.run_kills
	var salvage: int = _run_state.salvage
	var rooms_cleared: int = _run_state.rooms_cleared_total
	_press_key(KEY_F9)
	var destroy: Button = menu.get_node("%DestroyEnemies")
	_check(paused and menu.is_open() and destroy.visible and not destroy.disabled,
		"F9 opens the debug panel in a live combat room")
	await _capture("debug-panel")
	_click(destroy)
	_check(_enemies().is_empty(), "Destroy all enemies clears the active wave")
	await _wait_for_ending()
	_check(_flow().wave_index == 1 and _enemies().is_empty(), "the debug clear also destroys the finale reinforcements")
	_check(_run_state.run_kills == kills + 7 and _run_state.salvage == salvage + 47
		and _run_state.rooms_cleared_total == rooms_cleared + 1,
		"the debug clear records all seven kills and clears the room once")
	_check_ending("Canyons clear", "Return to base")


## D41: Abandon run ends the run as Link lost at once, with the Salvage kept and the run counted.
func _check_abandon() -> void:
	_click(_result().get_node("%Primary"))
	await scene_changed
	await _launch_from_base()
	_check_fresh_room(4, 11)
	_press_key(KEY_ESCAPE)
	await _wait_for_fight()
	_destroy(_enemies()[0])
	await physics_frame
	var menu := _pause_menu()
	_press_key(KEY_ESCAPE)
	_check(menu.is_open(), "the menu opens in run 4")
	await process_frame
	await process_frame
	_click(menu.abandon_button)
	await physics_frame
	_check(not menu.is_open() and _result().visible and paused, "Abandon run opens the end screen")
	_check_ending("Link lost", "Return to base")
	_check(_run_state.run_count == 4 and not _run_state.run_in_progress,
		"the abandoned run is counted and over")
	_check(_run_state.salvage == _expected_total and _run_state.run_salvage == _expected_run
		and _run_state.run_kills == _expected_kills and _expected_kills == 1,
		"Abandon run keeps the Salvage (%d) of the run's kill" % _run_state.salvage)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	_check(saved["salvage"] == _expected_total and not saved["run_in_progress"], "the abandoned run is saved as over")
	_check(not _flow().can_pause(), "an ended room cannot pause")


## D41: Quit to title saves a run still in progress, so Continue counts it as a link drop and keeps the
## Salvage gathered in the room.
func _check_quit_to_title() -> void:
	_click(_result().get_node("%Primary"))
	await scene_changed
	await _launch_from_base()
	_check_fresh_room(5, 11)
	_press_key(KEY_ESCAPE)
	await _wait_for_fight()
	_destroy(_enemies()[0])
	await physics_frame
	var menu := _pause_menu()
	_press_key(KEY_ESCAPE)
	await process_frame
	await process_frame
	_click(menu.quit_button)
	await scene_changed
	_check(current_scene.scene_file_path == _run_state.TITLE_PATH, "Quit to title opens the title")
	await _wait_until_running()
	_check(not paused and not _run_state.is_transitioning(), "the title runs after Quit to title")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	_check(saved["run_in_progress"] and saved["salvage"] == _expected_total and saved["run_count"] == 5,
		"Quit to title saves the run as still in progress with the Salvage kept")
	var primary: Button = current_scene.get_node("%Primary")
	_check(primary.text == "Continue", "the title offers Continue after Quit to title")
	primary.pressed.emit()
	await scene_changed
	_check(current_scene.scene_file_path == BASE_SCENE, "Continue lands at the base")
	_check(_run_state.link_dropped and not _run_state.run_in_progress and _run_state.salvage == _expected_total
		and _run_state.run_count == 5, "the quit run counts as a link drop with the Salvage kept")


## Waits for the pause to lift (a closing menu or fade releases it a few steps later).
func _wait_until_running() -> void:
	for step in range(240):
		await physics_frame
		if not paused and not _run_state.is_transitioning():
			return


func _pause_menu() -> Control:
	return current_scene.get_node("PauseMenu")


## Room 1 of a new run, still paused on the briefing.
func _check_fresh_room(run_number: int, cleared_before: int) -> void:
	var briefing: Control = current_scene.get_node("Briefing")
	var leader := _leader()
	_check(_run_state.run_count == run_number and _run_state.room_number() == 1,
		"run %d starts at room 1" % run_number)
	_check(_run_state.rooms_cleared_total == cleared_before,
		"%d rooms cleared in total carry into run %d" % [cleared_before, run_number])
	_check(paused and briefing.is_open() and briefing.line_index == 0, "a fresh run opens at briefing line one")
	_check(not _result().visible, "the result menu stays hidden until the fight ends")
	_check(_enemies().size() == 3, "room 1 has three fighters")
	_expected_run = 0
	_expected_kills = 0
	_check(_run_state.run_kills == 0 and _run_state.run_salvage == 0, "run %d's kill and Salvage tally starts at 0" % run_number)
	_check(_run_state.salvage == _expected_total, "the %d Salvage kept so far carries into run %d" % [_expected_total, run_number])
	_check_entry_edges(_enemies(), "room 1")
	_check_arena_bounds()
	_check(Hull.of(leader).fraction() == 1.0, "a new run's leader has full hull")
	var charge: RefCounted = leader.get_node("Abilities").bar
	_check(charge.full_segments() == charge.segments, "a new run's leader has full charge")


## A room reached through a beacon, in the frame it opens (the room is still frozen).
func _check_room_entry(number: int, run_number: int) -> void:
	var room: Dictionary = _run_state.current_room()
	var leader := _leader()
	var hull := Hull.of(leader)
	_check(_run_state.room_number() == number and _run_state.run_count == run_number,
		"the beacon leads to room %d of run %d" % [number, run_number])
	_check(not current_scene.get_node("Briefing").is_open(), "room %d skips the briefing" % number)
	_check(_run_state.fade_alpha() > 0.99, "room %d opens behind the fade" % number)
	_check(is_equal_approx(hull.hull, _run_state.carried_hull),
		"room %d keeps the leader's hull from the last room" % number)
	_check(hull.stage == hull.stage_for(hull.fraction()), "room %d sets the carried damage stage" % number)
	var charge: RefCounted = leader.get_node("Abilities").bar
	_check(charge.full_segments() == charge.segments, "room %d refills the charge bar" % number)
	var enemies := _enemies()
	_check(enemies.size() == _wave_size(room["waves"][0]), "room %d spawns its first wave" % number)
	_check_entry_edges(enemies, "room %d" % number)
	_check_arena_bounds()
	var layout: Dictionary = _run_state.layout(room["layout"])
	var canyon := _canyon()
	var placed := true
	for rock_name: String in layout:
		var spot := RoomLayout.expand_position(RoomLayout.to_world(layout[rock_name]))
		for path in ["Cover/" + rock_name, "CanyonArt/%s scan" % rock_name]:
			var rock: Node3D = canyon.get_node(path)
			placed = placed and Vector2(rock.position.x, rock.position.z).distance_to(Vector2(spot.x, spot.z)) < 0.01
	_check(placed, "room %d places its %s cover layout" % [number, room["layout"]])


func _check_arena_bounds() -> void:
	var right: CollisionShape3D = _canyon().get_node("Bounds/Right")
	var bottom: CollisionShape3D = _canyon().get_node("Bounds/Bottom")
	var half_width := RoomLayout.to_screen(right.position).x - (right.shape as BoxShape3D).size.x * 0.5
	var half_depth := RoomLayout.to_screen(bottom.position).y - (bottom.shape as BoxShape3D).size.z * 0.5
	_check(is_equal_approx(half_width * half_depth / (12.0 * 11.0), 5.0),
		"room %d has five times the original playable area" % _run_state.room_number())


## Ships enter at the canyon's edges; turrets stand at the wave's fixed spots (D30).
func _check_entry_edges(enemies: Array, label: String) -> void:
	var on_edges := true
	var on_spots := true
	for enemy: Node3D in enemies:
		var at := RoomLayout.to_screen(enemy.global_position) / RoomLayout.ARENA_SCALE
		if enemy.has_meta("fixed_spot"):
			var spot: Array = enemy.get_meta("fixed_spot")
			on_spots = on_spots and at.distance_to(Vector2(float(spot[0]), float(spot[1]))) < 0.01
		else:
			on_edges = on_edges and (absf(at.x) >= 9.5 or absf(at.y) >= 8.5)
	_check(on_edges, label + " enemies enter at the canyon's edges")
	_check(on_spots, label + " turrets stand at their spots")


## Destroys every wave of the room; a second wave must arrive after a break.
func _clear_waves(number: int) -> void:
	var room: Dictionary = _run_state.current_room()
	for wave_index in range(room["waves"].size()):
		var flow := _flow()
		_check(flow.wave_index == wave_index, "room %d is fighting wave %d" % [number, wave_index + 1])
		var cleared_before: int = _run_state.rooms_cleared_total
		for enemy in _enemies():
			_destroy(enemy)
		if wave_index + 1 < room["waves"].size():
			for step in range(3):
				await physics_frame
			_check(flow.stage() == RoomFlow.Stage.WAVE_BREAK and flow.beacon == null
				and not _result().visible and _run_state.rooms_cleared_total == cleared_before,
				"room %d waits for its second wave" % number)
			for step in range(240):
				await physics_frame
				if flow.wave_index == wave_index + 1:
					break
			_check(flow.wave_index == wave_index + 1 and _enemies().size() == _wave_size(room["waves"][wave_index + 1]),
				"room %d's second wave arrives" % number)
			_check_entry_edges(_enemies(), "room %d's second wave" % number)


func _check_beacon(number: int) -> void:
	var flow := _flow()
	_check(flow.beacon != null and not paused and not _result().visible,
		"clearing room %d lights an exit beacon without an end screen" % number)
	_check(_run_state.rooms_cleared_total == number, "%d rooms cleared in total" % number)
	if flow.beacon == null:
		return
	var lit := _lit_beacons()
	var rewards: Dictionary = _run_state.rewards
	if number < int(rewards["route_from_room"]):
		_check(lit.size() == 1 and lit[0].reward == "" and lit[0].icon() == null,
			"room %d offers a single plain beacon" % number)
		var spot := RoomLayout.expand_position(RoomLayout.to_world(_run_state.current_room()["exits"][0]))
		_check(lit[0].global_position.distance_to(spot) < 0.01, "the beacon stands at its room's fixed exit")
		return
	_check(lit.size() == 2, "room %d offers two beacons" % number)
	_check(_run_state.has_unlock("route_choice"), "route choice is unlocked from room %d" % number)
	var offered := {}
	var placed := true
	var labelled := true
	for index in range(lit.size()):
		var beacon: Node3D = lit[index]
		offered[beacon.reward] = true
		var spot := RoomLayout.expand_position(RoomLayout.to_world(_run_state.current_room()["exits"][index]))
		placed = placed and beacon.global_position.distance_to(spot) < 0.01
		var icon: Node3D = beacon.icon()
		labelled = labelled and icon != null and icon.get_node("RewardName").text \
			== (rewards["rewards"][beacon.reward]["name"] as String).to_upper()
	_check(offered.has("upgrade") and offered.has("repair"), "room %d offers Upgrade and Repair" % number)
	_check(placed, "room %d's route beacons stand at their fixed exits" % number)
	_check(labelled, "room %d's beacons show their reward icon and name" % number)


## The index of the preview (and beacon) entry for `reward`.
func _preview_index(reward: String) -> int:
	var entries: Array[Dictionary] = _flow().route_previews()
	for index in range(entries.size()):
		if entries[index]["reward"] == reward:
			return index
	push_error("No preview for " + reward)
	return 0


## The route preview before any beacon is touched: one entry per lit beacon, in beacon order, with each
## reward's actual summary, a compact nonmodal panel that fits the canvas, clear of the target readout
## and the instruments, and hidden under the pause menu.
func _check_preview(number: int) -> void:
	var flow := _flow()
	for step in range(3):
		await process_frame
	var shown: Control = flow.preview()
	if number < int(_run_state.rewards["route_from_room"]):
		_check(shown == null, "room %d's plain exit has no reward preview" % number)
		return
	_check(shown != null and flow.preview_shown() and flow.stage() == RoomFlow.Stage.BEACON,
		"room %d previews its routes once the beacons light" % number)
	if shown == null:
		return
	var entries: Array[Dictionary] = flow.route_previews()
	var rewards: Dictionary = _run_state.rewards
	var in_order: bool = entries.size() == flow.beacons.size()
	for index in range(mini(entries.size(), flow.beacons.size())):
		in_order = in_order and entries[index]["reward"] == flow.beacons[index].reward
	_check(in_order, "room %d's preview lists its beacons' rewards in order" % number)
	for index in range(entries.size()):
		var entry: Dictionary = entries[index]
		var reward: String = entry["reward"]
		var route := "Panel/Stack/Route%d/" % (index + 1)
		var lines: Array[String] = []
		match reward:
			"upgrade":
				var ids: Array[String] = entry["offer_ids"]
				var distinct := {}
				for id in ids:
					distinct[id] = true
					var upgrade: Dictionary = _run_state.upgrade(id)
					lines.append("%s: %s" % [upgrade["name"], upgrade["text"]])
				_check(ids.size() == 3 and distinct.size() == 3 and not ids.any(func(id: String) -> bool: return not rewards["upgrades"].has(id)),
					"the Upgrade preview names three different upgrades: %s" % ", ".join(ids))
			"repair":
				var hull := Hull.of(_leader())
				var gain := minf(hull.max_hull - hull.hull, hull.max_hull * float(rewards["rewards"]["repair"]["hull_fraction"]))
				lines.append("Hull full: restores 0" if gain <= 0.0 else "Restores %d hull" % maxi(roundi(gain), 1))
			"salvage":
				lines.append("+%d Salvage" % SALVAGE_ROUTE)
			"weapon":
				lines.append("Ravager autocannon")
		_check(entry["lines"] == lines, "the %s preview reads %s" % [reward, lines])
		_check((shown.get_node(route + "Name") as Label).text == (rewards["rewards"][reward]["name"] as String).to_upper(),
			"the %s preview is titled with the reward's name" % reward)
		var drawn := true
		for line_index in range(lines.size()):
			drawn = drawn and (shown.get_node(route + "Line%d" % (line_index + 1)) as Label).text == lines[line_index]
		_check(drawn, "the %s preview shows its summary on screen" % reward)
	var panel: Control = shown.get_node("Panel")
	var rect := panel.get_global_rect()
	var canvas := root.get_visible_rect()
	_check(canvas.encloses(rect) and rect.size.x <= 200.0 and rect.size.y <= 150.0,
		"the route preview is compact and fits the canvas (%s)" % rect)
	# The target readout is the top-right 126 x 40 box; the instruments start near y 290.
	var target := Rect2(canvas.end.x - 14.0 - 126.0, 14.0, 126.0, 40.0)
	_check(not rect.intersects(target) and rect.end.y < 285.0, "the route preview clears the target readout and instruments")
	var passive := shown.mouse_filter == Control.MOUSE_FILTER_IGNORE
	for control in _controls_under(shown):
		passive = passive and control.mouse_filter == Control.MOUSE_FILTER_IGNORE
	_check(passive, "the route preview never takes the mouse")
	if number != int(rewards["route_from_room"]) or _run_state.run_count != 1:
		return
	# The pause menu hides it, and it returns when the room runs again.
	var menu := _pause_menu()
	_press_key(KEY_ESCAPE)
	_check(menu.is_open() and not shown.visible, "the pause menu hides the route preview")
	_press_key(KEY_ESCAPE)
	await _wait_until_running()
	await process_frame
	_check(not menu.is_open() and shown.visible, "the route preview returns after the pause menu")


func _controls_under(node: Node) -> Array[Control]:
	var found: Array[Control] = []
	for child in node.get_children():
		if child is Control:
			found.append(child)
		found.append_array(_controls_under(child))
	return found


## Captures the room-4 preview in a 1280 x 800 and a 1920 x 1080 window (windowed runs only). The canvas
## is 640 x 360 either way, so the panel rect is checked again at each size.
func _capture_preview_sizes() -> void:
	if _capture_directory.is_empty():
		return
	var original := root.size
	for size: Vector2i in [Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = size
		for step in range(4):
			await process_frame
		var shown: Control = _flow().preview()
		_check(shown != null and shown.visible and root.get_visible_rect().encloses(shown.get_node("Panel").get_global_rect()),
			"the route preview is visible and inside the canvas at %dx%d" % [size.x, size.y])
		await _capture("route-preview-%dx%d" % [size.x, size.y])
	root.size = original
	for step in range(4):
		await process_frame


## Every exit beacon lit in the room.
func _lit_beacons() -> Array[Node3D]:
	var lit: Array[Node3D] = []
	for child in _canyon().get_children():
		if child.scene_file_path == BEACON_SCENE and not child.is_queued_for_deletion():
			lit.append(child)
	return lit


func _route_beacon(reward: String) -> Node3D:
	for beacon in _lit_beacons():
		if beacon.reward == reward:
			return beacon
	push_error("No beacon offers " + reward)
	return null


## Puts the leader just below `beacon`, on a lane the cover layouts keep clear, and holds the move
## action toward it until `arrived` returns true. Returns the leader's hull when the beacon was
## entered (after the route's own handlers ran).
func _fly_into(beacon: Node3D, arrived: Callable) -> float:
	var leader := _leader()
	var spot := RoomLayout.to_screen(beacon.global_position)
	leader.global_position = RoomLayout.to_world([spot.x, spot.y + 2.0], leader.global_position.y)
	leader.velocity = Vector3.ZERO
	var at_entry := {"hull": -1.0}  # lambdas capture locals by value
	beacon.entered.connect(func() -> void: at_entry["hull"] = Hull.of(leader).hull)
	Input.action_press("move_up")
	for step in range(240):
		await physics_frame
		if arrived.call():
			break
	return at_entry["hull"]


## Takes the beacon offering `reward` ("" is the plain beacon) and waits for the next room.
func _take_beacon(reward: String) -> void:
	var at_entry: float = await _fly_into(_route_beacon(reward), _run_state.is_transitioning)
	_check(_run_state.is_transitioning(), "flying up into the beacon takes the route")
	_check(at_entry > 0.0 and is_equal_approx(_run_state.carried_hull, at_entry),
		"the beacon carries the leader's hull")
	_check(paused, "the room freezes while it fades out")
	await _leave_room()


func _take_repair_route() -> void:
	var hull := Hull.of(_leader())
	var line: Label = _flow().preview().get_node("Panel/Stack/Route%d/Line1" % (_preview_index("repair") + 1))
	# The preview follows the hull: full hull restores nothing, a small gap is restored in full and
	# a large one by the route's 40%.
	hull.repair(hull.max_hull)
	_check(line.text == "Hull full: restores 0" and _flow().route_previews()[_preview_index("repair")]["lines"] == ["Hull full: restores 0"],
		"the Repair preview restores 0 at full hull")
	hull.take_damage(Damage.new(5.0))
	_check(line.text == "Restores 5 hull", "the Repair preview shows the 5 hull missing, not the full 40%%: %s" % line.text)
	hull.take_damage(Damage.new(hull.hull - hull.max_hull * BEFORE_REPAIR))
	var before: float = hull.hull
	_check(line.text == "Restores %d hull" % roundi(hull.max_hull * float(_run_state.rewards["rewards"]["repair"]["hull_fraction"])),
		"the Repair preview follows damage taken while the beacons are lit: %s" % line.text)
	var at_entry: float = await _fly_into(_route_beacon("repair"), _run_state.is_transitioning)
	_check(_flow().preview() == null, "entering the Repair beacon frees the preview")
	var restored: float = hull.max_hull * float(_run_state.rewards["rewards"]["repair"]["hull_fraction"])
	_check(_run_state.is_transitioning() and is_equal_approx(at_entry, before + restored)
		and is_equal_approx(_run_state.carried_hull, before + restored),
		"Repair restores 40%% hull (%.0f to %.0f of %.0f)" % [before, _run_state.carried_hull, hull.max_hull])
	_check(hull.stage == hull.stage_for(hull.fraction()), "Repair restores the damage stage")
	await _leave_room()


## Takes the Upgrade route and picks option `index` (or the `prefer` upgrade when offered) with a
## click or its number key. Returns the id.
func _take_upgrade_route(index: int, by_key: bool, prefer := "") -> String:
	var flow := _flow()
	var panel: Control = current_scene.get_node("RewardPanel")
	var hull := Hull.of(_leader())
	var before: float = hull.hull
	var max_before: float = hull.max_hull
	var shown: Dictionary = flow.route_previews()[_preview_index("upgrade")]
	var taken_before: int = _run_state.upgrades_taken.size()
	await _fly_into(_route_beacon("upgrade"), func() -> bool: return panel.is_open())
	_check(panel.is_open() and paused and flow.stage() == RoomFlow.Stage.CHOOSING
		and not _run_state.is_transitioning(), "the Upgrade beacon pauses on the upgrade panel")
	_check(flow.preview() == null, "entering the Upgrade beacon frees the preview before the panel opens")
	var options: Array[String] = panel.options
	var same: bool = options == shown["offer_ids"]
	for option_index in range(options.size()):
		var entry: Dictionary = _run_state.upgrade(options[option_index])
		same = same and panel.button(option_index).find_child("Name", true, false).text == entry["name"] \
			and panel.button(option_index).find_child("Text", true, false).text == entry["text"] \
			and shown["lines"][option_index] == "%s: %s" % [entry["name"], entry["text"]]
	_check(same, "the panel offers the same three upgrades the preview showed: %s" % ", ".join(options))
	var distinct := {}
	for id in options:
		distinct[id] = _run_state.rewards["upgrades"].has(id)
	_check(options.size() == 3 and distinct.size() == 3 and not distinct.values().has(false),
		"the panel offers three different upgrades: %s" % ", ".join(options))
	_check(root.gui_get_focus_owner() == panel.button(0), "the first upgrade has keyboard focus")
	_press_key(KEY_ESCAPE)
	_check(panel.is_open() and not _pause_menu().is_open() and paused and not _flow().can_pause(),
		"Esc at the Upgrade panel does not stack the pause menu on it")
	var panel_rect: Rect2 = panel.get_node("%Panel").get_global_rect()
	_check(root.get_visible_rect().encloses(panel_rect), "the upgrade panel fits inside the canvas")
	if options.has(prefer):
		index = options.find(prefer)
	var picked := options[index]
	await _capture("upgrade-panel-room%d" % _run_state.room_number())
	if by_key:
		_press_key(KEY_1 + index)
	else:
		_click(panel.button(index))
	for step in range(10):
		await physics_frame
		if _run_state.is_transitioning():
			break
	_check(not panel.is_open() and _run_state.is_transitioning() and _run_state.upgrades_taken.back() == picked
		and _run_state.upgrades_taken.size() == taken_before + 1,
		"%s picks %s once and leaves the room" % ["key %d" % (index + 1) if by_key else "a click", picked])
	var gained := 0.0
	for effect: Dictionary in _run_state.upgrade(picked)["effects"]:
		if effect["stat"] == "max_hull":
			gained = max_before * (float(effect["multiply"]) - 1.0)
	_check(is_equal_approx(_run_state.carried_hull, before + gained),
		"the upgrade's hull carries out of the room (%.0f to %.0f)" % [before, _run_state.carried_hull])
	await _leave_room()
	return picked


## Takes the Salvage route: its beacon is labelled, and flying in pays the lump with the room's hull.
func _take_salvage_route() -> void:
	var lit := _lit_beacons()
	var salvage_beacon := _route_beacon("salvage")
	var icon: Node3D = salvage_beacon.icon()
	_check(lit.size() == 2 and icon != null and icon.get_node("RewardName").text == "SALVAGE"
		and salvage_beacon.icon_shape == "stack", "the Salvage beacon shows its stack icon and name")
	var total: int = _run_state.salvage
	var run_total: int = _run_state.run_salvage
	var kills: int = _run_state.run_kills
	await _fly_into(salvage_beacon, _run_state.is_transitioning)
	_check(_flow().preview() == null, "entering the Salvage beacon frees the preview")
	_expected_total += SALVAGE_ROUTE
	_expected_run += SALVAGE_ROUTE
	_check(_run_state.is_transitioning() and _run_state.salvage == total + SALVAGE_ROUTE
		and _run_state.run_salvage == run_total + SALVAGE_ROUTE and _run_state.run_kills == kills,
		"the Salvage route adds %d Salvage to the total and the run, with no kill" % SALVAGE_ROUTE)
	await _leave_room()


func _leave_room() -> void:
	await scene_changed
	Input.action_release("move_up")


func _wait_for_beacon() -> void:
	for step in range(240):
		await physics_frame
		if _flow().beacon != null:
			await _dismiss_lines()
			return


func _wait_for_fight() -> void:
	for step in range(90):
		await physics_frame
		if not paused and not current_scene.get_node("Briefing").is_open() and _run_state.fade_alpha() == 0.0 \
				and _flow().stage() == RoomFlow.Stage.FIGHT:
			break
	await _dismiss_lines()
	_check(not paused and not current_scene.get_node("Briefing").is_open(), "the fight starts")
	_check(_run_state.fade_alpha() == 0.0, "the fade has cleared")


## The end screen waits for the last explosion (data/fx.json "endings").
func _wait_for_ending() -> void:
	var box: Control = current_scene.get_node("Briefing")
	for step in range(240):
		await physics_frame
		if paused and _result().visible:
			# After a run line the screen can open in this very step; let its buttons lay out.
			await process_frame
			await process_frame
			return
		if box.is_open():
			_note_lines()
			_lines_opened += 1
			box.skip()


## Gives the room a moment to open any of Ines's run lines (D31), notes where each was first heard,
## skips the box and waits until the room runs again.
func _dismiss_lines() -> void:
	var box: Control = current_scene.get_node("Briefing")
	for frame in range(3):
		await process_frame
	_note_lines()
	if not box.is_open():
		return
	_check(paused, "a run line pauses the room")
	_lines_opened += 1
	box.skip()
	for step in range(6):
		await physics_frame


func _note_lines() -> void:
	for id: String in _run_state.lines_heard:
		if not _line_rooms.has(id):
			_line_rooms[id] = _run_state.room_number()


func _check_ending(headline: String, primary_text: String) -> void:
	var result := _result()
	_check(result.visible and paused, "the ending pauses combat")
	_check(result.get_node("%Title").text == headline, "the ending reads " + headline)
	_check(result.get_node("%Primary").text == primary_text, "the ending offers " + primary_text)
	_check(not result.get_node("%Quit").visible, "the ending has the one button")
	var tally := "Rooms cleared  %d\nEnemies destroyed  %d\nSalvage recovered  %d" % [
		_run_state.run_rooms, _run_state.run_kills, _run_state.run_salvage]
	_check(result.report_text().begins_with(tally)
		and result.get_node("%Report").text == result.report_text(), "the ending shows the run report")
	_check(root.gui_get_focus_owner() == result.get_node("%Primary"), primary_text + " has keyboard focus")
	_press_key(KEY_ESCAPE)
	_check(not _pause_menu().is_open() and paused and result.visible, "Esc does not pause over an end screen")


func _destroy(enemy: Node) -> void:
	var hull := Hull.of(enemy)
	var kind: String = enemy.get_meta("kind", "")
	var before: int = _run_state.salvage
	hull.take_damage(Damage.new(hull.max_hull))
	if kind == "":
		return
	var paid: int = _run_state.salvage - before
	_expected_total += KILL_VALUES[kind]
	_expected_run += KILL_VALUES[kind]
	_expected_kills += 1
	if not _kinds_checked.has(kind):
		_kinds_checked[kind] = true
		_check(paid == KILL_VALUES[kind], "a %s pays %d Salvage (%d)" % [kind, KILL_VALUES[kind], paid])
	elif paid != KILL_VALUES[kind]:
		_check(false, "a %s paid %d Salvage instead of %d" % [kind, paid, KILL_VALUES[kind]])


# --- helpers ---------------------------------------------------------------------------------------

func _capture(name: String) -> void:
	if _capture_directory.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	if name in ["title", "canyons-clear", "link-lost"]:
		var menu := current_scene if name == "title" else _result()
		var panel: Control = menu.get_node("%Panel")
		var title: Label = menu.get_node("%Title")
		var primary: Button = menu.get_node("%Primary")
		var quit_button: Button = menu.get_node("%Quit")
		var panel_rect := panel.get_global_rect()
		_check(root.get_visible_rect().encloses(panel_rect), name + " panel fits inside the canvas")
		var controls: Array[Control] = [title, primary]
		if name == "title":
			controls.append(quit_button)
			_check(not primary.get_global_rect().intersects(quit_button.get_global_rect()), name + " actions have separate hit areas")
		else:
			controls.append(menu.get_node("%Report"))
		for control: Control in controls:
			_check(panel_rect.encloses(control.get_global_rect()), "%s %s fits inside the panel" % [name, control.name])
	var path := _capture_directory.path_join(name + ".png")
	_check(WindowCapture.save(root, path) == OK, "saved " + path)


## Flies the drone onto the base's Launch pad and waits for the fade into room 1 of a new run.
func _launch_from_base() -> void:
	# Ines's first arrival lines (D43) pause the base once the fade ends: wait for them and skip them.
	var base_box: Control = current_scene.get_node("Briefing")
	var calm := 0
	for step in range(2000):
		if base_box.is_open():
			break
		calm = calm + 1 if _run_state.fade_alpha() == 0.0 and not _run_state.is_transitioning() else 0
		if calm >= 30:
			break
		await physics_frame
	if base_box.is_open():
		base_box.skip()
		for step in range(6):
			await physics_frame
	var leader := _leader()
	leader.global_position = RoomLayout.to_world(_run_state.base["buildings"]["pad"]["spot"], leader.global_position.y)
	await scene_changed


## The room flow's ending: the result has one button, so the test ends itself.
func _finish(success: String) -> void:
	SaveGame.erase()
	if _failures > 0:
		quit(1)
		return
	print(success)
	quit()


func _quit_with(button: Button, success: String) -> void:
	# Quit must terminate the tree before the next timer.
	SaveGame.erase()
	if _failures > 0:
		quit(1)
		return
	print(success)
	create_timer(0.1).timeout.connect(_quit_failed)
	_click(button)


func _canyon() -> Node3D:
	return current_scene.get_node("RoomViewport/CanyonRoom")


func _leader() -> Node3D:
	return _canyon().get_node("Leader")


func _enemies() -> Array:
	var living := []
	for enemy in _canyon().get_node("Enemies").get_children():
		if not enemy.is_queued_for_deletion() and Hull.of(enemy).is_alive():
			living.append(enemy)
	return living


func _flow() -> Node:
	return current_scene.get_node("RoomFlow")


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


func _click(button: Button) -> void:
	_click_at(button.get_global_rect().get_center())


func _click_at(position: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = position
		event.global_position = position
		event.pressed = pressed
		root.push_input(event, true)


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
	push_error("Quit failed to close the menu.")
	quit(1)
