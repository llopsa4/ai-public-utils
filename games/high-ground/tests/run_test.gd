extends SceneTree
## HG5: the timed run and recruitment. Loads the startup arena, switches off the live keyboard and the run's
## own physics step, then drives the clock with `run.step()` in lockstep with real physics frames, so the squad,
## targets and autofire step on their own exactly as they do in play. Checks a seeded 90-second run: the start,
## seeded and distinct offers at 15 s and 50 s, the clock and combat stopping during a choice, the HUD
## relaying the pick (a key and a button), safe spawn points, three controllable robots, the results at 90 s
## and a full restart that restores the arena and the roster. HG6 adds the upgrades at 35 s and 70 s: the data and
## timeline, a squad effect taken before the second recruit (inherited by the recruit) and a personal effect
## after it (on the chosen slot only), recipient selection and its back step, the pauses, the exclusion of earned
## effects over many seeds, the HUD, and the reset on a restart.
## Headless: godot.cmd --headless --path . --script res://tests/run_test.gd

const STEP := 1.0 / 60.0
const SEED := 4242
const START_POINT := Vector3(2, 0, 5)

var run: Run
var squad: Squad
var targets: Targets
var autofire: Autofire
var hud: RunHud
var west: Perch
var east: Perch
var first_offers: Array[String] = []
var results_signal := -1
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if change_scene_to_file("res://src/arena/arena.tscn") != OK:
		_fail("Could not load the arena.")
		_finish()
		return
	await scene_changed
	await physics_frame
	await physics_frame
	run = current_scene.get_node("Run") as Run
	squad = current_scene.get_node("Squad") as Squad
	targets = current_scene.get_node("Targets") as Targets
	autofire = current_scene.get_node("Autofire") as Autofire
	hud = current_scene.get_node("RunHud") as RunHud
	west = current_scene.get_node("Perches/WestPerch") as Perch
	east = current_scene.get_node("Perches/EastPerch") as Perch
	squad.live_input = false
	run.set_physics_process(false)
	run.results_shown.connect(func(destroyed: int) -> void: results_signal = destroyed)

	_test_wiring()
	await _test_approved_chassis()
	_test_world_scale()
	_test_seeded_draws()
	await _test_upgrade_data_and_timeline()
	await _test_upgrade_scopes()
	await _test_upgrade_exclusion()
	await _test_spawn_points()
	await _test_first_recruit()
	await _test_second_recruit_and_results()
	await _test_restart()
	_finish()


func _test_world_scale() -> void:
	var scale_button := hud.get_node("Top/Row/WorldScale") as Button
	var canvas_size := root.get_visible_rect().size
	_check(is_equal_approx(root.scaling_3d_scale, 1.0), "Default world scale should be 100%.")
	scale_button.pressed.emit()
	_check(is_equal_approx(root.scaling_3d_scale, 0.67), "The world scale button should switch to 67%.")
	_check(root.get_visible_rect().size == canvas_size and scale_button.text == "3D 67%",
			"World scaling should preserve the HUD canvas size and show the selected scale.")
	scale_button.pressed.emit()
	_check(is_equal_approx(root.scaling_3d_scale, 1.0), "The world scale button should return to 100%.")


# The data file, the merged timeline of recruit and upgrade events, and the numbers of the four effects.
func _test_upgrade_data_and_timeline() -> void:
	var data := Run._read_upgrade_data()
	_check(data["times"] == [35.0, 70.0], "The upgrade file should hold the 35 s and 70 s times.")
	var squad_ids: Array = data["squad"].keys()
	var personal_ids: Array = data["individual"].keys()
	_check(squad_ids == ["damage", "range"] and personal_ids == ["fire_rate", "dash_cooldown"], "The pools should be damage and range, and fire rate and dash cooldown (%s, %s)." % [squad_ids, personal_ids])
	_check(data["squad"]["damage"]["stat"] == "damage" and data["squad"]["damage"]["add"] == 1, "The squad damage upgrade should add 1.")
	_check(data["squad"]["range"]["stat"] == "range" and data["squad"]["range"]["add"] == 2.0, "The squad range upgrade should add 2 m.")
	_check(data["individual"]["fire_rate"]["stat"] == "shot_interval" and data["individual"]["fire_rate"]["scale"] == 0.8, "The fire rate upgrade should cut the interval by 20 percent.")
	_check(data["individual"]["dash_cooldown"]["stat"] == "dash_cooldown" and data["individual"]["dash_cooldown"]["scale"] == 0.8, "The dash upgrade should cut the cooldown by 20 percent.")

	# Every event stops the clock at exactly its own time, in order, with the right kind of choice.
	run.begin(SEED)
	await physics_frame
	var seen: Array = []
	for _i in 4:
		run.step(100.0)
		seen.append([run.elapsed, run.choice])
		if run.choice == Run.Choice.RECRUIT:
			run.choose(0)
			await physics_frame
		else:
			run.choose_upgrade(0)
			if run.choice == Run.Choice.RECIPIENT:
				run.choose_recipient(0)
	var expected := [[15.0, Run.Choice.RECRUIT], [35.0, Run.Choice.UPGRADE], [50.0, Run.Choice.RECRUIT], [70.0, Run.Choice.UPGRADE]]
	_check(seen == expected, "The events should open at 15, 35, 50 and 70 s in order (%s)." % [seen])
	run.step(100.0)
	_check(run.state == Run.State.RESULTS and run.elapsed == 90.0, "The results should still follow at 90 s.")
	run.begin(SEED)
	await physics_frame


# The brief's run: a squad effect before the second recruit and a personal effect after it.
func _test_upgrade_scopes() -> void:
	run.begin(SEED)
	await physics_frame
	run.step(100.0)
	run.choose(0)
	await physics_frame
	run.step(100.0)
	_check(run.state == Run.State.CHOOSING and run.choice == Run.Choice.UPGRADE and run.elapsed == 35.0, "The first upgrade choice should open at 35 s.")
	_check(run.upgrade_offers.size() == 2 and run.upgrade_offers[0]["scope"] == "squad" and run.upgrade_offers[1]["scope"] == "individual", "It should offer one squad and one individual upgrade (%s)." % [run.upgrade_offers])
	_check(not run.combat_active and not squad.is_physics_processing() and not targets.is_physics_processing() and not autofire.is_physics_processing() and not squad.is_processing_unhandled_input(), "Combat and input should stop during the upgrade choice.")
	_check(run.choose(0) == null and not run.choose_upgrade(2) and not run.choose_upgrade(-1) and not run.choose_recipient(0) and not run.back_to_offers(), "A recruit pick, a wrong index, a recipient or a back step should do nothing at the offer step.")
	var before := _world_snapshot()
	for _i in 30:
		run.step(STEP)
		await physics_frame
	_check(_world_snapshot() == before and run.elapsed == 35.0, "Nothing should advance during the upgrade choice.")

	var squad_id: String = run.upgrade_offers[0]["id"]
	var personal_id: String = run.upgrade_offers[1]["id"]
	var stats_before := _all_stats()
	_check(run.choose_upgrade(0), "Taking the squad offer should work.")
	_check(run.state == Run.State.RUNNING and run.choice == Run.Choice.NONE and run.combat_active, "A squad upgrade should resume the run at once (no recipient step).")
	_check(run.squad_upgrades == [squad_id] and run.personal_upgrades.is_empty(), "Only the squad effect should be earned.")
	for robot in squad.robots:
		if robot != null:
			_check_squad_effect(robot, "Every robot should carry the squad effect (slot %d)." % (robot.slot + 1))
	var after := _all_stats()
	for slot in 2:
		_check(after[slot][2] == stats_before[slot][2] and after[slot][3] == stats_before[slot][3], "A squad effect should not touch the shot interval or the dash cooldown.")

	# The next recruit inherits it.
	run.step(100.0)
	_check(run.choice == Run.Choice.RECRUIT and run.elapsed == 50.0, "The second recruitment should follow at 50 s.")
	var recruit := run.choose(0)
	await physics_frame
	_check(recruit != null and recruit.slot == 2, "The second recruit should fill slot 3.")
	_check_squad_effect(recruit, "The later recruit should inherit the squad effect.")
	_check(recruit.shot_interval == recruit.base_shot_interval and recruit.dash_cooldown == recruit.base_dash_cooldown, "The recruit should have no personal effect.")

	# The personal effect after it: offers exclude the squad effect already taken.
	run.step(100.0)
	_check(run.choice == Run.Choice.UPGRADE and run.elapsed == 70.0, "The second upgrade choice should open at 70 s.")
	_check(run.upgrade_offers[0]["scope"] == "squad" and run.upgrade_offers[0]["id"] != squad_id, "The squad offer should not repeat the earned effect (%s)." % [run.upgrade_offers[0]["id"]])
	_check(run.upgrade_offers[1]["scope"] == "individual", "An individual offer should still be made.")
	var second_personal: String = run.upgrade_offers[1]["id"]
	var personal_stats := _all_stats()
	_check(run.choose_upgrade(1), "Taking the individual offer should work.")
	_check(run.state == Run.State.CHOOSING and run.choice == Run.Choice.RECIPIENT and run.pending_upgrade["id"] == second_personal, "An individual upgrade should ask for a recipient.")
	_check(not run.combat_active and not squad.is_physics_processing(), "The run should stay paused while the recipient is chosen.")
	var frozen := _world_snapshot()
	run.step(20.0)
	_check(run.elapsed == 70.0 and _world_snapshot() == frozen, "The clock should stand still while the recipient is chosen.")
	_check(not run.choose_recipient(3) and not run.choose_recipient(-1) and run.choice == Run.Choice.RECIPIENT, "An unknown slot should not take the upgrade.")
	_check(_all_stats() == personal_stats, "Nothing should change before a recipient is picked.")
	_check(run.back_to_offers() and run.choice == Run.Choice.UPGRADE and run.pending_upgrade.is_empty() and run.personal_upgrades.is_empty(), "Back should return to the two offers with nothing earned.")
	_check(run.choose_upgrade(1) and run.choice == Run.Choice.RECIPIENT, "The individual offer should be takeable again.")
	_check(run.choose_recipient(1), "Giving it to slot 2 should work.")
	_check(run.state == Run.State.RUNNING and run.choice == Run.Choice.NONE and run.combat_active, "The run should resume after the recipient is picked.")
	_check(run.personal_upgrades == [{"id": second_personal, "slot": 1}], "The effect should be tied to slot 2 (%s)." % [run.personal_upgrades])
	var final := _all_stats()
	_check(final[0][2] == personal_stats[0][2] and final[0][3] == personal_stats[0][3], "Slot 1 should keep its own shot interval and dash cooldown.")
	_check(final[2][2] == personal_stats[2][2] and final[2][3] == personal_stats[2][3], "Slot 3 should keep its own shot interval and dash cooldown.")
	var chosen := squad.get_robot(1)
	if second_personal == "fire_rate":
		_check(is_equal_approx(chosen.shot_interval, chosen.base_shot_interval * 0.8) and chosen.dash_cooldown == chosen.base_dash_cooldown, "Slot 2 should fire 20 percent faster only.")
	else:
		_check(is_equal_approx(chosen.dash_cooldown, chosen.base_dash_cooldown * 0.8) and chosen.shot_interval == chosen.base_shot_interval, "Slot 2 should dash 20 percent sooner only.")
	for robot in squad.robots:
		_check_squad_effect(robot, "The squad effect should stay active beside the personal one (slot %d)." % (robot.slot + 1))

	# The numbers reach the live combat and dash settings.
	if second_personal == "dash_cooldown":
		_check(chosen.try_dash(Vector3(1, 0, 0)) and is_equal_approx(chosen.cooldown_left, chosen.base_dash_cooldown * 0.8), "A dash should start the shortened cooldown.")
	hud.refresh()
	_check(hud.slot_labels[1].text.contains(run.upgrade_info("individual", second_personal)["name"]), "The HUD slot should name the personal upgrade.")
	_check(not hud.slot_labels[0].text.contains(run.upgrade_info("individual", second_personal)["name"]), "Other slots should not name it.")
	_check(hud._squad_upgrades.text == "Squad: " + run.upgrade_info("squad", squad_id)["name"], "The HUD should name the squad upgrade (%s)." % hud._squad_upgrades.text)
	run.begin(SEED)
	await physics_frame
	_check(run.squad_upgrades.is_empty() and run.personal_upgrades.is_empty(), "A new run should start with no upgrades.")
	_check(_all_stats()[0] == [1, 8.0, 0.5, 1.5], "A new run should start with the base balanced stats (%s)." % [_all_stats()[0]])


# Over many seeds, with the first upgrade of either scope: an earned effect never reappears, both scopes keep
# offering, and the same seed repeats its draws.
func _test_upgrade_exclusion() -> void:
	var draws := {}
	for seed_value in 24:
		run.begin(seed_value)
		await physics_frame
		run.step(100.0)
		run.choose(0)
		await physics_frame
		run.step(100.0)
		var first := run.upgrade_offers.duplicate(true)
		var pick := seed_value % 2
		var picked_id: String = first[pick]["id"]
		run.choose_upgrade(pick)
		if pick == 1:
			run.choose_recipient(seed_value % 2)
		run.step(100.0)
		run.choose(0)
		await physics_frame
		run.step(100.0)
		var second := run.upgrade_offers.duplicate(true)
		_check(first.size() == 2 and second.size() == 2, "Seed %d should offer both scopes at both times." % seed_value)
		_check(second[0]["scope"] == "squad" and second[1]["scope"] == "individual", "Seed %d should keep the squad then individual order." % seed_value)
		var earned: Array[String] = [picked_id]
		for offer in second:
			_check(not earned.has(offer["id"]), "Seed %d offered the earned effect %s again." % [seed_value, offer["id"]])
		# The scope not taken at 35 s repeats its offer's pool minus nothing; the taken scope offers the other effect.
		_check(second[pick]["id"] != first[pick]["id"], "Seed %d should offer the other effect in the scope it took." % seed_value)
		draws[seed_value] = [first, second]
	for seed_value in [0, 7, 19]:
		run.begin(seed_value)
		await physics_frame
		run.step(100.0)
		run.choose(0)
		await physics_frame
		run.step(100.0)
		_check(run.upgrade_offers == draws[seed_value][0], "Seed %d should repeat its first upgrade offers." % seed_value)
	var variety := {}
	for seed_value in draws:
		variety[str([draws[seed_value][0][0]["id"], draws[seed_value][0][1]["id"]])] = true
	_check(variety.size() >= 3, "Different seeds should vary the first offers (%d combinations)." % variety.size())
	run.begin(SEED)
	await physics_frame


# The 35 s upgrade through the HUD: the panel, a wrong key, and a click on the squad offer.
func _take_squad_upgrade_through_hud() -> void:
	hud.refresh()
	_check(hud._choice.visible and hud._dim.visible and hud.offer_buttons.size() == 2, "The upgrade panel should show two offers.")
	_check(hud._choice_title.text == "Choose an upgrade" and hud.offer_buttons[0].text.contains("Squad") and hud.offer_buttons[1].text.contains("One robot"), "The panel should label the squad and individual offers (%s)." % hud.offer_buttons[0].text)
	_check(hud.offer_buttons[0].text.contains(run.upgrade_offers[0]["name"]) and hud.offer_buttons[0].text.contains(run.upgrade_offers[0]["text"]), "The squad button should name its effect.")
	var before := _world_snapshot()
	for _i in 60:
		run.step(STEP)
		await physics_frame
	_check(_world_snapshot() == before and run.elapsed == 35.0, "Nothing should advance during the upgrade choice.")
	var key := InputEventAction.new()
	key.action = "select_3"
	key.pressed = true
	hud._unhandled_input(key)
	_check(run.state == Run.State.CHOOSING and run.choice == Run.Choice.UPGRADE, "Key 3 should do nothing with two offers.")
	var squad_id: String = run.upgrade_offers[0]["id"]
	hud.offer_buttons[0].pressed.emit()
	await physics_frame
	_check(run.state == Run.State.RUNNING and not hud._choice.visible and run.squad_upgrades == [squad_id], "Clicking the squad offer should take it and close the panel.")
	hud.refresh()
	_check(hud._squad_upgrades.text.contains(run.upgrade_info("squad", squad_id)["name"]), "The HUD should show the squad upgrade.")
	for robot in squad.robots:
		if robot != null:
			_check_squad_effect(robot, "Every robot should carry the squad effect (slot %d)." % (robot.slot + 1))
	_check(hud.slot_labels[0].text.contains("Dmg") and hud.slot_labels[0].text.contains("Rng"), "The slots should show the weapon.")


# The 70 s upgrade through the HUD: the recipient panel for slot `slot`, Esc back, then a number key.
func _take_personal_upgrade_through_hud(slot: int) -> void:
	hud.refresh()
	var personal_id: String = run.upgrade_offers[1]["id"]
	hud.offer_buttons[1].pressed.emit()
	await physics_frame
	hud.refresh()
	_check(run.choice == Run.Choice.RECIPIENT and hud._choice.visible and hud.offer_buttons.size() == 3 and hud.back_button != null, "The recipient panel should list the three slots and a back button.")
	_check(hud._choice_title.text.contains(run.upgrade_info("individual", personal_id)["name"]), "The recipient panel should name the upgrade.")
	for index in 3:
		_check(not hud.offer_buttons[index].disabled, "Slot %d should be a valid recipient." % (index + 1))
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	hud._unhandled_input(cancel)
	await physics_frame
	_check(run.choice == Run.Choice.UPGRADE and hud.offer_buttons.size() == 2 and hud.back_button == null, "Esc should return to the two offers.")
	hud.offer_buttons[1].pressed.emit()
	await physics_frame
	var before := _all_stats()
	var key := InputEventAction.new()
	key.action = "select_%d" % (slot + 1)
	key.pressed = true
	hud._unhandled_input(key)
	await physics_frame
	_check(run.state == Run.State.RUNNING and run.personal_upgrades == [{"id": personal_id, "slot": slot}], "The number key should give the upgrade to slot %d." % (slot + 1))
	var after := _all_stats()
	for other in 3:
		if other != slot:
			_check(after[other] == before[other], "Slot %d should be unchanged by an upgrade for slot %d." % [other + 1, slot + 1])
	_check(after[slot] != before[slot], "The chosen slot should change.")
	hud.refresh()
	_check(hud.slot_labels[slot].text.contains(run.upgrade_info("individual", personal_id)["name"]), "The chosen slot should name the upgrade.")
	for other in 3:
		if other != slot:
			_check(not hud.slot_labels[other].text.contains(run.upgrade_info("individual", personal_id)["name"]), "Slot %d should not name it." % (other + 1))


# Every robot's [damage, range, shot interval, dash cooldown], null slots as an empty array.
func _all_stats() -> Array:
	var stats: Array = []
	for robot in squad.robots:
		stats.append([robot.damage, robot.weapon_range, robot.shot_interval, robot.dash_cooldown] if robot != null else [])
	return stats


# The robot carries every earned squad effect on top of its variant's own damage and range.
func _check_squad_effect(robot: Robot, message: String) -> void:
	var damage := robot.base_damage + (1 if run.squad_upgrades.has("damage") else 0)
	var weapon_range := robot.base_range + (2.0 if run.squad_upgrades.has("range") else 0.0)
	_check(robot.damage == damage and is_equal_approx(robot.weapon_range, weapon_range), "%s (damage %d, range %s)" % [message, robot.damage, robot.weapon_range])



func _test_wiring() -> void:
	_check(run != null and hud != null, "The arena should hold a Run and a RunHud.")
	_check(run.squad == squad and run.targets == targets and run.autofire == autofire, "Run should find the squad, targets and autofire.")
	_check(hud.run == run and hud.squad == squad, "The HUD should find the run and the squad.")
	_check(run.duration == 90.0 and run.recruit_times == [15.0, 50.0], "The timeline should come from the data file.")
	_check(run.upgrade_times == [35.0, 70.0], "The upgrade times should come from the data file.")
	_check(run.recruit_pool == ["rapid", "heavy", "longshot"], "The recruit pool should hold the three variants.")
	for id in run.recruit_pool:
		_check(Robot.load_data()["variants"].has(id), "Variant %s should be in the data file." % id)
	var heavy: Dictionary = Robot.load_data()["variants"]["heavy"]
	var rapid: Dictionary = Robot.load_data()["variants"]["rapid"]
	var longshot: Dictionary = Robot.load_data()["variants"]["longshot"]
	_check(heavy["damage"] == 2 and rapid["shot_interval"] == 0.35 and longshot["range"] == 11.0, "The variants should follow the design tuning.")
	run.begin(SEED)
	_check(run.seed_value == SEED and run.state == Run.State.RUNNING and run.elapsed == 0.0, "A seeded run should start running at zero.")
	_check(squad.robot_count() == 1 and squad.get_robot(0).variant_id == "balanced", "The run should begin with one balanced robot.")
	_check(squad.get_robot(0).global_position.is_equal_approx(START_POINT), "The starter should stand on its spawn marker.")
	_check(run.unowned_variants().size() == 3, "All three variants should be unowned at the start.")
	run.begin(-1)
	_check(run.seed_value >= 0, "A negative seed should draw a fresh one.")


func _test_approved_chassis() -> void:
	# Exercise the starter, real recruit panel and restart in a normal run.
	var starter := squad.get_robot(0)
	var trike := starter.get_node_or_null("ScrapChassis")
	_check(starter.variant_name == "Booster Trike" and trike != null,
			"Normal runs should start with the grounded trike chassis.")
	var offer_index := -1
	for seed_value in 16:
		run.begin(seed_value)
		run.step(run.recruit_times[0])
		offer_index = run.offers.find("rapid")
		if offer_index >= 0:
			break
	_check(offer_index >= 0, "The interceptor should be available from the normal recruitment pool.")
	if offer_index < 0:
		run.restart()
		return
	_check(hud.offer_buttons[offer_index].text.contains("Split-tail Interceptor"),
			"The normal recruit panel should name the interceptor.")
	await physics_frame
	hud.offer_buttons[offer_index].pressed.emit()
	var recruit := squad.get_robot(1)
	_check(recruit != null and recruit.variant_name == "Split-tail Interceptor"
			and recruit.has_node("Visual/ScrapChassis") and is_equal_approx(recruit.shot_interval, 0.35),
			"Recruiting the interceptor should spawn its hover chassis with the existing rapid-fire tuning.")
	run.restart()
	_check(squad.robot_count() == 1 and trike != null and starter.get_node_or_null("ScrapChassis") == trike,
			"Restart should keep exactly the existing trike chassis and clear the recruit.")


func _test_seeded_draws() -> void:
	run.begin(SEED)
	var a := run.draw_offers(2)
	run.begin(SEED)
	var b := run.draw_offers(2)
	_check(a == b, "The same seed should draw the same offers (%s, %s)." % [a, b])
	_check(a.size() == 2 and a[0] != a[1], "An offer should hold two distinct variants (%s)." % [a])
	var seen := {}
	for seed_value in 40:
		run.begin(seed_value)
		var drawn := run.draw_offers(2)
		_check(drawn.size() == 2 and drawn[0] != drawn[1] and not drawn.has("balanced"), "Seed %d should offer two distinct pool variants." % seed_value)
		seen[str(drawn)] = true
	_check(seen.size() >= 4, "Different seeds should vary the offers (%d combinations)." % seen.size())
	run.begin(SEED)
	_check(run.draw_offers(5).size() == 3, "A draw cannot offer more variants than are unowned.")


func _test_spawn_points() -> void:
	run.begin(SEED)
	await physics_frame
	var tight := [Vector3(37.3, 0, 37.3), Vector3(-37.3, 0, -37.3), Vector3(-7, 0, 0), Vector3(2, 0, -6.5),
			Vector3(-2, 0, 3), Vector3(6, 0, 1.5), START_POINT, Vector3(0, 0, 0)]
	for near: Vector3 in tight:
		var point := run.find_spawn_point(near)
		_check(run.is_clear_ground(point), "The spawn point near %s should be clear (%s)." % [near, point])
		_check(absf(point.x) < 38.0 and absf(point.z) < 38.0 and point.y == 0.0, "The spawn point near %s should be on the floor (%s)." % [near, point])
		var distance := Vector2(point.x - near.x, point.z - near.z).length()
		_check(distance >= run.spawn_start_radius - 0.001 and distance <= run.spawn_max_radius + 0.001, "The spawn point near %s should be %.1f m away." % [near, distance])
	# A point inside the west perch and one on a wall are not clear ground.
	_check(not run.is_clear_ground(Vector3(-7, 0, 0)) and not run.is_clear_ground(Vector3(-2, 0, 3)), "A perch or blocker position is not clear ground.")
	_check(not run.is_clear_ground(Vector3(38, 0, 0)) and not run.is_clear_ground(Vector3(0, 0, -37.9)), "A wall position is not clear ground.")
	# A robot standing in the first free ring spot pushes the next point elsewhere.
	var first := run.find_spawn_point(Vector3(0, 0, 8))
	squad.add_robot("heavy", first)
	await physics_frame
	var second := run.find_spawn_point(Vector3(0, 0, 8))
	_check(Vector2(first.x - second.x, first.z - second.z).length() >= 1.2, "A new point should not overlap a robot already there.")
	run.begin(SEED)
	await physics_frame


func _test_first_recruit() -> void:
	run.begin(SEED)
	await _advance(20.0)
	_check(run.state == Run.State.CHOOSING, "The first recruitment should open at 15 s.")
	_check(absf(run.elapsed - 15.0) < 0.0001, "The first choice should open at exactly 15 s (%f)." % run.elapsed)
	_check(run.offers.size() == 2 and run.offers[0] != run.offers[1], "The first choice should offer two distinct variants (%s)." % [run.offers])
	for id in run.offers:
		_check(run.recruit_pool.has(id) and id != "balanced", "Offered variant %s should come from the pool." % id)
	first_offers = run.offers.duplicate()
	var expected_seed_offers := _expected_first_offers()
	_check(first_offers == expected_seed_offers, "The first offers %s should match the seeded draw %s." % [first_offers, expected_seed_offers])

	# The panel is up and everything else is held.
	hud.refresh()
	_check(hud._choice.visible and hud._dim.visible and not hud._results.visible, "The recruit panel should be showing.")
	_check(hud.offer_buttons.size() == 2 and hud.offer_buttons[0].text.contains("[1]") and hud.offer_buttons[1].text.contains("[2]"), "The panel should show two numbered buttons.")
	_check(not run.combat_active, "Combat should be suspended during a choice.")
	_check(not squad.is_physics_processing() and not targets.is_physics_processing() and not autofire.is_physics_processing(), "The squad, targets and autofire should stop stepping.")
	_check(not squad.is_processing_unhandled_input(), "The squad should stop reading input during a choice.")
	var before := _world_snapshot()
	for _i in 120:
		run.step(STEP)
		await physics_frame
	_check(_world_snapshot() == before, "Nothing should move, fire or spawn during a choice.")
	_check(run.elapsed == 15.0, "The clock should stand still during a choice.")
	_check(run.choose(2) == null and run.choose(-1) == null and run.state == Run.State.CHOOSING, "A wrong offer index should do nothing.")

	# Pick offer 1 with the number key through the HUD.
	var key := InputEventAction.new()
	key.action = "select_1"
	key.pressed = true
	var count_before := squad.robot_count()
	var active_before := squad.active_slot
	hud._unhandled_input(key)
	await physics_frame
	_check(squad.robot_count() == count_before + 1, "Pressing 1 should recruit the first offer.")
	var recruit := squad.get_robot(1)
	_check(recruit != null and recruit.variant_id == first_offers[0] and run.recruits == [first_offers[0]], "The recruit should be the first offered variant.")
	_check(recruit.slot == 1, "The recruit should fill the next slot.")
	_check(squad.active_slot == active_before and squad.get_active_robot() == squad.get_robot(0), "Recruiting should not change the selection.")
	_check(run.state == Run.State.RUNNING and run.combat_active, "The run should resume after the pick.")
	_check(squad.is_physics_processing() and targets.is_physics_processing() and autofire.is_physics_processing() and squad.is_processing_unhandled_input(), "Combat and input should resume.")
	var start := squad.get_robot(0).global_position
	var spawn_distance := Vector2(recruit.global_position.x - start.x, recruit.global_position.z - start.z).length()
	_check(spawn_distance >= run.spawn_start_radius - 0.01 and spawn_distance <= run.spawn_max_radius, "The recruit should appear near the active robot (%.2f m)." % spawn_distance)
	_check(recruit.global_position.y == 0.0 and absf(recruit.global_position.x) < 38.0 and absf(recruit.global_position.z) < 38.0, "The recruit should stand on the floor.")
	_check(run.choose(0) == null, "A pick with no choice open should do nothing.")
	_check(recruit.weapon_range == Robot.load_data()["variants"][recruit.variant_id]["range"], "The recruit should use its variant's tuning.")
	hud.refresh()
	_check(hud.slot_labels[1].text.contains(recruit.variant_name) and hud.slot_labels[2].text.contains("Empty"), "The HUD should show the recruit and the empty slot.")
	_check(hud.slot_labels[0].text.contains("(active)") and hud.slot_labels[0].text.contains("Dash ready"), "The HUD should mark the active slot and its dash.")
	_check(not hud._choice.visible, "The recruit panel should close.")


func _test_second_recruit_and_results() -> void:
	# Post two robots so a restart has something to clear: the starter on the ground, the recruit on a perch.
	squad.select_slot(0)
	squad.cursor_screen = Vector2(640, 360)
	_check(squad.command_post(), "The starter should take a ground post.")
	squad.select_slot(1)
	_check(squad.begin_perch_order(west) and squad.confirm_perch_order(), "The recruit should take the west perch.")
	squad.select_slot(0)
	_check(not west.is_free(), "The perch should be reserved.")
	var starter := squad.get_robot(0)
	starter.base_damage = 9
	starter.set_upgrades(starter.upgrade_effects)
	await _advance(60.0)
	_check(run.state == Run.State.CHOOSING and run.choice == Run.Choice.UPGRADE and absf(run.elapsed - 35.0) < 0.0001, "The first upgrade should open at 35 s (%f)." % run.elapsed)
	await _take_squad_upgrade_through_hud()
	await _advance(60.0)
	_check(run.state == Run.State.CHOOSING and run.choice == Run.Choice.RECRUIT and absf(run.elapsed - 50.0) < 0.0001, "The second recruitment should open at 50 s (%f)." % run.elapsed)
	var second := run.offers.duplicate()
	var owned := run.recruits[0]
	_check(second.size() == 2 and second[0] != second[1], "The second choice should offer two distinct variants (%s)." % [second])
	_check(not second.has(owned) and not second.has("balanced"), "The second choice should offer only unowned variants (%s, owned %s)." % [second, owned])
	var anchor := squad.get_robot(0).global_position
	hud.refresh()
	_check(hud._choice.visible and hud.offer_buttons.size() == 2, "The recruit panel should reopen.")
	hud.offer_buttons[1].pressed.emit()
	await physics_frame
	var third := squad.get_robot(2)
	_check(third != null and third.variant_id == second[1], "Clicking the second button should recruit the second offer.")
	_check(squad.robot_count() == 3 and squad.active_slot == 0, "The squad should hold three robots with the selection unchanged.")
	_check(Vector2(third.global_position.x - anchor.x, third.global_position.z - anchor.z).length() >= run.spawn_start_radius - 0.01, "The third robot should not overlap the active robot.")
	_check(not west.contains_point(third.global_position) and not east.contains_point(third.global_position), "The third robot should not appear inside a perch.")
	_check_squad_effect(third, "The third robot should inherit the squad upgrade taken before it joined.")
	_check(run.unowned_variants().size() == 1 and run.recruits.size() == 2, "Two variants should now be owned.")

	# All three robots answer to the controls.
	squad.screen_input = Vector2.ZERO
	squad.cursor_screen = Vector2(640, 360)
	for slot in 3:
		_check(squad.select_slot(slot), "Slot %d should be selectable." % (slot + 1))
	var robot := squad.get_robot(2)
	squad.select_slot(2)
	_check(robot.is_mobile(), "The third robot should be mobile.")
	var positions := _positions()
	squad.screen_input = Vector2(0, 1)
	for _i in 12:
		squad.step(STEP)
	squad.screen_input = Vector2.ZERO
	var moved := _positions()
	_check(moved[2].distance_to(positions[2]) > 0.2, "The selected third robot should move.")
	_check(moved[0] == positions[0], "The posted starter should stay put.")
	squad.select_slot(0)

	# The second upgrade at 70 s: a personal effect, given to the third robot only.
	await _advance(60.0)
	_check(run.state == Run.State.CHOOSING and run.choice == Run.Choice.UPGRADE and absf(run.elapsed - 70.0) < 0.0001, "The second upgrade should open at 70 s (%f)." % run.elapsed)
	await _take_personal_upgrade_through_hud(2)

	# The rest of the run, then the results.
	await _advance(60.0)
	_check(run.state == Run.State.RESULTS, "The results should show once the run ends.")
	_check(absf(run.elapsed - 90.0) < 0.0001 and run.time_left() < 0.0001, "The run should end at exactly 90 s (%f)." % run.elapsed)
	_check(targets.destroyed_total > 0, "A squad of three should have destroyed blocks (%d)." % targets.destroyed_total)
	_check(results_signal == targets.destroyed_total, "The results should report the destruction total (%d, %d)." % [results_signal, targets.destroyed_total])
	hud.refresh()
	_check(hud._results.visible and hud._results_body.text.contains(str(targets.destroyed_total)), "The results panel should show the total.")
	_check(not run.combat_active and not squad.is_physics_processing() and not targets.is_physics_processing(), "Combat should stop at the results.")
	var before := _world_snapshot()
	for _i in 60:
		run.step(STEP)
		await physics_frame
	_check(_world_snapshot() == before and run.elapsed == 90.0, "Nothing should advance on the results screen.")
	_check(hud._time.text == "1:30 / 1:30", "The HUD clock should read 1:30 (%s)." % hud._time.text)
	_check(run.squad_upgrades.size() == 1 and run.personal_upgrades.size() == 1, "One squad and one personal upgrade should be earned.")


func _test_restart() -> void:
	var previous_seed := run.seed_value
	hud._restart.pressed.emit()
	await physics_frame
	_check(run.state == Run.State.RUNNING and run.elapsed == 0.0, "Restart should begin a new run at zero.")
	_check(run.seed_value != previous_seed, "A normal restart should draw a fresh seed.")
	_check(run.combat_active and squad.is_physics_processing() and targets.is_physics_processing() and autofire.is_physics_processing(), "Combat should resume on restart.")
	_check(squad.robot_count() == 1 and squad.get_robot(1) == null and squad.get_robot(2) == null, "Restart should remove every recruit.")
	_check(run.recruits.is_empty() and run.offers.is_empty() and run.unowned_variants().size() == 3, "Restart should clear the recruitment.")
	_check(run.squad_upgrades.is_empty() and run.personal_upgrades.is_empty() and run.upgrade_offers.is_empty() and run.pending_upgrade.is_empty() and run.choice == Run.Choice.NONE, "Restart should clear every earned and offered upgrade.")
	_check(run.draw_upgrade_offers().size() == 2, "After a restart both scopes should offer an upgrade again.")
	var starter := squad.get_robot(0)
	_check(starter.variant_id == "balanced" and starter.damage == 1 and starter.weapon_range == 8.0 and starter.shot_interval == 0.5, "The starter should be a fresh balanced robot.")
	_check(starter.dash_cooldown == 1.5 and starter.upgrade_effects.is_empty(), "The starter should lose its upgrades and use the base dash cooldown.")
	_check(hud.squad_text() == "" and hud._squad_upgrades.text == "" and not hud.slot_labels[0].text.contains("Quick") and not hud.slot_labels[0].text.contains("Fast"), "The HUD should show no earned upgrades after a restart.")
	_check(starter.global_position.is_equal_approx(START_POINT) and not starter.posted and not starter.transitioning and starter.perch == null, "The starter should be back on its spawn, unposted.")
	_check(starter.post_direction == Vector3.ZERO and starter.cooldown_left == 0.0 and not starter.is_dashing(), "Posts, dash and cooldowns should clear.")
	_check(west.is_free() and east.is_free(), "Both perches should be free.")
	_check(squad.active_slot == 0 and not squad.squad_mode and squad.pending_robot == null, "Selection, mode and any preview should reset.")
	_check(targets.live_count() == 0 and targets.destroyed_total == 0, "Targets and the destruction total should clear.")
	_check(autofire.shots_by(starter) == 0 and autofire.cooldown_of(starter) == 0.0 and autofire.tracer_count() == 0, "Autofire should forget its cooldowns and shots.")
	hud.refresh()
	_check(not hud._results.visible and not hud._dim.visible and hud._time.text == "0:00 / 1:30", "The HUD should return to a fresh run.")

	# A fixed seed replays the same first offers.
	run.begin(SEED)
	run.step(14.9)
	run.step(0.2)
	_check(run.state == Run.State.CHOOSING and absf(run.elapsed - 15.0) < 0.0001, "A large step should still stop on 15 s.")
	_check(run.offers == first_offers, "A fixed seed should replay the same offers (%s, %s)." % [run.offers, first_offers])
	run.restart()
	_check(run.state == Run.State.RUNNING, "Restarting from a choice should work.")


# Step the clock one frame at a time, in lockstep with the physics frame the combat nodes step on, until a
# choice or the results open or `seconds` pass.
func _advance(seconds: float) -> void:
	var frames := int(seconds / STEP)
	for _i in frames:
		run.step(STEP)
		await physics_frame
		if run.state != Run.State.RUNNING:
			return


# What a pause must hold still: the clock, the totals, every block and every robot, and the shots fired.
func _world_snapshot() -> Array:
	var blocks: Array[Vector3] = []
	for target in targets.targets:
		blocks.append(target.global_position)
	var shots := 0
	for robot in squad.robots:
		if robot != null:
			shots += autofire.shots_by(robot)
	return [run.elapsed, targets.destroyed_total, targets.live_count(), blocks, _positions(), shots]


func _positions() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for robot in squad.robots:
		result.append(robot.global_position if robot != null else Vector3.INF)
	return result


# The first draw of a fresh run with SEED, computed on its own generator the way Run does.
func _expected_first_offers() -> Array[String]:
	var generator := RandomNumberGenerator.new()
	generator.seed = SEED
	var free: Array[String] = run.recruit_pool.duplicate()
	var drawn: Array[String] = []
	while drawn.size() < 2:
		drawn.append(free.pop_at(generator.randi_range(0, free.size() - 1)))
	return drawn


func _check(condition: bool, message: String) -> void:
	if not condition:
		_fail(message)


func _fail(message: String) -> void:
	failures += 1
	push_error(message)


func _finish() -> void:
	if failures == 0:
		print("High Ground run test passed.")
	else:
		print("High Ground run test failed with %d problem(s)." % failures)
	quit(1 if failures > 0 else 0)
