extends SceneTree

const OUTSKIRTS := preload("res://src/level/outskirts.tscn")
const TEST_ROOM := preload("res://src/main.tscn")
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Abilities.clear()
	var level := OUTSKIRTS.instantiate()
	root.add_child(level)
	var hero: Player = level.hero
	for step in 12:
		await physics_frame
	_check_clip(hero, &"idle")
	var shape: CapsuleShape3D = hero.get_node("Shape").shape
	_check(is_equal_approx(shape.radius, 0.4) and is_equal_approx(shape.height, 1.8), "capsule dimensions")
	_check(hero.hurt_rect().size.is_equal_approx(Vector2(0.8, 1.8)), "hurtbox dimensions")

	Input.action_press(Controls.MOVE_LEFT)
	await _wait_for(hero, &"run")
	_check(hero.get_node("Visual")._model.basis.determinant() < 0.0, "left-facing model")
	Input.action_release(Controls.MOVE_LEFT)
	await _wait_for(hero, &"idle")

	await _attack(hero, &"attack_side")
	await _wait_for(hero, &"idle")
	await _attack(hero, &"attack_up", Controls.AIM_UP)
	await _wait_for(hero, &"idle")
	Input.action_press(Controls.JUMP)
	await _wait_for(hero, &"jump")
	await _wait_for(hero, &"fall")
	Input.action_release(Controls.JUMP)
	await _attack(hero, &"attack_down", Controls.AIM_DOWN)
	await _wait_for(hero, &"idle")

	Input.action_press(Controls.DODGE)
	await _wait_for(hero, &"dodge")
	Input.action_release(Controls.DODGE)
	await _wait_for(hero, &"idle")
	hero.respawn(hero.position)
	hero.take_damage(1, hero.position.x - 1.0)
	await _wait_for(hero, &"hurt")

	level.queue_free()
	await process_frame
	var test := TEST_ROOM.instantiate()
	root.add_child(test)
	hero = test.hero
	await physics_frame
	Abilities.grant(Abilities.WALL_JUMP)
	hero.position = Vector3(40, 6, 0)
	Input.action_press(Controls.MOVE_RIGHT)
	await _wait_for(hero, &"wall_cling")
	_check(hero.wall_side != 0 and hero.wall_side == -hero.facing, "cling faces away")
	Input.action_release(Controls.MOVE_RIGHT)
	Abilities.clear()
	print("Knight tests: ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)


func _attack(hero: Player, clip: StringName, aim := "") -> void:
	if not aim.is_empty():
		Input.action_press(aim)
	Input.action_press(Controls.ATTACK)
	await _wait_for(hero, clip)
	Input.action_release(Controls.ATTACK)
	if not aim.is_empty():
		Input.action_release(aim)
	for frame in 5:
		await physics_frame
	_check(hero.sword.is_active(), "active window for " + clip)
	var view := hero.get_node("Visual")
	_check(view._sweep.visible, "visible sweep during " + clip)
	var time: float = view._animation.current_animation_position
	var length: float = view._animation.current_animation_length
	_check(time >= length * 3 / 28.0 and time < length * 12 / 28.0, "blade tracks active window")


func _wait_for(hero: Player, clip: StringName) -> void:
	for frame in 120:
		await physics_frame
		if hero.get_node("Visual")._clip == clip:
			return
	_check_clip(hero, clip)


func _check_clip(hero: Player, clip: StringName) -> void:
	var actual: StringName = hero.get_node("Visual")._clip
	_check(actual == clip, "expected %s, got %s" % [clip, actual])


func _check(condition: bool, message: String) -> void:
	if not condition:
		printerr("FAIL: ", message)
		failed = true
