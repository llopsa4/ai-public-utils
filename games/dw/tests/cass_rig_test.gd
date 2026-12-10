extends SceneTree

const Sim = preload("res://src/house_sim.gd")
const World = preload("res://src/house_world.gd")
var failures: PackedStringArray = []
var scene: Node3D


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	scene = (load("res://src/house.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	scene.dialog_index = -1
	scene._show_dialogue()
	for zombie in scene.sim.zombies:
		zombie.wait = 1200
	scene.set_process(false)
	if OS.get_cmdline_user_args().has("--showcase"):
		process_frame.connect(_showcase)
		return
	_verify()
	_verify_cast()
	scene.queue_free()
	await process_frame
	for failure in failures:
		printerr("FAIL: " + failure)
	print("Cass rig tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


func _verify() -> void:
	var figure: Dictionary = scene.world.actors.fighter
	var skeleton: Skeleton3D = figure.skeleton
	var player: AnimationPlayer = figure.motion.player
	var meshes: Array[Node] = figure.root.find_children("SkinnedCass", "MeshInstance3D", true, false)
	_check(meshes.size() == 1 and meshes[0].skin != null, "one skinned Cass mesh imports")
	var foot := skeleton.find_bone("LeftFoot")
	var hips := skeleton.find_bone("Hips")
	_check(foot >= 0 and hips >= 0, "humanoid ankle and hips import")
	for clip in ["idle", "walk", "run", "crouch_idle", "crouch", "fall", "crawl", "crawl_idle"]:
		_check(player.has_animation(clip), "Cass imports " + clip)
		_check(player.has_animation("authored_" + clip), "Cass imports authored_" + clip)
	if not failures.is_empty():
		return
	var sim: Sim = scene.sim
	var cass: Dictionary = sim.actors.fighter
	var prefix := "" if World.USE_QUATERNIUS_CASS else "authored_"
	figure.motion.pose(cass, cass.p, sim.tick, 0.0, Sim.STEP)
	_check(player.assigned_animation == prefix + "idle", "idle through normal scene controller")
	_check(sim.order_move("fighter", Vector2(30, 39)), "walking order accepted on the original map")
	_advance(5)
	_check(player.assigned_animation == prefix + "walk", "walking order selects the skinned walk")
	sim.cycle_stance("fighter")
	_advance(5)
	_check(player.assigned_animation == prefix + "crouch", "moving in low stance selects crouched motion")
	var motion_time := player.current_animation_position
	figure.motion.pose(cass, cass.p, sim.tick, 0.0, 0.0)
	_check(is_equal_approx(motion_time, player.current_animation_position), "paused motion holds pose")
	sim.cycle_stance("fighter")
	_advance(5)
	_check(player.assigned_animation == "crawl", "crawl stance selects prone movement")
	_advance(60)
	_check(cass.p.is_equal_approx(Vector2(30, 39)), "Cass reaches the destination while prone")
	_check(player.assigned_animation == "crawl_idle", "stopping in crawl stance selects prone idle")

	# The retargeted flat-foot windows exclude heel strike and toe roll.
	_check_plant(player, skeleton, foot, "walk", 1.47, 0.08, 0.25)
	_check_plant(player, skeleton, foot, "crouch", 1.46, 0.08, 0.25)
	# The sprint plants briefly on the toes. The ankle rises during that contact.
	_check_plant(player, skeleton, foot, "run", 5.70, 0.65, 0.75, 0.07)
	_check_plant(player, skeleton, foot, "authored_walk", 1.24, 0.08, 0.52)
	_check_plant(player, skeleton, foot, "authored_crouch", 1.32, 0.08, 0.58)
	var stand_height := _bone_at(player, skeleton, prefix + "idle", hips, 0.3).y
	var crouch_height := _bone_at(player, skeleton, prefix + "crouch_idle", hips, 0.3).y
	_check(stand_height - crouch_height > 0.24, "crouch visibly lowers Cass's center of mass")
	_verify_prone(player, skeleton, hips, crouch_height, 0.52)


func _verify_prone(player: AnimationPlayer, skeleton: Skeleton3D, hips: int, crouch_height: float, stride: float) -> void:
	var chest := skeleton.find_bone("Chest")
	var head := skeleton.find_bone("Head")
	var hand := skeleton.find_bone("LeftHand")
	for clip in ["crawl_idle", "crawl"]:
		for phase in [0.0, 0.25, 0.5, 0.75]:
			var pelvis := _bone_at(player, skeleton, clip, hips, phase)
			var torso := skeleton.get_bone_global_pose(chest).origin
			var neck := skeleton.get_bone_global_pose(head).origin
			_check(pelvis.y > 0.10 and pelvis.y < 0.16 and crouch_height - pelvis.y > 0.30,
				clip + " keeps the pelvis near the ground and well below crouch")
			_check(torso.y > 0.10 and torso.y < 0.20 and torso.z - pelvis.z > 0.27,
				clip + " keeps the torso low and horizontal")
			_check(neck.y > torso.y and neck.z > torso.z, clip + " keeps the head raised and forward")
	var first := _bone_at(player, skeleton, "crawl", hand, 0.08)
	var last := _bone_at(player, skeleton, "crawl", hand, 0.58)
	var recovered := _bone_at(player, skeleton, "crawl", hand, 0.82)
	_check(first.y > 0.03 and first.y < 0.08 and absf(first.y - last.y) < 0.015,
		"prone crawl keeps the pulling wrist close to the ground")
	_check(first.distance_to(last + Vector3(0, 0, stride * 0.5)) < 0.025,
		"the pulling hand anchors against the crawl stride")
	_check(recovered.y > first.y + 0.05, "the wrist lifts between pulls")


func _verify_cast() -> void:
	for id in ["scout", "z4"]:
		var is_scout: bool = id == "scout"
		var figure: Dictionary = scene.world.actors[id]
		var role := "Eli" if is_scout else "Zombie"
		var meshes: Array[Node] = figure.root.find_children("Skinned" + role, "MeshInstance3D", true, false)
		_check(meshes.size() == 1 and meshes[0].skin != null, role + " imports as one skinned mesh")
		var player: AnimationPlayer = figure.motion.player
		var skeleton: Skeleton3D = figure.skeleton
		var clips := ["walk", "run", "crawl", "throw"] if is_scout else ["shamble", "chase", "bite", "fall"]
		for clip in clips:
			_check(player.has_animation(clip), role + " imports " + clip)
		if not failures.is_empty():
			continue
		var foot := skeleton.find_bone("LeftFoot")
		if is_scout:
			_verify_eli(player, skeleton, foot)
		else:
			_verify_zombie(player, skeleton, foot)


func _verify_zombie(player: AnimationPlayer, skeleton: Skeleton3D, foot: int) -> void:
	for clip in ["idle", "scratch", "authored_idle", "authored_shamble"]:
		_check(player.has_animation(clip), "Zombie imports " + clip)
	if not failures.is_empty():
		return
	_check_plant(player, skeleton, foot, "shamble", 1.33, 0.05, 0.25)
	_check_plant(player, skeleton, foot, "authored_shamble", 1.04, 0.08, 0.65)
	var hips := skeleton.find_bone("Hips")
	var down := _bone_at(player, skeleton, "fall", hips, 1.0)
	var settled := _bone_at(player, skeleton, "fall", hips, 0.95)
	_check(down.y < 0.17 and down.distance_to(settled) < 0.02, "zombie fall settles near the ground")
	var zombie: Dictionary = scene.sim.actors.z4.duplicate(true)
	var interval := World.FigureMotion.SCRATCH_INTERVAL_TICKS
	var scratch_tick := posmod(-String(zombie.id).hash(), interval) + interval
	for live in [true, false]:
		var motion := World.FigureMotion.new(player, zombie.p, "zombie", live)
		motion.pose(zombie, zombie.p, scratch_tick - 1, 0.0, Sim.STEP)
		_check(player.assigned_animation == ("idle" if live else "authored_idle"), "zombie starts idle")
		motion.pose(zombie, zombie.p, scratch_tick, 0.0, Sim.STEP)
		_check(player.assigned_animation == ("scratch" if live else "authored_idle"),
			"only the live zombie scratches on its scheduled tick")
		motion.pose(zombie, zombie.p + Vector2(0.25, 0), scratch_tick + 1, 0.0, Sim.STEP)
		_check(player.assigned_animation == ("shamble" if live else "authored_shamble"),
			"zombie movement interrupts idle or scratch with the appropriate gait")


func _verify_eli(player: AnimationPlayer, skeleton: Skeleton3D, foot: int) -> void:
	for clip in ["idle", "walk", "run", "crouch_idle", "crouch", "crawl_idle", "crawl", "fall"]:
		_check(player.has_animation(clip) and player.has_animation("authored_" + clip), "Eli imports both versions of " + clip)
	if not failures.is_empty():
		return
	_check_plant(player, skeleton, foot, "walk", 1.47, 0.08, 0.25)
	_check_plant(player, skeleton, foot, "run", 5.70, 0.65, 0.75, 0.07)
	_check_plant(player, skeleton, foot, "crouch", 1.46, 0.08, 0.25)
	_check_plant(player, skeleton, foot, "authored_walk", 1.31, 0.08, 0.52)
	_check_plant(player, skeleton, foot, "authored_run", 2.10, 0.08, 0.34)
	var hips := skeleton.find_bone("Hips")
	var crouch := _bone_at(player, skeleton, "crouch_idle", hips, 0.3).y
	_verify_prone(player, skeleton, hips, crouch, 0.50)
	for live in [true, false]:
		var eli: Dictionary = scene.sim.actors.scout.duplicate(true)
		var motion := World.FigureMotion.new(player, eli.p, "eli", live)
		var prefix := "" if live else "authored_"
		_check(player.assigned_animation == prefix + "idle", "Eli starts in " + prefix + "idle")
		for gait: String in ["walk", "run", "crouch", "crawl"]:
			eli.stance = "walk" if gait == "run" else gait
			var speed: float = scene.sim.characters.scout.speed[gait]
			eli.p += Vector2.RIGHT * speed * Sim.STEP
			motion.pose(eli, eli.p, 1, 0.0, Sim.STEP)
			_check(player.assigned_animation == prefix + gait, "Eli selects " + prefix + gait)
			for tick in range(2, 7):
				motion.pose(eli, eli.p, tick, 0.0, Sim.STEP)
			var idle := "idle" if gait in ["walk", "run"] else gait + "_idle"
			_check(player.assigned_animation == prefix + idle, "Eli stops in " + prefix + idle)
		eli.hp = 0
		motion.pose(eli, eli.p, 7, 0.0, Sim.STEP)
		_check(player.assigned_animation == prefix + "fall", "Eli selects " + prefix + "fall")


func _check_plant(player: AnimationPlayer, skeleton: Skeleton3D, foot: int, clip: String,
		distance: float, start_phase: float, end_phase: float, height_tolerance := 0.035) -> void:
	var start := _bone_at(player, skeleton, clip, foot, start_phase)
	var end := _bone_at(player, skeleton, clip, foot, end_phase)
	var forward := Vector3(0, 0, distance * (end_phase - start_phase))
	var drift := (end + forward).distance_to(start)
	print("%s ankle drift %.3f world units across the planted sample" % [clip, drift])
	_check(drift < 0.075, clip + " keeps the planted ankle near one point")
	_check(absf(start.y - end.y) < height_tolerance, clip + " limits ankle height change during contact")


func _bone_at(player: AnimationPlayer, skeleton: Skeleton3D, clip: String, bone: int, phase: float) -> Vector3:
	player.play(clip, 0.0)
	player.advance(0.0)
	player.seek(player.current_animation_length * phase, true)
	return skeleton.get_bone_global_pose(bone).origin


func _advance(steps: int) -> void:
	for index in range(steps):
		scene.sim.step()
		scene.world.draw_state(1.0, Sim.STEP, scene.selected, 0.0, Sim.STEP)


func _check(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)


var _frame := 0
var _takedown_frame := 0
var _showcase_clips: Dictionary = {}


func _showcase() -> void:
	# Keep route and action timing identical in headless runs and movie captures.
	scene._process(1.0 / 30.0)
	_frame += 1
	var sim: Sim = scene.sim
	var player: AnimationPlayer = scene.world.actors.fighter.motion.player
	_showcase_clips[String(player.assigned_animation).trim_prefix("authored_")] = true
	match _frame:
		24:
			_check(sim.order_move("fighter", Vector2(30, 40)), "showcase walk route")
		82:
			sim.cycle_stance("fighter")
		94:
			_check(sim.order_move("fighter", Vector2(30, 37)), "showcase crouch route")
		154:
			sim.cycle_stance("fighter")
		166:
			_check(sim.order_move("fighter", Vector2(28, 37)), "showcase crawl route")
	if _frame >= 252 and _takedown_frame == 0 and player.assigned_animation == "crawl_idle":
		var cass: Dictionary = sim.actors.fighter
		var zombie: Dictionary = sim.actors.z3
		zombie.p = cass.p + Vector2(-0.82, 0)
		zombie.prev = zombie.p
		zombie.facing = Vector2.LEFT
		zombie.path = PackedVector2Array()
		zombie.mode = "wander"
		sim.order_target("fighter", "takedown", "z3")
		_takedown_frame = _frame
	if _frame >= 420 or (_takedown_frame > 0 and _frame >= _takedown_frame + 84):
		for clip in ["idle", "walk", "crouch_idle", "crouch", "crawl_idle", "crawl", "takedown"]:
			_check(_showcase_clips.has(clip), "showcase captured " + clip)
		_check(_takedown_frame > 0, "showcase takedown starts from prone idle")
		_check(sim.actors.z3.hp == 0, "showcase takedown completes")
		for failure in failures:
			printerr("FAIL: " + failure)
		print("Cass prone showcase: %s" % ("PASS" if failures.is_empty() else "FAIL"))
		quit(0 if failures.is_empty() else 1)
