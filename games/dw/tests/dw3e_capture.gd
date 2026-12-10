extends SceneTree

# DW3E review capture at the default gameplay camera. Windowed only:
# godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie out/comparison/dw3e-sync.avi --script res://tests/dw3e_capture.gd
# Stills of each contact go to out/comparison/dw3e/.
const Sim = preload("res://src/house_sim.gd")
var house: Node3D
var frame := 0
var marks: Dictionary = {}
var stills: Dictionary = {}
var out_dir := ProjectSettings.globalize_path("res://out/comparison/dw3e")


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	house = (load("res://src/house.tscn") as PackedScene).instantiate()
	root.add_child(house)
	house.dialog_index = -1
	house._show_dialogue()
	var sim: Sim = house.sim
	for zombie in sim.zombies:
		_place(zombie, Vector2(44, 25 + zombie.id.right(1).to_int()), Vector2.UP)
	_place(sim.actors.scout, Vector2(36, 45), Vector2.UP)
	process_frame.connect(_direct)


func _direct() -> void:
	frame += 1
	var sim: Sim = house.sim
	var cass: Dictionary = sim.actors.fighter
	match frame:
		3:
			# Prone through the doorway and a turn inside: the long prone body near walls.
			_place(cass, Vector2(31, 37), Vector2.LEFT)
			sim.cycle_stance("fighter")
			sim.cycle_stance("fighter")
			sim.order_move("fighter", Vector2(30, 33))
			_focus(Vector2(29.5, 35))
		185:
			sim.cycle_stance("fighter")
			_place(cass, Vector2(31, 41), Vector2.LEFT)
			_place(sim.actors.z3, Vector2(30.18, 41), Vector2.LEFT)
			sim.order_target("fighter", "takedown", "z3")
			_focus(Vector2(31, 41))
			marks.takedown = frame
		250:
			_place(sim.actors.z4, cass.p + Vector2(0.82, 0), Vector2.RIGHT)
			sim.order_target("fighter", "takedown", "z4")
			marks.spotted = frame
		265:
			sim.actors.z4.facing = Vector2.LEFT
		330:
			_place(sim.actors.scout, Vector2(34, 43), Vector2.UP)
			house._select("scout", false)
			_focus(Vector2(34.5, 42))
		334:
			sim.throw_lure("scout", Vector2(37, 40))
			marks.throw = frame
		380:
			quit()
	for name in ["crawl"]:
		if frame >= 3 and frame <= 180 and frame % 22 == 8:
			_still("crawl-%03d" % frame)
	if marks.has("takedown") and not marks.has("kill") and sim.actors.z3.hp == 0:
		marks.kill = frame
	if marks.has("kill"):
		for offset in [-12, -6, 0, 3, 9, 15]:
			if frame == marks.kill + offset:
				_still("takedown%+d" % offset)
	if marks.has("takedown") and frame - int(marks.takedown) in [6, 12]:
		_still("takedown-start+%d" % (frame - int(marks.takedown)))
	if marks.has("spotted") and frame - int(marks.spotted) in [14, 17, 20, 26]:
		_still("spotted+%d" % (frame - int(marks.spotted)))
	if marks.has("spotted") and not marks.has("bite") and cass.hp < 100:
		marks.bite = frame
	if marks.has("bite") and frame - int(marks.bite) in [0, 4]:
		_still("bite+%d" % (frame - int(marks.bite)))
	if marks.has("throw") and frame - int(marks.throw) in [1, 4, 10]:
		_still("throw+%d" % (frame - int(marks.throw)))


func _still(label: String) -> void:
	if stills.has(label):
		return
	stills[label] = true
	var image := root.get_viewport().get_texture().get_image()
	var clips := []
	for id in ["fighter", "scout", "z3", "z4"]:
		clips.append("%s=%s" % [id, house.world.actors[id].motion.player.assigned_animation])
	image.save_png(out_dir.path_join("%03d-%s.png" % [frame, label]))
	print("STILL %03d %s %s" % [frame, label, " ".join(clips)])


func _focus(at: Vector2) -> void:
	house.world.camera_focus = at
	house.world.update_camera()


func _place(actor: Dictionary, point: Vector2, facing: Vector2) -> void:
	actor.p = point
	actor.prev = point
	actor.facing = facing
	actor.path = PackedVector2Array()
	if actor.side == "zombie":
		actor.mode = "wander"
		actor.wait = 1200
