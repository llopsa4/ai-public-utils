extends SceneTree
## D5: the enemy fighters. Each one circles, strafes and recovers; its bolts hit a still ship and miss
## a dashing one; fighters keep apart and strafe at most two at a time; missiles hurt them; every
## one has a hull bar. D30: the turret, interceptor and gunship stand-ins have their loadouts, sizes
## and damage stages; the turret holds fire without line of sight; the interceptor closes faster on
## a crippled target; the gunship fires its fan; each debuts in its room and mixes in later. Headless. Run with a window and an absolute directory after `--` to also save a
## 1920×1080 capture of the three fighters in the room.

const WindowCapture := preload("res://tests/window_capture.gd")

const Fighter := preload("res://src/enemies/fighter.gd")
const Bolt := preload("res://src/enemies/bolt.gd")
const Interceptor := preload("res://src/enemies/interceptor.gd")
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
	await _test_new_kinds()
	await _test_turret_sight()
	await _test_interceptor_pursuit()
	await _test_interceptor_cycle()
	await _test_gunship_spread()
	_test_debut_rooms()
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


# --- D30: new enemies ----------------------------------------------------------------------------

## Each stand-in is a hostile ship with its loadout's hull, sized to the concept brief against the
## fighter (art/STYLE.md: about 0.95×, 0.85× and 1.6×), and its damage stages slow it.
func _test_new_kinds() -> void:
	_reset_leader()
	var table := ShipAbilities.load_table()
	var fighter := _solo_fighter(Vector3(0, 0, -9))
	fighter.set_physics_process(false)
	var fighter_length := _visual_length(fighter)
	fighter.free()
	var sizes := {"turret": 0.95, "interceptor": 0.85, "gunship": 1.6}
	for kind: String in sizes:
		var enemy := _add_enemy(kind, Vector3(0, 0, -8))
		enemy.set_physics_process(false)
		var enemy_hull: Node = Hull.of(enemy)
		_check(enemy_hull.team == "hostile" and is_equal_approx(enemy_hull.max_hull, table["loadouts"][kind]["hull"]),
			"the %s is a hostile ship with its loadout's hull" % kind)
		var ratio := _visual_length(enemy) / fighter_length
		_check(absf(ratio - float(sizes[kind])) <= 0.12,
			"the %s stand-in is %.2f× the fighter (brief %.2f×)" % [kind, ratio, sizes[kind]])
		var shape: Shape3D = enemy.get_node("Collision").shape
		_check(shape is CylinderShape3D and is_equal_approx(shape.radius, enemy.settings["collision_radius"]),
			"the %s hitbox uses its data radius" % kind)
		enemy_hull.take_damage(Damage.new(enemy_hull.max_hull * 0.5))
		var damaged: float = enemy.speed_multiplier()
		enemy_hull.take_damage(Damage.new(enemy_hull.max_hull * 0.2))
		_check(is_equal_approx(damaged, 0.85) and is_equal_approx(enemy.speed_multiplier(), 0.7),
			"the %s slows to 85%% damaged and 70%% crippled" % kind)
		enemy.free()
	var interceptor: Dictionary = _enemy_settings()["interceptor"]
	_check(float(interceptor["chase"]["speed"]) > float(ship.settings["max_speed"]),
		"an interceptor chases faster than the leader flies")
	var gunship: Dictionary = _enemy_settings()["gunship"]
	_check(float(gunship["standoff"]["speed"]) < float(_enemy_settings()["fighter"]["circle"]["speed"])
		and float(table["loadouts"]["gunship"]["hull"]) >= 3.0 * float(table["loadouts"]["fighter"]["hull"]),
		"a gunship is slower than a fighter with at least three times its hull")


## Behind a rock the turret never fires; in the open it fires once it has watched the leader for
## its lock time, aimed at it.
func _test_turret_sight() -> void:
	_reset_leader()
	_clear_enemies()
	_set_rocks_solid(true)
	var rock: Node3D = room.get_node("Cover/NorthCover")
	var rock_ground := Vector3(rock.global_position.x, 0, rock.global_position.z)
	var turret := _add_enemy("turret", rock_ground + Vector3(0, 0, -2.6))
	turret.skip_rest()
	ship.global_position = Vector3(rock_ground.x, 0.9, rock_ground.z + 3.0)
	var shots: Array[Vector3] = []
	turret.abilities.used.connect(func(_ability: RefCounted, _slot: String) -> void:
		var to_ship: Vector3 = ship.global_position - turret.global_position
		to_ship.y = 0.0
		shots.append(to_ship.normalized()))
	var saw := false
	for frame in range(2 * Engine.physics_ticks_per_second):
		await physics_frame
		saw = saw or turret.can_see_target()
	_check(turret.target == ship and not saw, "a rock blocks the turret's sight of the leader")
	_check(shots.is_empty() and is_equal_approx(hull.hull, hull.max_hull), "a turret holds fire without line of sight")

	ship.global_position = Vector3(rock_ground.x + 5.0, 0.9, rock_ground.z + 1.0)
	var frames := 0
	while shots.is_empty() and frames < 3 * Engine.physics_ticks_per_second:
		await physics_frame
		frames += 1
	var lock := float(turret.settings["lock_seconds"])
	_check(not shots.is_empty(), "the turret fires once it sees the leader")
	_check(frames >= int(lock * Engine.physics_ticks_per_second) - 1,
		"it watches for its lock time first (%.2f s)" % (float(frames) / Engine.physics_ticks_per_second))
	var bolt: Node3D = get_nodes_in_group(Bolt.GROUP).back() if not get_nodes_in_group(Bolt.GROUP).is_empty() else null
	_check(bolt != null and not shots.is_empty() and bolt.direction.dot(shots[0]) > 0.98, "its shell is aimed at the leader")
	turret.free()
	await _until_no_bolts()
	_set_rocks_solid(false)
	_reset_leader()


## An interceptor reaches attack range sooner when the leader is crippled.
func _test_interceptor_pursuit() -> void:
	var intact := await _frames_to_reach(false)
	var crippled := await _frames_to_reach(true)
	_check(intact > 0 and crippled > 0 and crippled < intact * 0.92,
		"an interceptor closes on a crippled leader faster (%d frames) than on an intact one (%d)" % [crippled, intact])
	_reset_leader()


func _frames_to_reach(crippled: bool) -> int:
	_reset_leader()
	_clear_enemies()
	if crippled:
		hull.take_damage(Damage.new(hull.max_hull * 0.7))
	var interceptor := _add_enemy("interceptor", Vector3(0, 0, -11))
	interceptor.abilities.process_mode = Node.PROCESS_MODE_DISABLED
	var frames := 0
	while interceptor.phase != Interceptor.Phase.BURST and frames < 6 * Engine.physics_ticks_per_second:
		await physics_frame
		frames += 1
	var reached: bool = interceptor.phase == Interceptor.Phase.BURST
	interceptor.free()
	return frames if reached else -1


## Chase, a burst of needles at the leader, a break away, and chase again.
func _test_interceptor_cycle() -> void:
	_reset_leader()
	_clear_enemies()
	var interceptor := _add_enemy("interceptor", Vector3(0, 0, -9))
	interceptor.seed_random(3)
	var seen: Array[int] = [interceptor.phase]
	interceptor.phase_changed.connect(func(phase: int) -> void: seen.append(phase))
	var shots := [0]
	interceptor.abilities.used.connect(func(_ability: RefCounted, _slot: String) -> void: shots[0] += 1)
	var frames := 0
	while seen.size() < 4 and frames < 8 * Engine.physics_ticks_per_second:
		await physics_frame
		frames += 1
	var phases := Interceptor.Phase
	_check(seen == [phases.CHASE, phases.BURST, phases.BREAK, phases.CHASE],
		"an interceptor chases, bursts, breaks away and chases again")
	_check(shots[0] == int(interceptor.settings["burst"]["shots"]),
		"one burst fires %d needles" % int(interceptor.settings["burst"]["shots"]))
	interceptor.free()
	await _until_no_bolts()
	_check(hull.hull < hull.max_hull, "needles at a still leader hit it")
	_reset_leader()


## One volley is a fan of `count` bolts across the arc, centred on the leader; the next is turned by
## half a gap.
func _test_gunship_spread() -> void:
	_reset_leader()
	_clear_enemies()
	await _until_no_bolts()
	var gunship := _add_enemy("gunship", Vector3(0, 0, -8))
	var params: Dictionary = gunship.abilities.ability("primary").params
	var volleys: Array = []
	gunship.abilities.used.connect(func(_ability: RefCounted, _slot: String) -> void:
		var to_ship: Vector3 = ship.global_position - gunship.global_position
		to_ship.y = 0.0
		var angles: Array[float] = []
		for bolt: Node3D in get_nodes_in_group(Bolt.GROUP):
			if not bolt.has_meta("volley"):
				bolt.set_meta("volley", volleys.size())
				angles.append(to_ship.normalized().signed_angle_to(bolt.direction, Vector3.UP))
		angles.sort()
		volleys.append(angles))
	gunship.set_volley_left(0.0)
	var frames := 0
	while volleys.size() < 1 and frames < Engine.physics_ticks_per_second:
		await physics_frame
		frames += 1
	gunship.abilities.ability("primary").cooldown_left = 0.0
	gunship.set_volley_left(0.0)
	while volleys.size() < 2 and frames < 2 * Engine.physics_ticks_per_second:
		await physics_frame
		frames += 1
	gunship.free()
	var count := int(params["count"])
	var arc := deg_to_rad(float(params["arc_degrees"]))
	var gap := arc / float(count - 1)
	var first: Array = volleys[0] if volleys.size() > 0 else []
	var second: Array = volleys[1] if volleys.size() > 1 else []
	_check(first.size() == count and second.size() == count, "each volley fires %d bolts" % count)
	if first.size() == count and second.size() == count:
		_check(absf(first[0] + arc * 0.5) < 0.02 and absf(first[count - 1] - arc * 0.5) < 0.02,
			"the fan spans %.0f degrees centred on the leader" % float(params["arc_degrees"]))
		_check(absf(second[0] + arc * 0.5 - gap * 0.5) < 0.03 and absf(second[count - 1] - arc * 0.5 - gap * 0.5) < 0.03,
			"the next volley is turned by half a gap")
	await _until_no_bolts()
	_reset_leader()


## Each new enemy debuts in its room as the only new kind (the turret and interceptor alone), and
## appears with other kinds later in the run. Turret waves give one spot per turret.
func _test_debut_rooms() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms.json"))
	var rooms: Array = data["rooms"]
	var debuts := {"fighter": 1, "turret": 3, "interceptor": 5, "gunship": 7}
	var alone := ["turret", "interceptor"]
	for kind: String in debuts:
		_check(data["enemy_scenes"].has(kind), "the %s has an enemy scene" % kind)
	for kind: String in ["turret", "interceptor", "gunship"]:
		var number: int = debuts[kind]
		var first_room := -1
		var mixed_later := false
		for index in range(rooms.size()):
			var waves: Array = rooms[index]["waves"]
			for wave_index in range(waves.size()):
				var enemies_in: Dictionary = waves[wave_index]["enemies"]
				if not enemies_in.has(kind):
					continue
				if first_room < 0:
					first_room = index + 1
				elif enemies_in.size() > 1:
					mixed_later = true
		_check(first_room == number, "the %s debuts in room %d" % [kind, number])
		var debut: Dictionary = rooms[number - 1]["waves"][0]["enemies"]
		var only_new := debut.has(kind)
		for other: String in debut:
			only_new = only_new and (other == kind or int(debuts.get(other, 99)) < number)
		_check(only_new, "the %s is the only new kind in room %d" % [kind, number])
		if kind in alone:
			_check(debut.keys() == [kind], "the %s debuts alone" % kind)
		_check(mixed_later, "the %s mixes with other kinds after its debut" % kind)
	var spots_ok := true
	for room_data: Dictionary in rooms:
		for wave: Dictionary in room_data["waves"]:
			var turrets := int(wave["enemies"].get("turret", 0))
			spots_ok = spots_ok and (turrets == 0 or wave.get("spots", {}).get("turret", []).size() == turrets)
	_check(spots_ok, "every turret wave gives one spot per turret")


func _enemy_settings() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies.json"))


## The longest flat side of a ship's visual meshes, in its own axes.
func _visual_length(body: Node3D) -> float:
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in body.get_node("Visual").find_children("*", "MeshInstance3D", true, false):
		var local := body.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		box = local if first else box.merge(local)
		first = false
	return maxf(box.size.x, box.size.z)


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
	_check(WindowCapture.save(root, path) == OK, "saved " + path)


# --- helpers -------------------------------------------------------------------------------------

func _add_fighter(ground: Vector3) -> Node3D:
	var fighter: Node3D = load("res://src/enemies/fighter.tscn").instantiate()
	enemies.add_child(fighter)
	fighter.global_position = Vector3(ground.x, 0.9, ground.z)
	return fighter


func _add_enemy(kind: String, ground: Vector3) -> Node3D:
	var enemy: Node3D = load("res://src/enemies/%s.tscn" % kind).instantiate()
	enemies.add_child(enemy)
	enemy.global_position = Vector3(ground.x, 0.9, ground.z)
	return enemy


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
