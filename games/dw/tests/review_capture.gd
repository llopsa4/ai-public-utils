extends SceneTree

const Sim = preload("res://src/house_sim.gd")
var house: Node3D
var frame := 0
var cast_review := OS.get_cmdline_user_args().has("--cast")
var seen_clips: Dictionary = {}


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	house = (load("res://src/house.tscn") as PackedScene).instantiate()
	root.add_child(house)
	house.dialog_index = -1
	house._show_dialogue()
	for zombie in house.sim.zombies:
		zombie.wait = 1200
	process_frame.connect(_direct)


func _direct() -> void:
	frame += 1
	var sim: Sim = house.sim
	if cast_review:
		_direct_cast(sim)
		return
	match frame:
		12:
			sim.order_move("fighter", Vector2(30, 40))
		62:
			sim.cycle_stance("fighter")
			sim.order_move("fighter", Vector2(30, 37))
			house._select("scout", false)
			sim.order_move("scout", Vector2(32, 38), true)
		113:
			sim.throw_lure("scout", Vector2(36, 36))
		146:
			var zombie: Dictionary = sim.actors.z3
			zombie.p = Vector2(29, 37)
			zombie.prev = zombie.p
			zombie.facing = Vector2.LEFT
			zombie.path = PackedVector2Array()
			zombie.mode = "wander"
			house._select("fighter", false)
			sim.order_target("fighter", "takedown", "z3")
		206:
			sim.order_move("fighter", Vector2(28, 33))
		262:
			house.world.camera_focus = Vector2(32, 33)
			house.world.update_camera()
		320:
			quit()


func _direct_cast(sim: Sim) -> void:
	for id in ["fighter", "scout", "z3", "z4"]:
		var clip: String = house.world.actors[id].motion.player.assigned_animation
		seen_clips[id + "/" + clip] = true
	match frame:
		12:
			sim.order_move("fighter", Vector2(30, 40))
		67:
			sim.cycle_stance("fighter")
			sim.order_move("fighter", Vector2(30, 37))
			house._select("scout", false)
			sim.order_move("scout", Vector2(32, 38), true)
		122:
			_place_zombie(sim.actors.z4, Vector2(40, 38), Vector2.RIGHT)
			sim.throw_lure("scout", Vector2(38, 41))
		145:
			house._select("fighter", false)
			sim.cycle_stance("fighter")
			sim.order_move("fighter", Vector2(28, 37))
		209:
			_place_zombie(sim.actors.z3, sim.actors.fighter.p + Vector2(-0.82, 0), Vector2.LEFT)
			sim.order_target("fighter", "takedown", "z3")
		306:
			house._select("scout", false)
			_place_zombie(sim.actors.z4, sim.actors.scout.p + Vector2(0.75, 0), Vector2.LEFT)
		334:
			sim.order_move("scout", Vector2(35, 44), true)
		393:
			var missing := PackedStringArray()
			for key in ["fighter/idle", "fighter/walk", "fighter/crouch", "fighter/crawl",
					"fighter/takedown", "scout/run", "scout/throw", "z3/fall", "z4/shamble", "z4/bite"]:
				if not seen_clips.has(key):
					missing.append(key)
			if missing.is_empty():
				print("Cast review captured all requested motions.")
			else:
				printerr("Cast review missing clips: " + ", ".join(missing))
			quit(0 if missing.is_empty() else 1)


func _place_zombie(zombie: Dictionary, point: Vector2, facing: Vector2) -> void:
	zombie.p = point
	zombie.prev = point
	zombie.facing = facing
	zombie.path = PackedVector2Array()
	zombie.mode = "wander"
	zombie.wait = 1200
