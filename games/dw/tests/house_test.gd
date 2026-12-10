extends SceneTree

const Sim = preload("res://src/house_sim.gd")
var failures: PackedStringArray = []


func _initialize() -> void:
	_baseline_layout()
	_determinism()
	_takedown()
	_lure()
	_loot_and_result()
	_play_from_spawn()
	call_deferred("_scene_retry")


func _baseline_layout() -> void:
	var sim := Sim.new()
	_check(sim.actors.keys() == ["fighter", "scout", "z1", "z2", "z3", "z4"], "base slice actor IDs")
	_check(sim.crates.keys() == ["c1", "c2", "c3", "c4"], "base slice crate IDs")
	_check(sim.actors.fighter.p == Vector2(30, 45) and sim.actors.scout.p == Vector2(33, 45), "Phaser starting tiles")
	_check(sim.blocked(Vector2i(29, 35)) and not sim.blocked(Vector2i(28, 35)), "front wall and door")
	_check(not sim.line_clear(Vector2(28, 34), Vector2(34, 34)), "interior wall blocks sight")
	_check(sim.line_clear(Vector2(28, 30), Vector2(34, 30)), "interior opening admits sight")
	_check(not sim.visible_in_world(Vector2(28, 28)), "closed roof hides occupants")
	sim.actors.fighter.p = Vector2(28, 34)
	sim.step()
	_check(sim.roof_open and sim.visible_in_world(Vector2(28, 28)), "survivor entry exposes room")
	sim.actors.fighter.p = Vector2(30, 45)
	sim.step()
	_check(sim.roof_open, "roof stays open after leaving")


func _determinism() -> void:
	var first := Sim.new()
	var second := Sim.new()
	for sim in [first, second]:
		sim.cycle_stance("fighter")
		_check(sim.order_move("fighter", Vector2(30, 39)), "movement order accepted")
		_advance(sim, 8)
		_check(sim.actors.fighter.p.is_equal_approx(Vector2(30, 43)), "Cass moves at 2.5 tiles/s crouched")
		_advance(sim, 125)
	for id: String in first.actors:
		_check(first.actors[id] == second.actors[id], "seeded replay for " + id)
	var route := first.route(Vector2(28, 36), Vector2(28, 34))
	_check(route.size() == 2 and route[0] == Vector2(28, 35), "grid path uses doorway")
	_check(first.route(Vector2(28, 36), Vector2(29, 35)).is_empty(), "grid path rejects wall destinations")


func _takedown() -> void:
	var sim := Sim.new()
	var cass: Dictionary = sim.actors.fighter
	var zombie: Dictionary = sim.actors.z3
	zombie.p = Vector2(24, 39)
	zombie.facing = Vector2.LEFT
	cass.p = Vector2(25, 39)
	zombie.wait = 40
	_check(not sim.sees(zombie, cass), "zombies see only ahead")
	sim.order_target("fighter", "takedown", "z3")
	_advance(sim, 9)
	_check(zombie.hp == 50, "takedown takes one second")
	sim.step()
	_check(zombie.hp == 0 and sim.rings.is_empty(), "takedown kills silently")
	var front := Sim.new()
	front.actors.z3.p = Vector2(24, 39)
	front.actors.z3.facing = Vector2.RIGHT
	front.actors.fighter.p = Vector2(25, 39)
	front.order_target("fighter", "takedown", "z3")
	front.step()
	_check(front.actors.z3.hp == 50 and front.actors.fighter.order.is_empty(), "seen takedown aborts")


func _lure() -> void:
	var sim := Sim.new()
	sim.actors.scout.p = Vector2(40, 43)
	var near := Vector2(43, 42)
	_check(not sim.throw_lure("scout", Vector2(20, 45)), "lure rejects targets beyond eight tiles")
	_check(sim.throw_lure("scout", near), "Eli can use lure")
	sim.step()
	_check(sim.actors.z4.mode == "investigate" and sim.actors.z4.goal == near, "zombie pursues noise")
	_check(sim.rings.size() == 1, "lure provides noise feedback")
	_check(sim.throw_lure("scout", Vector2(35, 44)), "lure has no cooldown")
	_check(sim.actors.z4.goal == null, "new lure cancels the last investigation")


func _loot_and_result() -> void:
	var sim := Sim.new()
	for zombie in sim.zombies:
		zombie.hp = 0
	for id: String in sim.crates:
		var crate: Dictionary = sim.crates[id]
		sim.actors.fighter.p = crate.p
		sim.order_target("fighter", "open", id)
		_advance(sim, 19)
		_check(not crate.open, "crate requires two seconds: " + id)
		sim.step()
		_check(crate.open, "crate opens on tick 20: " + id)
	_check(sim.loot == {"food": 5, "scrap": 4, "ammo": 5} and sim.ammo == 8, "Phaser loot totals")
	_check(sim.status == "cleared", "clearing all zombies and crates wins")
	var failed := Sim.new()
	failed.actors.fighter.hp = 0
	failed.step()
	_check(failed.status == "failed", "losing either survivor fails")


func _play_from_spawn() -> void:
	var sim := Sim.new()
	for id in ["z3", "z4"]:
		_squad_attack(sim, id)
		_check(sim.actors[id].hp == 0, "playthrough defeats " + id)
	sim.order_move("fighter", Vector2(28, 34), true)
	sim.order_move("scout", Vector2(28, 34), true)
	for step in range(150):
		if sim.roof_open:
			break
		sim.step()
	_check(sim.roof_open, "playthrough enters through the front door")
	for id in ["z1", "z2"]:
		_squad_attack(sim, id)
		_check(sim.actors[id].hp == 0, "playthrough defeats " + id)
	for id in ["c1", "c4", "c2", "c3"]:
		sim.order_target("fighter", "open", id)
		for step in range(160):
			if sim.crates[id].open:
				break
			sim.step()
		_check(sim.crates[id].open, "playthrough opens " + id)
	_check(sim.status == "cleared", "normal orders clear the house from the original spawns")


func _squad_attack(sim: Sim, id: String) -> void:
	for actor in sim.survivors:
		sim.order_target(actor.id, "attack", id)
	for step in range(190):
		if sim.actors[id].hp == 0 or sim.status != "playing":
			break
		sim.step()


func _scene_retry() -> void:
	var scene := (load("res://src/house.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	_check(scene.dialogue.size() == 6 and scene.dialogue[0].speaker == "Cass", "original opening beat")
	_check(scene.hud._portrait.texture != null, "original dialogue portrait loads")
	var figure: Dictionary = scene.world.actors.fighter
	_check(figure.skeleton.find_bone("LeftFoot") >= 0, "skinned Blender rig imports")
	_check(figure.motion.player.has_animation("takedown") and figure.motion.player.has_animation("crawl"),
		"action and locomotion clips import")
	scene.dialog_index = -1
	scene._show_dialogue()
	var camera: Camera3D = scene.world.camera
	var point := camera.unproject_position(Vector3(29, 0, 40))
	_check(scene.world.point_at(point).distance_to(Vector2(29, 40)) < 0.001, "camera ground picking")
	scene._select("scout", false)
	scene._command("stance")
	_check(scene.sim.actors.scout.stance == "crouch", "UI selection and stance controls")
	scene.sim.actors.fighter.hp = 0
	scene.sim.crates.c1.open = true
	scene.sim.roof_open = true
	scene._command("retry")
	_check(scene.hud.confirming, "retry confirmation opens")
	scene._command("confirm")
	_check(scene.sim.actors.fighter.hp == 100 and not scene.sim.crates.c1.open, "retry restores units and crates")
	_check(not scene.sim.roof_open and scene.sim.tick == 0 and scene.dialog_index == 0, "retry restores roof and dialogue")
	scene.queue_free()
	await process_frame
	for failure in failures:
		printerr("FAIL: " + failure)
	print("House encounter tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


func _advance(sim: Sim, count: int) -> void:
	for index in count:
		sim.step()


func _check(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)
