extends SceneTree
## Seismic sensor and HUD (S7): blips match moving guards in range, ignore still guards and
## guards out of range, show no facing, fade after a guard stops; Khai's health; the greybox HUD.

const Sensor := preload("res://src/hud/seismic_sensor.gd")
const HudConfig := preload("res://src/hud/hud_config.gd")
const Vitals := preload("res://src/hud/vitals.gd")
const MAIN_SCENE := preload("res://src/main.tscn")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_blips()
	_test_scope_offsets()
	_test_vitals()
	await _test_greybox_hud()

	if _failures.is_empty():
		print("Red Earth sensor test passed.")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _guard(at: Vector3) -> Node3D:
	var guard := Node3D.new()
	root.add_child(guard)
	guard.global_position = at
	return guard


func _step(sensor: Sensor, seconds: float, origin: Vector3, guards: Array, moving: Array = [], velocity := Vector3.ZERO) -> void:
	var interval := float(HudConfig.section("sensor")["interval"])
	var steps := int(round(seconds / interval))
	for count in steps:
		for guard: Node3D in moving:
			guard.global_position += velocity * interval
		sensor.update(interval, origin, guards)


func _test_blips() -> void:
	var settings := HudConfig.section("sensor")
	var reach := float(settings["range"])
	var origin := Vector3.ZERO
	var walker := _guard(Vector3(4.0, 0.0, 0.0))
	var still := _guard(Vector3(-4.0, 0.0, 0.0))
	var far := _guard(Vector3(reach + 8.0, 0.0, 0.0))
	var guards: Array = [walker, still, far]
	var sensor := Sensor.new()

	_step(sensor, 2.0, origin, guards, [walker, far], Vector3(0.0, 0.0, -1.3))
	var blipped: Array = sensor.blips.map(func(blip: Dictionary) -> Node: return blip["guard"])
	_check(blipped.has(walker), "A moving guard in range gives no blip.")
	_check(not blipped.has(still), "A still guard in range gives a blip.")
	_check(not blipped.has(far), "A moving guard out of range gives a blip.")
	_check(sensor.blips.size() == 1, "The sensor shows %d blips, not 1." % sensor.blips.size())
	for key in sensor.blips[0].keys():
		_check(key in ["guard", "position", "age"], "A blip carries '%s', which could show facing." % key)

	walker.global_position = Vector3(4.0, 0.0, -2.0)
	sensor.update(float(settings["interval"]), origin, guards)
	var spot: Vector3 = sensor.blips[0]["position"]
	_check(spot.is_equal_approx(walker.global_position), "The blip does not follow the moving guard.")

	_step(sensor, float(settings["fade_time"]) + 1.0, origin, guards)
	_check(sensor.blips.is_empty(), "A blip stays after the guard has stopped.")

	var creeper := _guard(Vector3(2.0, 0.0, 0.0))
	var slow := Sensor.new()
	_step(slow, 2.0, origin, [creeper], [creeper], Vector3(0.0, 0.0, -float(settings["min_speed"]) * 0.4))
	_check(slow.blips.is_empty(), "A guard moving slower than the threshold gives a blip.")

	var wanderer := _guard(Vector3(reach - 1.0, 0.0, 0.0))
	var leaving := Sensor.new()
	_step(leaving, 1.0, origin, [wanderer], [wanderer], Vector3(1.0, 0.0, 0.0))
	_check(not leaving.blips.is_empty(), "A guard moving at the range edge gives no blip.")
	_step(leaving, 3.0, origin, [wanderer], [wanderer], Vector3(1.0, 0.0, 0.0))
	_check(leaving.blips.is_empty(), "A blip stays after the guard has left the range.")

	for node in [walker, still, far, creeper, wanderer]:
		node.queue_free()
	await process_frame


func _test_scope_offsets() -> void:
	var sensor := Sensor.new()
	var ahead := {"position": Vector3(0.0, 0.0, -5.0)}
	var right := {"position": Vector3(5.0, 0.0, 0.0)}
	var up := sensor.scope_offset(ahead, Vector3.ZERO, 0.0)
	_check(up.is_equal_approx(Vector2(0.0, 5.0)), "A guard ahead is not at the top of the scope: %s." % up)
	var side := sensor.scope_offset(right, Vector3.ZERO, 0.0)
	_check(side.is_equal_approx(Vector2(5.0, 0.0)), "A guard to the right is not on the scope's right: %s." % side)
	var turned := sensor.scope_offset(right, Vector3.ZERO, -PI * 0.5)
	_check(turned.is_equal_approx(Vector2(0.0, 5.0)), "Turning the view right does not bring the right-hand guard to the top: %s." % turned)


func _test_vitals() -> void:
	var vitals := Vitals.new()
	root.add_child(vitals)
	var most := float(HudConfig.section("health")["max"])
	_check(is_equal_approx(vitals.health, most), "Health does not start full.")
	var deaths: Array[int] = [0]
	vitals.died.connect(func() -> void: deaths[0] += 1)
	vitals.damage(30.0)
	_check(is_equal_approx(vitals.fraction(), (most - 30.0) / most), "Damage does not lower health.")
	vitals.heal(500.0)
	_check(is_equal_approx(vitals.health, most), "Healing goes past full health.")
	vitals.damage(most + 10.0)
	_check(vitals.health == 0.0 and deaths[0] == 1, "Lethal damage does not end in one death.")
	vitals.damage(5.0)
	vitals.heal(5.0)
	_check(vitals.health == 0.0 and deaths[0] == 1, "A dead Khai takes damage or heals.")
	vitals.restore()
	_check(is_equal_approx(vitals.health, most), "Restore does not refill health.")
	vitals.queue_free()


func _test_greybox_hud() -> void:
	var main := MAIN_SCENE.instantiate()
	root.add_child(main)
	await _frames(5)
	var world: SubViewport = main.get_node("PixelDisplay/World")
	var director: Node = world.get_node("Greybox/Stealth")
	var khai: Node3D = world.get_node("Greybox/Khai")
	var scope: Control = main.get_node("SensorScope")
	var bar: Control = main.get_node("HealthBar")
	var patrol: Node3D = director.get_node("Patrol")
	var sentry: Node3D = director.get_node("Sentry")

	# The patrol starts 9 m from Khai, inside the range, and walks from the first frame.
	await _frames(100)
	var blipped: Array = scope.sensor.blips.map(func(blip: Dictionary) -> Node: return blip["guard"])
	_check(khai.global_position.distance_to(patrol.global_position) < scope.sensor.range_metres(), "The patrol is out of the sensor's range in the greybox.")
	_check(blipped.has(patrol), "The walking patrol gives no blip in the greybox.")
	_check(not blipped.has(sentry), "The still sentry gives a blip in the greybox.")
	_check(scope.size.x > 0.0 and scope.scope_centre().y < scope.size.y, "The scope has no place on screen.")
	_check(bar.vitals != null and is_equal_approx(float(bar.vitals.health), float(HudConfig.section("health")["max"])), "The health bar does not find Khai's health.")
	_check(bar._fill.size.x > 0.0, "The health bar draws no fill at full health.")
	bar.vitals.damage(80.0)
	await _frames(3)
	_check(bar._fill.size.x < float(HudConfig.section("health_bar")["width"]) * 0.3, "The health bar does not shrink with damage.")
	_check(bar._fill.color == HudConfig.color(HudConfig.section("health_bar")["low_color"]), "The health bar is not red at low health.")
	main.queue_free()
	await _frames(2)


func _frames(count: int) -> void:
	for step in count:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
