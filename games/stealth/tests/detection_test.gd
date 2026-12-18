extends SceneTree
## Detection core and guard states (S5): seen, hidden behind cover, heard, out of range,
## reinforcement calls, the full state cycle back to patrol, and the alert feedback.

const Brain := preload("res://src/stealth/guard_brain.gd")
const Config := preload("res://src/stealth/stealth_config.gd")
const Guard := preload("res://src/stealth/guard.gd")
const Director := preload("res://src/stealth/stealth_director.gd")
const PLAYER_SCENE := preload("res://src/player/player.tscn")
const MAIN_SCENE := preload("res://src/main.tscn")
const Controls := preload("res://src/player/controls.gd")

var _failures: Array[String] = []
var _world: Node3D
var _director: Node3D
var _khai: CharacterBody3D
var _guards: Array[Node] = []
var _cover: StaticBody3D
var _alerts_raised: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_brain_cycle()
	_test_brain_noise_and_caution()

	await _build_world()
	await _test_seen_near()
	await _test_seen_far()
	await _test_hidden_behind_cover()
	await _test_out_of_range()
	await _test_heard()
	await _test_reinforcements()
	await _test_full_cycle_in_world()
	_world.queue_free()
	await _frames(2)

	await _test_greybox_feedback()

	if _failures.is_empty():
		print("Red Earth detection test passed.")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


# --- Pure state machine -------------------------------------------------------------

func _new_brain() -> RefCounted:
	return Brain.new(Config.section("states"), Config.profile("default"))


func _test_brain_cycle() -> void:
	var brain := _new_brain()
	var seen: Array[String] = [brain.state]
	brain.state_changed.connect(func(_from: String, to: String) -> void: seen.append(to))
	var calls: Array[Vector3] = []
	brain.called_for_help.connect(func(at: Vector3) -> void: calls.append(at))
	var spot := Vector3(3.0, 0.0, -4.0)

	brain.tick(0.1, Brain.SIGHT_NEAR, spot)
	_check(brain.state == Brain.ALERT, "A near sighting does not raise the alert.")
	_check(calls.size() == 1 and calls[0] == spot, "The alert does not call for help once.")
	brain.tick(0.1, Brain.SIGHT_NEAR, spot)
	_check(calls.size() == 1, "A guard already on alert calls for help again.")

	var states: Dictionary = Config.section("states")
	var lose := float(states["alert"]["lose_time"])
	var search := float(states["evasion"]["time"])
	var caution := float(states["caution"]["time"])
	_tick_for(brain, lose - 0.5)
	_check(brain.state == Brain.ALERT, "The alert ends before its lose time.")
	_tick_for(brain, 0.6)
	_check(brain.state == Brain.EVASION, "Losing Khai does not start evasion.")
	_check(brain.focus == spot, "Evasion does not search the last known spot.")
	_tick_for(brain, search - 0.5)
	_check(brain.state == Brain.EVASION, "Evasion ends early.")
	_tick_for(brain, 0.6)
	_check(brain.state == Brain.CAUTION, "Evasion does not fall back to caution.")
	_check(brain.range_factor() > 1.0, "Caution does not widen the guard's reach.")
	_tick_for(brain, caution - 0.5)
	_check(brain.state == Brain.CAUTION, "Caution ends early.")
	_tick_for(brain, 0.6)
	_check(brain.state == Brain.PATROL, "Caution does not return to patrol.")
	_check(is_equal_approx(brain.range_factor(), 1.0), "Patrol keeps the caution reach.")
	var expected: Array[String] = ["patrol", "alert", "evasion", "caution", "patrol"]
	_check(seen == expected, "The state cycle was %s." % [seen])

	brain = _new_brain()
	brain.tick(0.1, Brain.SIGHT_NEAR, spot)
	_tick_for(brain, lose + 0.1)
	brain.tick(0.1, Brain.SIGHT_FAR, spot)
	_check(brain.state == Brain.ALERT, "Seeing Khai during evasion does not raise the alert again.")


func _test_brain_noise_and_caution() -> void:
	var brain := _new_brain()
	var noise := Vector3(-2.0, 0.0, 5.0)
	brain.hear(noise)
	_check(brain.state == Brain.SUSPICIOUS and brain.focus == noise, "A noise does not make the guard check it.")
	var look := float(Config.section("states")["suspicious"]["look_time"])
	brain.mark_arrived()
	_check(brain.arrived and brain.state_time_left <= look, "Arriving does not start the look timer.")
	_tick_for(brain, look + 0.1)
	_check(brain.state == Brain.PATROL, "A suspicious guard who finds nothing does not return to patrol.")

	brain = _new_brain()
	var confirm := float(Config.profile("default")["confirm_time"])
	brain.tick(confirm * 0.5, Brain.SIGHT_FAR, noise)
	_check(brain.state == Brain.SUSPICIOUS, "A far sighting does not make the guard suspicious.")
	brain.tick(confirm * 0.6, Brain.SIGHT_FAR, noise)
	_check(brain.state == Brain.ALERT, "Staying in sight far away does not raise the alert.")

	brain = _new_brain()
	brain.caution_left = 20.0
	brain.state = Brain.CAUTION
	brain.hear(noise)
	brain.mark_arrived()
	_tick_for(brain, look + 0.1)
	_check(brain.state == Brain.CAUTION, "A suspicious guard in caution does not return to caution.")
	brain.tick(confirm * 0.65, Brain.SIGHT_FAR, noise)
	_check(brain.state == Brain.ALERT, "Caution does not shorten the time to confirm a sighting.")

	brain = _new_brain()
	brain.call_in(noise)
	_check(brain.state == Brain.ALERT and brain.focus == noise, "A call for help does not alert the guard.")


func _tick_for(brain: RefCounted, seconds: float) -> void:
	var step := 1.0 / 60.0
	var left := seconds
	while left > 0.0:
		brain.tick(minf(step, left), Brain.SIGHT_NONE, Vector3.ZERO)
		left -= step


# --- Guards in a physics world ------------------------------------------------------

func _build_world() -> void:
	Controls.register_defaults()
	_world = Node3D.new()
	root.add_child(_world)
	var floor_body := _box(Vector3(80.0, 0.5, 80.0), Vector3(0.0, -0.25, 0.0))
	_world.add_child(floor_body)
	_director = Director.new()
	_director.footsteps_enabled = false
	_world.add_child(_director)
	_director.connect("alert_raised", func(_guard: Node) -> void: _alerts_raised += 1)
	_khai = PLAYER_SCENE.instantiate()
	_world.add_child(_khai)
	_director.target = _khai
	_place_khai(Vector3(30.0, 0.0, 30.0))
	await _frames(3)


func _test_seen_near() -> void:
	var guard := await _fresh_guard(Vector3.ZERO, 0.0)
	_place_khai(Vector3(0.0, 0.0, -4.0))
	await _frames(3)
	_check(guard.call("state") == Brain.ALERT, "A guard does not see Khai standing 4 m ahead: %s." % guard.call("state"))
	_check(guard.marker.visible and guard.marker.text == "!", "The alert marker is not '!'.")
	_check(_director.phase == "alert", "The level phase is %s, not alert." % _director.phase)
	_check(_alerts_raised == 1, "The alert feedback fired %d times." % _alerts_raised)
	var lose := float(Config.section("states")["alert"]["lose_time"])
	_check(absf(_director.phase_time_left - lose) < 0.1, "The alert timer shows %.2f while Khai is seen." % _director.phase_time_left)


func _test_seen_far() -> void:
	var guard := await _fresh_guard(Vector3.ZERO, 0.0)
	_place_khai(Vector3(0.0, 0.0, -9.0))
	await _frames(3)
	_check(guard.call("state") == Brain.SUSPICIOUS, "A guard does not grow suspicious of Khai at 9 m: %s." % guard.call("state"))
	_check(guard.marker.visible and guard.marker.text == "?", "The suspicious marker is not '?'.")
	_check(_director.phase == "", "A suspicious guard changes the level phase to %s." % _director.phase)
	await _frames(70)
	_check(guard.call("state") == Brain.ALERT, "Staying in sight at 9 m does not raise the alert.")


func _test_hidden_behind_cover() -> void:
	var guard := await _fresh_guard(Vector3.ZERO, 0.0)
	_cover = _box(Vector3(4.0, 1.1, 0.5), Vector3(0.0, 0.55, -5.5))
	_world.add_child(_cover)
	_place_khai(Vector3(0.0, 0.0, -6.2))
	_khai.cycle_stance()
	_check(_khai.stance == "crouch", "Khai could not crouch for the cover test.")
	await _frames(90)
	_check(guard.call("state") == Brain.PATROL, "A guard sees Khai crouched behind a low wall: %s." % guard.call("state"))
	_check(not guard.has_line_of_sight(_khai), "The low wall does not block the line of sight.")
	_khai.cycle_stance()
	_khai.cycle_stance()
	_check(_khai.stance == "stand", "Khai could not stand for the cover test.")
	await _frames(3)
	_check(guard.has_line_of_sight(_khai), "A standing Khai is hidden by a low wall.")
	_check(guard.call("state") != Brain.PATROL, "A guard does not notice Khai standing up behind a low wall.")
	_cover.queue_free()
	_cover = null


func _test_out_of_range() -> void:
	var guard := await _fresh_guard(Vector3.ZERO, 0.0)
	var reach := float(Config.profile("default")["range"])
	_place_khai(Vector3(0.0, 0.0, -(reach + 1.0)))
	await _frames(30)
	_check(guard.call("state") == Brain.PATROL, "A guard sees Khai beyond his range.")

	_place_khai(Vector3(0.0, 0.0, 3.0))
	await _frames(30)
	_check(guard.call("state") == Brain.PATROL, "A guard sees Khai standing behind him.")

	_place_khai(Vector3(6.0, 0.0, -3.0))
	await _frames(30)
	_check(guard.call("state") == Brain.PATROL, "A guard sees Khai outside the side of his cone.")

	_place_khai(Vector3(0.0, 0.0, -7.0))
	_khai.cycle_stance()
	_khai.cycle_stance()
	_check(_khai.stance == "crawl", "Khai could not crawl for the range test.")
	await _frames(30)
	_check(guard.call("state") == Brain.PATROL, "A guard sees Khai crawling at 7 m.")
	_place_khai(Vector3(30.0, 0.0, -30.0))
	_khai.cycle_stance()

	_director.make_noise(Vector3(0.0, 0.0, 9.0), 5.0)
	await _frames(3)
	_check(guard.call("state") == Brain.PATROL, "A guard hears a noise beyond its reach.")


func _test_heard() -> void:
	var guard := await _fresh_guard(Vector3.ZERO, 0.0)
	await _frames(60)
	var rings_before := _ring_count()
	_check(rings_before == 0, "Old noise rings are still drawn.")
	var noise := Vector3(0.0, 0.0, 4.0)
	_director.make_noise(noise, 5.0)
	await _frames(2)
	_check(_ring_count() == rings_before + 1, "A noise does not draw a ring.")
	_check(guard.call("state") == Brain.SUSPICIOUS, "A guard does not hear a noise 4 m behind him.")
	_check(guard.brain.focus == noise, "The guard does not head for the noise.")
	await _frames(90)
	_check(guard.global_position.distance_to(noise) < 3.0, "The guard did not go to check the noise.")
	await _frames(60)
	_check(_ring_count() == rings_before, "The noise ring does not fade away.")

	guard = await _fresh_guard(Vector3.ZERO, 0.0)
	_director.footsteps_enabled = true
	_place_khai(Vector3(0.0, 0.0, 5.0))
	Input.action_press("move_back")
	await _frames(20)
	_check(guard.call("state") != Brain.PATROL, "A guard does not hear Khai walking 5 m behind him.")
	Input.action_release("move_back")

	guard = await _fresh_guard(Vector3.ZERO, 0.0)
	_place_khai(Vector3(0.0, 0.0, 5.0))
	_khai.cycle_stance()
	_khai.cycle_stance()
	Input.action_press("quiet_walk")
	Input.action_press("move_back")
	await _frames(40)
	_check(_khai.noise_radius() > 0.0, "Khai is not moving in the quiet crawl test.")
	_check(guard.call("state") == Brain.PATROL, "A guard hears Khai crawling quietly 5 m away.")
	Input.action_release("move_back")
	Input.action_release("quiet_walk")
	_khai.cycle_stance()
	_director.footsteps_enabled = false
	await _frames(2)


func _test_reinforcements() -> void:
	_clear_guards()
	var caller := await _fresh_guard(Vector3.ZERO, 0.0, false)
	var helper := await _fresh_guard(Vector3(10.0, 0.0, 10.0), 0.0, false)
	var distant := await _fresh_guard(Vector3(25.0, 0.0, 25.0), 0.0, false)
	await _frames(2)
	_place_khai(Vector3(0.0, 0.0, -4.0))
	await _frames(3)
	_check(caller.call("state") == Brain.ALERT, "The caller does not raise the alert.")
	_check(helper.call("state") == Brain.ALERT, "A guard within the call radius does not come to help.")
	_check(helper.brain.focus.distance_to(_khai.global_position) < 0.5, "The helper does not head for Khai.")
	_check(distant.call("state") == Brain.PATROL, "A guard beyond the call radius joins the alert.")
	var start: Vector3 = helper.global_position
	await _frames(30)
	_check(helper.global_position.distance_to(_khai.global_position) < start.distance_to(_khai.global_position) - 1.0,
		"The helper does not run toward the alert.")


func _test_full_cycle_in_world() -> void:
	var guard := await _fresh_guard(Vector3.ZERO, 0.0)
	var order: Array[String] = []
	guard.connect("state_changed", func(_g: Node, _from: String, to: String) -> void: order.append(to))
	_place_khai(Vector3(0.0, 0.0, -4.0))
	await _frames(3)
	_place_khai(Vector3(35.0, 0.0, 35.0))
	Engine.time_scale = 8.0
	var limit := 6000
	while guard.call("state") != Brain.PATROL and limit > 0:
		await physics_frame
		limit -= 1
	Engine.time_scale = 1.0
	await _frames(2)
	var expected: Array[String] = ["alert", "evasion", "caution", "patrol"]
	_check(order == expected, "In the world the guard went %s." % [order])
	_check(_director.phase == "", "The level phase does not clear after the cycle: %s." % _director.phase)


func _fresh_guard(at: Vector3, yaw_degrees: float, clear: bool = true) -> Node:
	if clear:
		_clear_guards()
	_place_khai(Vector3(30.0, 0.0, -30.0))
	var guard := Guard.new()
	guard.post_yaw_degrees = yaw_degrees
	guard.position = at
	_world.add_child(guard)
	_guards.append(guard)
	await _frames(3)
	_alerts_raised = 0
	return guard


func _clear_guards() -> void:
	for guard in _guards:
		guard.queue_free()
	_guards.clear()


func _place_khai(at: Vector3) -> void:
	_khai.global_position = at
	_khai.velocity = Vector3.ZERO


func _ring_count() -> int:
	var count := 0
	for child in _director.get_children():
		if child is MeshInstance3D:
			count += 1
	return count


func _box(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	body.position = at
	return body


# --- The greybox: cones, markers and the HUD feedback --------------------------------

func _test_greybox_feedback() -> void:
	var main := MAIN_SCENE.instantiate()
	root.add_child(main)
	await _frames(5)
	var world: SubViewport = main.get_node("PixelDisplay/World")
	var khai: CharacterBody3D = world.get_node("Greybox/Khai")
	var director: Node = world.get_node("Greybox/Stealth")
	var sentry: Node = director.get_node("Sentry")
	var hud: Control = main.get_node("AlertHud")
	_check(director.guards.size() == 2, "The greybox registers %d guards, not 2." % director.guards.size())
	_check(sentry.call("state") == Brain.PATROL, "The sentry is not calm at the start: %s." % sentry.call("state"))
	await _frames(10)
	var cone_mesh: ImmediateMesh = sentry.cone.mesh
	_check(cone_mesh.get_surface_count() == 1, "The sentry's vision cone is not drawn.")
	_check(not hud.phase_panel.visible, "The alert panel shows with no alert.")

	var ahead: Vector3 = sentry.global_position + sentry.call("forward") * 3.0
	khai.global_position = ahead
	await _frames(4)
	_check(sentry.call("state") == Brain.ALERT, "The sentry does not see Khai in front of him.")
	await process_frame
	_check(hud.phase_panel.visible and hud.phase_label.text.begins_with("ALERT"), "The HUD does not show the alert.")
	_check(hud.flash.color.a > 0.05, "The screen does not flash on alert.")
	var camera: Camera3D = world.get_camera_3d()
	await process_frame
	_check(absf(camera.h_offset) + absf(camera.v_offset) > 0.0, "The camera does not shake on alert.")
	main.queue_free()
	await _frames(2)


func _frames(count: int) -> void:
	for step in count:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
