extends SceneTree
## Body rules (S8, DESIGN §9): knocked-out guards wake on a timer and search, a found dead body
## raises a full alert, a found knocked-out guard is woken and both search, dragging limits
## Khai, and a body hidden in a hiding spot is never found.

const Brain := preload("res://src/stealth/guard_brain.gd")
const Director := preload("res://src/stealth/stealth_director.gd")
const Guerrilla := preload("res://src/guards/guerrilla.gd")
const Sentry := preload("res://src/guards/tunnel_sentry.gd")
const GuardView := preload("res://src/guards/guard_view.gd")
const Bodies := preload("res://src/stealth/bodies.gd")
const HidingSpot := preload("res://src/stealth/bodies_hiding_spot.gd")
const Equipment := preload("res://src/weapons/equipment.gd")
const WeaponsConfig := preload("res://src/weapons/weapons_config.gd")
const KillRecord := preload("res://src/story/kill_record.gd")
const Controls := preload("res://src/player/controls.gd")
const PLAYER_SCENE := preload("res://src/player/player.tscn")
const FAR := Vector3(50.0, 0.0, 50.0)

var _failures: Array[String] = []
var _world: Node3D
var _director: Node3D
var _bodies: Node
var _khai: CharacterBody3D
var _equipment: Node3D
var _record: Node
var _guards: Array[Node] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_clips()
	await _build_world()
	await _test_wakes_and_searches()
	await _test_knock_out_again()
	await _test_downed_ignores_world()
	await _test_dead_body_found()
	await _test_knocked_out_found()
	await _test_drag_rules()
	await _test_hidden_never_found()
	await _test_sentry_down()
	_world.queue_free()
	await _frames(2)

	if _failures.is_empty():
		print("Red Earth bodies test passed.")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _test_clips() -> void:
	_check(GuardView.clip_for("patrol", 0.0, 0.1, 2.0, "knocked_out") == &"knocked_out", "A knocked-out guard does not lie down.")
	_check(GuardView.clip_for("alert", 3.0, 0.1, 2.0, "dead") == &"death", "A dead guard does not play death.")
	_check(GuardView.clip_for("suspicious", 0.0, 0.1, 2.0, "active", true) == &"wake_up", "A waking guard does not get up.")


func _build_world() -> void:
	Controls.register_defaults()
	_world = Node3D.new()
	root.add_child(_world)
	var floor_body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(120.0, 0.5, 120.0)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	floor_body.add_child(collision)
	floor_body.position.y = -0.25
	_world.add_child(floor_body)
	_record = KillRecord.new()
	_world.add_child(_record)
	_director = Director.new()
	_director.footsteps_enabled = false
	_director.draw_rings = false
	_world.add_child(_director)
	_bodies = Bodies.new()
	_world.add_child(_bodies)
	_khai = PLAYER_SCENE.instantiate()
	_world.add_child(_khai)
	_equipment = Equipment.new()
	_khai.add_child(_equipment)
	_director.target = _khai
	_place_khai(FAR)
	await _frames(3)


# --- Knocked out and waking ----------------------------------------------------------

func _test_wakes_and_searches() -> void:
	var guard := await _fresh(Guerrilla, Vector3.ZERO, 0.0)
	guard.knock_out(1.0)
	_check(guard.condition == "knocked_out" and not guard.cone.visible, "The guard is not knocked out.")
	await _wait(0.5)
	_check(guard.condition == "knocked_out", "The guard wakes too soon.")
	await _wait(0.7)
	_check(guard.condition == "active", "The guard does not wake after his timer.")
	_check(guard.call("state") == Brain.SUSPICIOUS and guard.brain.searching, "A woken guard does not search: %s." % guard.call("state"))
	_check(guard.marker.visible and guard.marker.text == "?", "A woken guard shows no '?'.")
	Engine.time_scale = 4.0
	var spot: Vector3 = guard.global_position
	var furthest := 0.0
	var alerted := false
	for step in 300:
		await physics_frame
		furthest = maxf(furthest, guard.global_position.distance_to(spot))
		alerted = alerted or guard.call("state") == Brain.ALERT
	Engine.time_scale = 1.0
	_check(furthest > 1.0, "A woken guard does not search around the spot.")
	_check(not alerted and _director.phase != "alert", "A woken guard raises a full alert without seeing Khai.")
	# Seeing Khai while searching raises the alert.
	_place_khai(guard.global_position + guard.forward() * 4.0)
	await _frames(3)
	_check(guard.call("state") == Brain.ALERT, "A woken guard who sees Khai does not raise the alert.")


func _test_knock_out_again() -> void:
	var guard := await _fresh(Guerrilla, Vector3.ZERO, 0.0)
	guard.knock_out(1.0)
	await _wait(0.6)
	guard.knock_out(1.0)
	await _wait(0.6)
	_check(guard.condition == "knocked_out", "Knocking him out again does not reset the timer.")
	_check(int(_record.knockouts["vc"]) >= 1 and _record.total_kills() == 0, "Knockouts change the kills.")
	var count := int(_record.knockouts["vc"])
	guard.knock_out(1.0)
	_check(int(_record.knockouts["vc"]) == count, "The same guard is counted twice as knocked out.")
	var random := await _fresh(Guerrilla, Vector3.ZERO, 0.0)
	random.knock_out()
	var bodies := WeaponsConfig.section("bodies")
	_check(random.down_time_left >= float(bodies["wake_min"]) and random.down_time_left <= float(bodies["wake_max"]),
		"The data wake time is %.1f s." % random.down_time_left)


func _test_downed_ignores_world() -> void:
	var guard := await _fresh(Guerrilla, Vector3.ZERO, 0.0)
	_place_khai(Vector3(0.0, 0.0, -4.0))
	await _frames(3)
	_check(_director.phase == "alert", "The guard does not raise the alert before he is knocked out.")
	guard.knock_out(30.0)
	await _frames(3)
	_check(_director.phase == "", "A knocked-out guard keeps the phase at %s." % _director.phase)
	_director.make_noise(guard.global_position, 5.0)
	guard.call_in(Vector3.ZERO)
	await _frames(3)
	_check(guard.condition == "knocked_out" and guard.call("state") == Brain.PATROL, "A knocked-out guard reacts to noise or calls.")


# --- Found bodies --------------------------------------------------------------------

func _test_dead_body_found() -> void:
	var body := await _fresh(Guerrilla, Vector3(0.0, 0.0, -5.0), 0.0)
	var watcher := await _fresh(Guerrilla, Vector3.ZERO, 0.0, false)
	var helper := await _fresh(Guerrilla, Vector3(8.0, 0.0, 8.0), 90.0, false)
	body.kill()
	_bodies.check(get_nodes_in_group("guards"))
	await _frames(2)
	_check(watcher.call("state") == Brain.ALERT, "Finding a dead body does not raise a full alert.")
	_check(helper.call("state") == Brain.ALERT, "The guard who finds a body does not call for help.")
	_check(_director.phase == "alert", "A found dead body does not set the alert phase.")
	_check(body.found, "The dead body is not marked as found.")

	var behind := await _fresh(Guerrilla, Vector3(0.0, 0.0, 5.0), 0.0)
	var unseen := await _fresh(Guerrilla, Vector3.ZERO, 0.0, false)
	behind.kill()
	_bodies.check(get_nodes_in_group("guards"))
	_check(unseen.call("state") == Brain.PATROL, "A guard finds a body behind him.")


func _test_knocked_out_found() -> void:
	var body := await _fresh(Guerrilla, Vector3(0.0, 0.0, -5.0), 0.0)
	var watcher := await _fresh(Guerrilla, Vector3.ZERO, 0.0, false)
	body.knock_out(100.0)
	_bodies.check(get_nodes_in_group("guards"))
	await _frames(2)
	_check(watcher.call("state") == Brain.SUSPICIOUS, "Finding a knocked-out guard is %s, not suspicious." % watcher.call("state"))
	_check(body.rescuer == watcher, "The finder does not go to wake him.")
	Engine.time_scale = 4.0
	for step in 600:
		await physics_frame
		if body.condition == "active":
			break
	Engine.time_scale = 1.0
	_check(body.condition == "active", "The finder does not wake the knocked-out guard early.")
	_check(body.down_time_left <= 0.0 and body.brain.searching and watcher.brain.searching,
		"After waking, both do not search.")
	_check(watcher.call("state") != Brain.ALERT and body.call("state") != Brain.ALERT and _director.phase != "alert",
		"Finding a knocked-out guard raises a full alert.")


# --- Dragging and hiding -------------------------------------------------------------

func _test_drag_rules() -> void:
	var body := await _fresh(Guerrilla, Vector3(0.0, 0.0, -1.0), 0.0)
	body.knock_out(100.0)
	_place_khai(Vector3.ZERO)
	await _frames(2)
	_check(_equipment.interaction() == "drag", "A body in reach offers no drag: %s." % _equipment.interaction())
	_check(_equipment.interact() == "drag", "Khai does not start dragging.")
	_check(is_equal_approx(_khai.speed_factor, float(WeaponsConfig.section("bodies")["drag_speed_factor"])),
		"Dragging does not slow Khai.")
	_equipment.select("pistol")
	_check(not _equipment.use_at(Vector3(0.0, 0.0, -10.0)), "Khai fires while dragging.")
	_khai.cycle_stance()
	_khai.cycle_stance()
	_check(_khai.stance != "crawl", "Khai crawls while dragging.")
	_place_khai(Vector3(5.0, 0.0, 0.0))
	await _frames(2)
	_check(body.global_position.distance_to(_khai.global_position) < 1.5, "The body does not follow Khai.")
	_check(_equipment.interact() == "drop", "Dropping in the open does not drop.")
	_check(not body.hidden and is_equal_approx(_khai.speed_factor, 1.0) and _khai.crawl_allowed,
		"Dropping in the open hides the body or keeps Khai slow.")
	while _khai.stance != "stand":
		_khai.cycle_stance()
	_khai.cycle_stance()
	_khai.cycle_stance()
	_check(_khai.stance == "crawl", "Khai cannot crawl again after dropping the body.")
	while _khai.stance != "stand":
		_khai.cycle_stance()


func _test_hidden_never_found() -> void:
	var spot := HidingSpot.new()
	spot.radius = 1.5
	spot.kind = "grass"
	_world.add_child(spot)
	spot.global_position = Vector3(0.0, 0.0, -6.0)
	var body := await _fresh(Guerrilla, Vector3(3.0, 0.0, -6.0), 0.0)
	body.kill()
	_place_khai(Vector3(3.0, 0.0, -5.2))
	await _frames(2)
	_check(_equipment.interact() == "drag", "Khai does not drag the dead body.")
	_place_khai(Vector3(0.0, 0.0, -6.0))
	await _frames(2)
	_check(_equipment.interaction() == "hide", "No hide prompt in the hiding spot.")
	_check(_equipment.interact() == "hide", "Dropping in the spot does not hide the body.")
	_check(body.hidden and not body.visible, "The body is not hidden.")
	var watcher := await _fresh(Guerrilla, Vector3(0.0, 0.0, -2.0), 0.0, false)
	for check in 20:
		_bodies.check(get_nodes_in_group("guards"))
	await _wait(3.0)
	_check(watcher.call("state") == Brain.PATROL and not body.found, "A guard finds a hidden body.")
	spot.queue_free()


func _test_sentry_down() -> void:
	var sentry := await _fresh(Sentry, Vector3.ZERO, 0.0)
	_place_khai(Vector3(0.0, 0.0, -4.0))
	await _frames(3)
	_check(sentry.gong_pending, "The sentry does not head for his gong.")
	_place_khai(FAR)
	sentry.knock_out(1.0)
	_check(not sentry.gong_pending, "A knocked-out sentry still strikes the gong.")
	await _wait(1.3)
	_check(sentry.condition == "active" and not sentry.gong_pending, "A woken sentry heads for the gong without seeing Khai.")


# --- Helpers -------------------------------------------------------------------------

func _fresh(script: GDScript, at: Vector3, yaw_degrees: float, clear: bool = true) -> Node:
	if clear:
		_clear_guards()
	_place_khai(FAR)
	var guard: Node = script.new()
	guard.post_yaw_degrees = yaw_degrees
	guard.position = at
	_world.add_child(guard)
	_guards.append(guard)
	await _frames(3)
	return guard


func _clear_guards() -> void:
	_equipment.drag.release()
	for guard in _guards:
		if is_instance_valid(guard):
			guard.queue_free()
	_guards.clear()


func _place_khai(at: Vector3) -> void:
	_khai.global_position = at
	_khai.velocity = Vector3.ZERO


func _wait(seconds: float) -> void:
	await _frames(ceili(seconds * Engine.physics_ticks_per_second))


func _frames(count: int) -> void:
	for step in count:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
