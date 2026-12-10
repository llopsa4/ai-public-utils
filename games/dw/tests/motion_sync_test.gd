extends SceneTree

# DW3E: animation follows the 10 Hz simulation. Drives the real scene at 60 fps.
const Sim = preload("res://src/house_sim.gd")
const Motion = preload("res://src/figure_motion.gd")
const FRAME := 1.0 / 60.0
var failures: PackedStringArray = []
var scene: Node3D


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	_takedown_lands_on_grip()
	_takedown_interruptions()
	_lure_release()
	_bite_contact()
	_hit_reactions()
	_pause_and_retry()
	for failure in failures:
		printerr("FAIL: " + failure)
	print("Motion sync tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


func _fresh() -> void:
	if is_instance_valid(scene):
		scene.free()
	scene = (load("res://src/house.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.dialog_index = -1
	scene._show_dialogue()
	for zombie in scene.sim.zombies:
		zombie.wait = 1200


func _frames(count: int) -> void:
	for index in count:
		scene._process(FRAME)


func _player(id: String) -> AnimationPlayer:
	return scene.world.actors[id].motion.player


# Cass behind z3, as in house_test.gd: the kill lands 0.9 s after the gesture.
func _stage_takedown() -> void:
	_fresh()
	var sim: Sim = scene.sim
	sim.actors.z3.p = Vector2(24, 39)
	sim.actors.z3.prev = sim.actors.z3.p
	sim.actors.z3.facing = Vector2.LEFT
	sim.actors.fighter.p = Vector2(25, 39)
	sim.actors.fighter.prev = sim.actors.fighter.p
	_frames(2)
	sim.order_target("fighter", "takedown", "z3")


func _takedown_lands_on_grip() -> void:
	_stage_takedown()
	var sim: Sim = scene.sim
	var cass := _player("fighter")
	var zombie := _player("z3")
	var last := -1.0
	var monotonic := true
	var grip_time := -1.0
	for index in 120:
		_frames(1)
		if cass.assigned_animation == "takedown":
			monotonic = monotonic and cass.current_animation_position >= last
			last = cass.current_animation_position
		if sim.actors.z3.hp == 0:
			grip_time = cass.current_animation_position
			break
	_check(sim.actors.fighter.gesture_delay == 9, "takedown records its 0.9 s delay")
	_check(grip_time >= 0.0, "takedown kills the zombie")
	# Independent of CONTACT_PHASE: at the kill, Cass's hand is at full reach and has not pulled back.
	var reach := _hand_reach(cass, grip_time)
	var full := 0.0
	for index in 21:
		full = maxf(full, _hand_reach(cass, cass.get_animation("takedown").length * index / 20.0))
	_check(reach >= full - 0.03, "zombie falls while Cass's hand is at full reach (%.3f of %.3f m)" % [reach, full])
	_check(_hand_reach(cass, grip_time + 0.1) <= reach + 0.005, "the pull-down starts after the kill")
	_check(monotonic, "takedown clip never runs backwards")
	_frames(2)
	_check(zombie.assigned_animation == "fall", "zombie starts falling on the kill")
	_frames(30)
	_check(cass.assigned_animation != "takedown", "Cass recovers from the takedown")


func _takedown_interruptions() -> void:
	# Spotted: z3 turns round halfway through.
	_stage_takedown()
	var sim: Sim = scene.sim
	_frames(30)
	_check(_player("fighter").assigned_animation == "takedown", "takedown under way before being spotted")
	sim.actors.z3.facing = Vector2.RIGHT
	_frames(8)
	_check(sim.actors.z3.hp > 0 and _player("fighter").assigned_animation != "takedown",
		"spotted takedown leaves the takedown clip within a tick")
	# The spotting zombie may bite at once, which sets a hit gesture; the takedown one must be gone.
	_check(sim.actors.fighter.gesture != "takedown", "spotted takedown clears the gesture")
	# A new order replaces the takedown.
	_stage_takedown()
	sim = scene.sim
	_frames(30)
	_check(sim.order_move("fighter", Vector2(28, 41)), "move order accepted mid-takedown")
	_frames(12)
	_check(_player("fighter").assigned_animation == "walk", "new order walks out of the takedown")
	_check(sim.actors.z3.hp > 0, "abandoned takedown does not kill")
	# The target moves off: the takedown restarts from the wind-up once adjacent again.
	_stage_takedown()
	sim = scene.sim
	_frames(30)
	var first_tick: int = sim.actors.fighter.gesture_tick
	sim.actors.z3.p = Vector2(22, 39)
	sim.actors.z3.prev = sim.actors.z3.p
	_frames(8)
	_check(sim.actors.fighter.gesture != "takedown" or int(sim.actors.fighter.gesture_tick) != first_tick,
		"target moving off cancels the running takedown")


func _lure_release() -> void:
	_fresh()
	var sim: Sim = scene.sim
	sim.actors.scout.p = Vector2(40, 43)
	sim.actors.scout.prev = sim.actors.scout.p
	_frames(2)
	_check(sim.throw_lure("scout", Vector2(43, 42)), "Eli throws the lure")
	var gesture_tick: int = sim.actors.scout.gesture_tick
	_check(sim.rings.size() == 1 and int(sim.rings[0].tick) == gesture_tick, "lure noise starts on the throw tick")
	_frames(1)
	var eli := _player("scout")
	var release := eli.get_animation("throw").length * Motion.CONTACT_PHASE.throw
	_check(eli.assigned_animation == "throw" and absf(eli.current_animation_position - release) <= Sim.STEP + FRAME,
		"Eli's clip is at the release when the lure lands")
	_frames(60)
	_check(eli.assigned_animation != "throw", "Eli returns to idle after the throw")


func _bite_contact() -> void:
	_fresh()
	var sim: Sim = scene.sim
	var zombie: Dictionary = sim.actors.z3
	sim.actors.fighter.p = Vector2(25, 39)
	sim.actors.fighter.prev = sim.actors.fighter.p
	zombie.p = Vector2(24, 39)
	zombie.prev = zombie.p
	zombie.facing = Vector2.RIGHT
	var hp: int = sim.actors.fighter.hp
	var bitten := false
	for index in 60:
		_frames(1)
		if int(sim.actors.fighter.hp) < hp:
			bitten = true
			break
	_check(bitten, "zombie bites an adjacent survivor it sees")
	_check(int(zombie.gesture_tick) == sim.tick, "bite gesture is on the damage tick")
	var player := _player("z3")
	var contact := player.get_animation("bite").length * Motion.CONTACT_PHASE.bite
	_check(player.assigned_animation == "bite" and absf(player.current_animation_position - contact) <= Sim.STEP + FRAME,
		"bite lunge shows on the damage tick")


# CQ11: a bitten survivor flinches on the damage tick; only animation changes.
func _hit_reactions() -> void:
	for pair in [["fighter", Vector2(25, 39)], ["scout", Vector2(40, 43)]]:
		var id: String = pair[0]
		_fresh()
		var sim: Sim = scene.sim
		var zombie: Dictionary = sim.actors.z3
		sim.actors[id].p = pair[1]
		sim.actors[id].prev = pair[1]
		zombie.p = pair[1] + Vector2.LEFT
		zombie.prev = zombie.p
		zombie.facing = Vector2.RIGHT
		var hp: int = sim.actors[id].hp
		var bitten := false
		for index in 60:
			_frames(1)
			if int(sim.actors[id].hp) < hp:
				bitten = true
				break
		_check(bitten, "%s is bitten" % id)
		var survivor: Dictionary = sim.actors[id]
		_check(survivor.gesture == "hit" and int(survivor.gesture_tick) == sim.tick, "%s's hit is on the damage tick" % id)
		_check(hp - int(survivor.hp) == 15 and int(zombie.cooldown) > 0, "%s: bite damage and cooldown are unchanged" % id)
		var player := _player(id)
		_check(player.assigned_animation == "hit" and player.current_animation_position <= Sim.STEP + FRAME,
			"%s's hit starts at the impact" % id)
		_frames(30)
		_check(player.assigned_animation == "idle", "%s blends back to idle after the hit" % id)
	# Death beats the hit.
	_fresh()
	var sim: Sim = scene.sim
	sim.actors.fighter.p = Vector2(25, 39)
	sim.actors.fighter.prev = sim.actors.fighter.p
	sim.actors.z3.p = Vector2(24, 39)
	sim.actors.z3.prev = sim.actors.z3.p
	sim.actors.z3.facing = Vector2.RIGHT
	sim.actors.fighter.hp = 10
	for index in 60:
		_frames(1)
		if int(sim.actors.fighter.hp) == 0:
			break
	_check(sim.actors.fighter.hp == 0 and sim.actors.fighter.gesture != "hit", "a fatal bite is not a hit")
	_frames(2)
	_check(_player("fighter").assigned_animation == "fall", "a fatal bite plays the fall")
	# A takedown in progress is not interrupted by another zombie's bite.
	_stage_takedown()
	sim = scene.sim
	sim.actors.z4.p = Vector2(26, 39)
	sim.actors.z4.prev = sim.actors.z4.p
	sim.actors.z4.facing = Vector2.LEFT
	var hp: int = sim.actors.fighter.hp
	for index in 20:
		_frames(1)
	_check(int(sim.actors.fighter.hp) < hp, "a second zombie bites Cass mid-takedown")
	_check(sim.actors.fighter.gesture == "takedown" and _player("fighter").assigned_animation == "takedown",
		"a bite does not replace the takedown")
	_frames(60)
	_check(sim.actors.z3.hp == 0, "the takedown still lands after the bite")


func _pause_and_retry() -> void:
	_stage_takedown()
	var sim: Sim = scene.sim
	var cass := _player("fighter")
	_frames(24)
	scene.paused = true
	var held := cass.current_animation_position
	var tick := sim.tick
	_frames(40)
	_check(sim.tick == tick and is_equal_approx(cass.current_animation_position, held), "pause holds the takedown pose")
	scene.paused = false
	var grip := -1.0
	for index in 120:
		_frames(1)
		if sim.actors.z3.hp == 0:
			grip = cass.current_animation_position
			break
	var contact := cass.get_animation("takedown").length * Motion.CONTACT_PHASE.takedown
	_check(absf(grip - contact) <= 0.1 * Motion.CONTACT_PHASE.takedown + FRAME, "takedown stays on the grip after resume")
	# Retry in the middle of a takedown.
	_stage_takedown()
	_frames(30)
	scene._command("retry")
	scene._command("confirm")
	scene.dialog_index = -1
	scene._show_dialogue()
	_frames(3)
	_check(_player("fighter").assigned_animation == "idle", "retry restarts Cass from idle")
	_check(_player("z3").assigned_animation != "fall" and scene.sim.actors.z3.hp > 0, "retry restores the zombie")


# Forward reach of Cass's right hand at a takedown clip time; restores the playing state after.
func _hand_reach(player: AnimationPlayer, at: float) -> float:
	var skeleton: Skeleton3D = scene.world.actors.fighter.skeleton
	var playing := player.assigned_animation
	var position := player.current_animation_position
	player.play("takedown", 0.0)
	player.seek(at, true)
	var reach := skeleton.get_bone_global_pose(skeleton.find_bone("RightHand")).origin.z
	player.play(playing, 0.0)
	player.seek(position, true)
	return reach


func _check(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)
