extends SceneTree
## D5: the enemy fighters. Each one circles, strafes and recovers; its bolts hit a still ship and miss
## a dashing one; fighters keep apart and strafe at most two at a time; missiles hurt them; every
## one has a hull bar. Headless. Run with a window and an absolute directory after `--` to also save a
## 1920×1080 capture of the three fighters in the room.

const Fighter := preload("res://src/enemies/fighter.gd")
const Bolt := preload("res://src/enemies/bolt.gd")
const Hull := preload("res://src/combat/hull.gd")
const Damage := preload("res://src/combat/damage.gd")
const ShipAbilities := preload("res://src/combat/ship_abilities.gd")

var room: Node3D
var ship: CharacterBody3D
var hull: Node
var enemies: Node3D
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if change_scene_to_file("res://src/main.tscn") != OK:
		_fail("Could not load the main scene.")
		_finish()
		return
	await scene_changed
	current_scene.get_node("Briefing").free()  # the opening briefing would pause the room
	room = current_scene.get_node("RoomViewport/CanyonRoom")
	ship = room.get_node("Leader")
	hull = ship.get_node("Hull")
	enemies = room.get_node("Enemies")
	ship.get_node("Pilot").process_mode = Node.PROCESS_MODE_DISABLED

	_test_room()
	await _test_bars()
	_set_rocks_solid(false)
	await _test_cycle()
	await _test_bolts_hit_and_miss()
	await _test_separation()
	await _test_strafe_limit()
	await _test_missile_damage()
	await _capture()
	_finish()


# --- the room ------------------------------------------------------------------------------------

func _test_room() -> void:
	var fighters := enemies.get_children()
	_check(fighters.size() == 3, "the room holds three enemy fighters")
	var table := ShipAbilities.load_table()
	var loadout: Dictionary = table["loadouts"]["fighter"]
	var all_hostile := true
	var all_hulled := true
	for fighter: Node in fighters:
		var fighter_hull: Node = Hull.of(fighter)
		all_hostile = all_hostile and fighter_hull.team == "hostile"
		all_hulled = all_hulled and is_equal_approx(fighter_hull.max_hull, loadout["hull"])
	_check(all_hostile and all_hulled, "each fighter is a hostile ship with the loadout's hull")
	_check(room.get_node_or_null("Practice") == null, "the practice targets are gone")


func _test_bars() -> void:
	var bars: Control = current_scene.get_node("EnemyBars")
	await physics_frame
	var hulls: Array = bars.bar_hulls()
	_check(hulls.size() == 3, "there is one hull bar per fighter")
	var at_1080 := Vector2(1920, 1080)
	var inside := true
	for fighter_hull: Node in hulls:
		var rect: Rect2 = bars.bar_rect(fighter_hull, at_1080)
		inside = inside and Rect2(Vector2.ZERO, at_1080).encloses(rect) and rect.size.x >= 60.0 and rect.size.y >= 8.0
	_check(inside, "every bar sits on screen and is at least 60×8 px at 1080p")
	var one: Node = hulls[0]
	var rect: Rect2 = bars.bar_rect(one, at_1080)
	var camera: Camera3D = current_scene.get_node("RoomViewport").get_camera_3d()
	var ship_point := camera.unproject_position(one.body.global_position) * (1080.0 / 360.0)
	_check(rect.end.y < ship_point.y and absf(rect.get_center().x - ship_point.x) < 2.0,
		"a bar floats above its fighter")
	one.take_damage(Damage.new(40.0))
	_check(is_equal_approx(one.fraction(), 0.5), "a hit lowers the bar's fraction")
	one.reset()


# --- behavior ------------------------------------------------------------------------------------

## One fighter circles, strafes and recovers on its own, and keeps its range while circling.
func _test_cycle() -> void:
	var fighter := _solo_fighter(Vector3(4.24, 0, 4.24))
	fighter.seed_random(7)
	fighter.start_phase(Fighter.Phase.CIRCLE)
	var seen: Array[int] = [fighter.phase]
	fighter.phase_changed.connect(func(phase: int) -> void: seen.append(phase))
	var shots: Array[Vector3] = []
	var aimed: Array[float] = []
	fighter.abilities.used.connect(func(_ability: RefCounted, _slot: String) -> void:
		var bolt: Node3D = get_nodes_in_group(Bolt.GROUP).back()
		shots.append(bolt.direction)
		var to_ship: Vector3 = ship.global_position - fighter.global_position
		to_ship.y = 0.0
		aimed.append(bolt.direction.dot(to_ship.normalized())))
	var circle: Dictionary = fighter.settings["circle"]
	var low := INF
	var high := 0.0
	var frames := 0
	var limit := 16 * Engine.physics_ticks_per_second
	while seen.size() < 4 and frames < limit:
		await physics_frame
		frames += 1
		if fighter.phase == Fighter.Phase.CIRCLE and frames > Engine.physics_ticks_per_second / 2:
			var distance := fighter.global_position.distance_to(ship.global_position)
			low = minf(low, distance)
			high = maxf(high, distance)
	_check(seen == [Fighter.Phase.CIRCLE, Fighter.Phase.STRAFE, Fighter.Phase.RECOVER, Fighter.Phase.CIRCLE],
		"a fighter cycles circle, strafe, recover, circle")
	_check(low >= float(circle["radius"]) - float(circle["radius_tolerance"]) - 0.5 \
		and high <= float(circle["radius"]) + float(circle["radius_tolerance"]) + 0.5,
		"while circling it holds its range (%.1f to %.1f)" % [low, high])
	_check(shots.size() == int(fighter.settings["strafe"]["shots"]),
		"one run fires its burst of %d bolts" % int(fighter.settings["strafe"]["shots"]))
	_check(not aimed.is_empty() and aimed.min() > 0.95, "each bolt is aimed at the leader")
	await _until_no_bolts()
	_check(hull.hull < hull.max_hull, "bolts at a still leader hit it")
	_reset_leader()
	fighter.free()


func _test_bolts_hit_and_miss() -> void:
	var damages: Array[RefCounted] = []
	hull.damaged.connect(func(damage: RefCounted, _left: float) -> void: damages.append(damage))
	var fighter := _solo_fighter(Vector3(0, 0, -8))
	fighter.set_physics_process(false)  # it only stands there; the bolt is the test
	var bolt_damage := float(fighter.abilities.ability("primary").params["damage"])

	# A still leader is hit once, for the bolt's damage, and the record names the shooter.
	_reset_leader()
	_fire_at_leader(fighter)
	await _until_no_bolts()
	_check(is_equal_approx(hull.hull, hull.max_hull - bolt_damage), "a bolt deals its damage to a still leader")
	_check(damages.size() == 1 and damages[0].kind == "bolt_hit" and damages[0].role == "fighter" \
		and damages[0].source == fighter, "the hit records its kind, role and shooter")

	# A dash out of the line misses.
	_reset_leader()
	fighter.abilities.ability("primary").cooldown_left = 0.0
	_fire_at_leader(fighter)
	var bolt: Node3D = get_nodes_in_group(Bolt.GROUP).back()
	while is_instance_valid(bolt) and bolt.global_position.distance_to(ship.global_position) > 3.2:
		await physics_frame
	ship.move_input = Vector2(1, 0)
	ship.request_dash()
	await _until_no_bolts()
	ship.move_input = Vector2.ZERO
	_check(is_equal_approx(hull.hull, hull.max_hull), "a dash out of the line dodges the bolt")

	# Invulnerability alone lets a bolt through, even straight on: the leader behind it is hit.
	_reset_leader()
	var shield := _invulnerable_dummy(Vector3(0, 0, -3))
	fighter.abilities.ability("primary").cooldown_left = 0.0
	fighter.abilities.request("primary", ship.global_position)
	await _until_no_bolts()
	_check(is_equal_approx(hull.hull, hull.max_hull - bolt_damage), "a bolt passes through an invulnerable ship")
	_check(is_equal_approx(Hull.of(shield).hull, Hull.of(shield).max_hull), "the invulnerable ship takes nothing")
	shield.free()

	# Rocks stop bolts.
	_set_rocks_solid(true)
	var rock: Node3D = room.get_node("Cover/NorthCover")
	var rock_ground := Vector3(rock.global_position.x, 0, rock.global_position.z)
	_reset_leader()
	fighter.global_position = Vector3(rock_ground.x, 0.9, rock_ground.z - 5.0)
	ship.global_position = Vector3(rock_ground.x, 0.9, rock_ground.z + 4.0)
	fighter.abilities.ability("primary").cooldown_left = 0.0
	_fire_at_leader(fighter)
	await _until_no_bolts()
	_check(is_equal_approx(hull.hull, hull.max_hull), "a rock stops a bolt and shields what is behind it")
	_set_rocks_solid(false)
	fighter.free()


func _test_separation() -> void:
	_reset_leader()
	var apart: Array[Node3D] = [
		_add_fighter(Vector3(6.0, 0, -6.0)),
		_add_fighter(Vector3(6.3, 0, -6.0)),
		_add_fighter(Vector3(6.0, 0, -5.7)),
	]
	for fighter: Node3D in apart:
		fighter.abilities.process_mode = Node.PROCESS_MODE_DISABLED
	var closest := INF
	for frame in range(3 * Engine.physics_ticks_per_second):
		await physics_frame
		if frame > Engine.physics_ticks_per_second:
			for i in range(apart.size()):
				for j in range(i + 1, apart.size()):
					closest = minf(closest, apart[i].global_position.distance_to(apart[j].global_position))
	_check(closest >= 1.2, "fighters that start stacked pull apart and stay clear (closest %.2f)" % closest)
	_reset_leader()
	_clear_enemies()


func _test_strafe_limit() -> void:
	var group: Array[Node3D] = [
		_add_fighter(Vector3(-4.24, 0, 4.24)),
		_add_fighter(Vector3(4.24, 0, 4.24)),
		_add_fighter(Vector3(0, 0, -6.0)),
	]
	for fighter: Node3D in group:
		fighter.start_phase(Fighter.Phase.CIRCLE)
		fighter.abilities.process_mode = Node.PROCESS_MODE_DISABLED
	group[0].start_phase(Fighter.Phase.STRAFE)
	group[1].start_phase(Fighter.Phase.STRAFE)
	group[2]._phase_left = 0.0
	await physics_frame
	await physics_frame
	var limit := int(group[2].settings["strafe"]["max_at_once"])
	_check(limit == 2 and group[2].phase == Fighter.Phase.CIRCLE, "a third fighter waits while two are strafing")
	group[0].start_phase(Fighter.Phase.RECOVER)
	group[2]._phase_left = 0.0
	await physics_frame
	await physics_frame
	_check(group[2].phase == Fighter.Phase.STRAFE, "it starts its run when a place frees up")
	_reset_leader()
	_clear_enemies()


func _test_missile_damage() -> void:
	_reset_leader()
	var fighter := _solo_fighter(Vector3(0, 0, -6))
	fighter.set_physics_process(false)
	var fighter_hull: Node = Hull.of(fighter)
	var abilities: Node = ship.get_node("Abilities")
	abilities.bar.set_charge(3.0)
	abilities.request("primary", fighter.global_position)
	var frames := 0
	while not get_nodes_in_group("missiles").is_empty() and frames < 3 * Engine.physics_ticks_per_second:
		await physics_frame
		frames += 1
	var hit: float = abilities.ability("primary").params["hit_damage"]
	_check(is_equal_approx(fighter_hull.hull, fighter_hull.max_hull - hit), "a missile damages a fighter")
	fighter_hull.take_damage(Damage.new(1000.0))
	await physics_frame
	_check(not is_instance_valid(fighter) and get_nodes_in_group(Fighter.GROUP).is_empty(),
		"a fighter at zero hull is destroyed")


# --- capture -------------------------------------------------------------------------------------

func _capture() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 1 or DirAccess.make_dir_recursive_absolute(arguments[0]) != OK:
		_fail("Pass a writable absolute capture directory after --.")
		return
	_reset_leader()
	_clear_enemies()
	for spot: Vector3 in [Vector3(-4.0, 0, -4.0), Vector3(5.0, 0, 3.0), Vector3(-2.0, 0, 6.0)]:
		var fighter := _add_fighter(spot)
		fighter.set_physics_process(false)
	Hull.of(enemies.get_child(0)).take_damage(Damage.new(30.0))
	root.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
	for frame in range(20):
		await RenderingServer.frame_post_draw
	var path: String = arguments[0].path_join("fighters-%dx%d.png" % [root.size.x, root.size.y])
	_check(root.get_texture().get_image().save_png(path) == OK, "saved " + path)


# --- helpers -------------------------------------------------------------------------------------

func _add_fighter(ground: Vector3) -> Node3D:
	var fighter: Node3D = load("res://src/enemies/fighter.tscn").instantiate()
	enemies.add_child(fighter)
	fighter.global_position = Vector3(ground.x, 0.9, ground.z)
	return fighter


## Removes the room's own fighters and adds one at `ground`.
func _solo_fighter(ground: Vector3) -> Node3D:
	_clear_enemies()
	return _add_fighter(ground)


func _clear_enemies() -> void:
	for child: Node in enemies.get_children():
		enemies.remove_child(child)
		child.free()


func _reset_leader() -> void:
	ship.global_position = Vector3(0, ship.settings["hover_height"], 0)
	ship.velocity = Vector3.ZERO
	ship.move_input = Vector2.ZERO
	ship.rotation = Vector3.ZERO
	hull.setup(100.0, "squad")


func _fire_at_leader(fighter: Node3D) -> void:
	fighter.abilities.request("primary", ship.global_position)


## A solid ship-shaped body whose is_invulnerable() is true, with a hostile-to-the-shooter hull.
func _invulnerable_dummy(ground: Vector3) -> StaticBody3D:
	var script := GDScript.new()
	script.source_code = "extends StaticBody3D\nfunc is_invulnerable() -> bool:\n\treturn true\n"
	script.reload()
	var body := StaticBody3D.new()
	body.set_script(script)
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.6
	cylinder.height = 0.6
	shape.shape = cylinder
	body.add_child(shape)
	var dummy_hull: Node = Hull.new()
	dummy_hull.name = Hull.NODE_NAME
	dummy_hull.team = "squad"
	body.add_child(dummy_hull)
	room.add_child(body)
	body.global_position = Vector3(ground.x, 0.9, ground.z)
	return body


func _set_rocks_solid(solid: bool) -> void:
	for rock: StaticBody3D in room.get_node("Cover").get_children():
		rock.collision_layer = 1 if solid else 0


func _until_no_bolts() -> void:
	var frames := 0
	while not get_nodes_in_group(Bolt.GROUP).is_empty():
		frames += 1
		if frames > Engine.physics_ticks_per_second * 6:
			_fail("A bolt was still flying after 6 seconds.")
			return
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		failures += 1
		push_error("FAIL " + label)


func _fail(message: String) -> void:
	failures += 1
	push_error(message)


func _finish() -> void:
	if failures == 0:
		print("Downlink enemy test passed.")
		quit()
	else:
		push_error("Downlink enemy test: %d failure(s)." % failures)
		quit(1)
