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
	var view := hero.get_node("Visual")
	_check(view.model_path.ends_with("/soldier.glb") and view._weapon_clip == &"carry",
		"the soldier idles with the Garand at low ready")
	var shape: CapsuleShape3D = hero.get_node("Shape").shape
	_check(is_equal_approx(shape.radius, 0.4) and is_equal_approx(shape.height, 1.8), "capsule dimensions")
	_check(hero.hurt_rect().size.is_equal_approx(Vector2(0.8, 1.8)), "hurtbox dimensions")

	Input.action_press(Controls.MOVE_LEFT)
	await _wait_for(hero, &"run")
	_check(hero.get_node("Visual")._model.basis.determinant() < 0.0, "left-facing model")
	Input.action_press(Controls.FIRE)
	await _step(3)
	_check(view._clip == &"run" and view._weapon_clip == &"fire", "running legs continue during recoil")
	_check_barrel(hero, Vector2.LEFT)
	Input.action_release(Controls.FIRE)
	await _step(12)
	_check(view._clip == &"run" and view._weapon_clip == &"aim_side", "running legs continue during aim")
	_check_barrel(hero, Vector2.LEFT)
	Input.action_release(Controls.MOVE_LEFT)
	await _wait_for(hero, &"idle")
	Input.action_press(Controls.AIM_UP)
	await _step(2)
	_check(view._weapon_clip == &"aim_up", "up input selects the up pose")
	_check_barrel(hero, Vector2.UP * -1.0)
	Input.action_release(Controls.AIM_UP)
	Input.action_press(Controls.RELOAD)
	await _step(3)
	_check(view._weapon_clip == &"reload" and hero.gun.is_reloading(), "reload poses follow the gun timer")
	Input.action_release(Controls.RELOAD)

	await _attack(hero, &"attack_side")
	await _wait_for(hero, &"idle")
	await _attack(hero, &"attack_up", Controls.AIM_UP)
	await _wait_for(hero, &"idle")
	Input.action_press(Controls.JUMP)
	await _wait_for(hero, &"jump")
	await _wait_for(hero, &"fall")
	Input.action_release(Controls.JUMP)
	Input.action_press(Controls.AIM_DOWN)
	await _step(2)
	_check(view._weapon_clip == &"aim_down" and view._clip == &"fall", "falling legs continue during down aim")
	_check_barrel(hero, Vector2.DOWN * -1.0)
	Input.action_release(Controls.AIM_DOWN)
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
	print("Soldier tests: ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)


func _attack(hero: Player, clip: StringName, aim := "") -> void:
	if not aim.is_empty():
		Input.action_press(aim)
	Input.action_press(Controls.MELEE)
	await _wait_for(hero, clip)
	Input.action_release(Controls.MELEE)
	if not aim.is_empty():
		Input.action_release(aim)
	for frame in 5:
		await physics_frame
	_check(hero.melee.is_active(), "active window for " + clip)
	var view := hero.get_node("Visual")
	_check(view._sweep.visible, "visible sweep during " + clip)
	var time: float = view._animation.current_animation_position
	var length: float = view._animation.current_animation_length
	_check(time >= length * 3 / 28.0 and time < length * 12 / 28.0, "strike tracks active window")


func _step(count: int) -> void:
	for frame in count:
		await physics_frame


func _check_barrel(hero: Player, along: Vector2) -> void:
	var view := hero.get_node("Visual")
	var skeleton: Skeleton3D = view._skeleton
	var palm := skeleton.get_bone_global_pose(skeleton.find_bone("Palm.R"))
	var socket := skeleton.global_transform * palm
	var muzzle: Node3D = view._model.find_child("Muzzle", true, false)
	var barrel: Node3D = view._model.find_child("BarrelBase", true, false)
	var tip := socket * muzzle.position
	var rear := socket * barrel.position
	var axis := Vector2(tip.x - rear.x, tip.y - rear.y).normalized()
	var origin := hero.gun.origin(hero.center())
	var offset := (Vector2(tip.x, tip.y) - origin).cross(along)
	_check(axis.dot(along) > 0.998 and absf(offset) < 0.025,
		"barrel matches %s shot line (axis %s, offset %.3f m)" % [along, axis, offset])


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
