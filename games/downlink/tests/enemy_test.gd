extends SceneTree
## D5: the enemy fighters. Each one circles, strafes and recovers; its bolts hit a still ship and miss
## a dashing one; fighters keep apart and strafe at most two at a time; missiles hurt them; every
## one has a hull bar. D30: the turret, interceptor and gunship stand-ins have their loadouts, sizes
## and damage stages; the turret holds fire without line of sight; the interceptor closes faster on
## a crippled target; the gunship fires its fan; each debuts in its room and mixes in later. Headless. Run with a window and an absolute directory after `--` to also save a
## 1920×1080 capture of the three fighters in the room.

const WindowCapture := preload("res://tests/window_capture.gd")

const Fighter := preload("res://src/enemies/fighter.gd")
const Gunship := preload("res://src/enemies/gunship.gd")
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
	await _test_gunship_cover()
	await _test_gunship_range()
	await _test_gunship_timing()
	await _test_gunship_pause()
	await _test_gunship_cancel()
	await _test_gunship_dash()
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
	_reset_leader()
	var interceptor := _add_enemy("interceptor", Vector3(0, 0, -11))
	interceptor.set_physics_process(false)
	interceptor.target = ship
	var base_speed: float = interceptor.settings["chase"]["speed"]
	var stage_names := ["intact", "damaged", "crippled"]
	for stage in range(stage_names.size()):
		if stage > Hull.Stage.INTACT:
			hull.take_damage(Damage.new(hull.max_hull * (0.5 if stage == Hull.Stage.DAMAGED else 0.2)))
		var pursuit_speed: float = base_speed * interceptor.pursuit_bonus()
		var leader_speed: float = ship.top_speed()
		_check(hull.stage == stage and (pursuit_speed > leader_speed if stage == Hull.Stage.CRIPPLED else pursuit_speed < leader_speed),
			"straight chase against %s hull: %.2f m/s interceptor, %.2f m/s leader" % [stage_names[stage], pursuit_speed, leader_speed])
	interceptor.free()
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
	gunship.seed_random(5)
	var params: Dictionary = gunship.abilities.ability("primary").params
	var count := int(params["count"])
	var arc := deg_to_rad(float(params["arc_degrees"]))
	var gap := arc / float(count - 1)
	_check(count == 5, "the volley is exactly five bolts")
	for index in range(2):
		gunship.abilities.ability("primary").cooldown_left = 0.0
		var shot := await _gunship_volley(gunship)
		var label := "volley %d" % index
		_check(shot["fired"], label + " fires")
		if not shot["fired"]:
			break
		var to_ship: Vector3 = shot["to_ship"]
		var turn := 0.0 if index == 0 else gap * 0.5
		var lanes := _sorted_by_angle(shot["mesh_lanes"], to_ship)
		var bolts := _sorted_by_angle(shot["bolts"], to_ship)
		_check(lanes.size() == count and shot["lanes"].size() == count, label + " shows exactly five lanes")
		_check(bolts.size() == count, label + " fires exactly five bolts")
		if lanes.size() != count or bolts.size() != count:
			continue
		var fan_ok := true
		var match_ok := true
		var spawn_ok := true
		var clip_ok := true
		for lane_index in range(count):
			var lane: Dictionary = lanes[lane_index]
			var expected := -arc * 0.5 + gap * lane_index + turn
			fan_ok = fan_ok and absf(lane["angle"] - expected) < 0.01
			# The rendered heading is the bolt's heading, and the line starts where the bolt spawns.
			match_ok = match_ok and absf(lane["angle"] - bolts[lane_index]["angle"]) < 0.005
			spawn_ok = spawn_ok and lane["start"].distance_to(bolts[lane_index]["position"]) < 0.02 \
				and absf(lane["start"].distance_to(shot["origin"]) - float(params["spawn_offset"])) < 0.01
			clip_ok = clip_ok and lane["end"].distance_to(_expected_lane_end(shot["origin"], lane["heading"], params)) < 0.02
		_check(fan_ok, label + (" spans the arc centred on the leader" if index == 0 \
			else " is the same fan turned by half a gap"))
		_check(match_ok, label + ": each rendered lane heading matches an actual bolt heading")
		_check(spawn_ok, label + ": lanes start at the bolt spawn offset")
		_check(clip_ok, label + ": lanes end at the first rock or wall, or the end of bolt travel")
		_check(shot["position_held"], label + ": the gunship stood still from the lock to the shot")
		await _until_no_bolts()
		_reset_leader()
	gunship.free()
	await _until_no_bolts()
	_reset_leader()


## Brings a drifting gunship to a volley: waits for the lock, snapshots what is drawn, waits for the
## shot and snapshots the bolts it spawned. Returns the snapshots and whether it fired.
func _gunship_volley(gunship: Node3D) -> Dictionary:
	var shot := {"fired": false, "lanes": [], "mesh_lanes": [], "bolts": [], "to_ship": Vector3.ZERO,
		"origin": Vector3.ZERO, "position_held": false}
	var spots: Array[Vector3] = []
	var on_fired := func(_index: int) -> void:
		spots.append(gunship.global_position)
		for bolt: Node3D in get_nodes_in_group(Bolt.GROUP):
			if not bolt.has_meta("seen"):
				bolt.set_meta("seen", true)
				shot["bolts"].append({"heading": bolt.direction, "position": bolt.global_position})
	gunship.volley_fired.connect(on_fired, CONNECT_ONE_SHOT)
	gunship.set_volley_left(0.0)
	var locked := await _until(2 * Engine.physics_ticks_per_second, func() -> bool: return gunship.is_locked())
	if not locked:
		return shot
	var to_ship: Vector3 = ship.global_position - gunship.global_position
	to_ship.y = 0.0
	shot["to_ship"] = to_ship.normalized()
	shot["origin"] = gunship.global_position
	shot["lanes"] = gunship.warning.lanes.duplicate()
	shot["mesh_lanes"] = _mesh_lanes(gunship.warning)
	await _until(2 * Engine.physics_ticks_per_second, func() -> bool: return not spots.is_empty())
	shot["fired"] = not spots.is_empty()
	shot["position_held"] = shot["fired"] and spots[0].distance_to(shot["origin"]) < 0.001
	return shot


## What the warning's mesh really draws: one {start, end, heading} per lane, read back from the
## ribbon vertices (four per lane: start left/right, end right/left).
func _mesh_lanes(warning: MeshInstance3D) -> Array:
	var found := []
	var mesh := warning.mesh as ArrayMesh
	if mesh == null or mesh.get_surface_count() == 0:
		return found
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for lane in range(vertices.size() / 4):
		var start := (vertices[lane * 4] + vertices[lane * 4 + 1]) * 0.5
		var end := (vertices[lane * 4 + 2] + vertices[lane * 4 + 3]) * 0.5
		found.append({"start": start, "end": end, "heading": (end - start).normalized()})
	return found


## Entries (with a "heading") sorted by their signed angle from `reference`, which each gains as "angle".
func _sorted_by_angle(entries: Array, reference: Vector3) -> Array:
	var sorted := []
	for entry: Dictionary in entries:
		var copy := entry.duplicate()
		copy["angle"] = reference.signed_angle_to(entry["heading"], Vector3.UP)
		sorted.append(copy)
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["angle"] < b["angle"])
	return sorted


## Where a bolt fired from `origin` along `heading` ends, by the bolt's own rules, found with a ray
## of our own: range counts from the ship, a rock or wall (layer 1) stops it.
func _expected_lane_end(origin: Vector3, heading: Vector3, params: Dictionary) -> Vector3:
	var offset := float(params["spawn_offset"])
	var end := origin + heading * float(params["range"])
	var query := PhysicsRayQueryParameters3D.create(origin, end, 1)
	var hit := room.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		end = hit["position"]
		end.y = origin.y
	if origin.distance_to(end) <= offset:
		return origin + heading * offset
	return end


## Waits for `condition` for at most `max_frames` physics frames; true if it came true.
func _until(max_frames: int, condition: Callable) -> bool:
	var frames := 0
	while not condition.call():
		if frames >= max_frames:
			return false
		await physics_frame
		frames += 1
	return true


func _frames(count: int) -> void:
	for _i in range(count):
		await physics_frame


## A rock of our own in the middle lane: the middle line and bolt stop at its face, the rest do not.
func _test_gunship_cover() -> void:
	_reset_leader()
	_clear_enemies()
	await _until_no_bolts()
	var rock := StaticBody3D.new()
	rock.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 2.0, 0.6)
	shape.shape = box
	rock.add_child(shape)
	room.add_child(rock)
	rock.global_position = Vector3(0, 0.9, -3.0)  # the face toward the gunship is at z = -3.3
	var gunship := _add_enemy("gunship", Vector3(0, 0, -8))
	var params: Dictionary = gunship.abilities.ability("primary").params
	var middle_bolt: Array = [null]
	var find_middle := func(_index: int) -> void:
		for bolt: Node3D in get_nodes_in_group(Bolt.GROUP):
			if absf(bolt.direction.x) < 0.01:
				middle_bolt[0] = bolt
	gunship.volley_fired.connect(find_middle)
	var shot := await _gunship_volley(gunship)
	var lanes := _sorted_by_angle(shot["mesh_lanes"], shot["to_ship"])
	if lanes.size() == 5 and shot["fired"]:
		var full := float(params["range"])
		_check(absf(lanes[2]["end"].z + 3.3) < 0.05, "the middle lane is clipped at the rock face")
		_check(lanes[2]["end"].distance_to(shot["origin"]) < full - 3.0, "a clipped lane is shorter than bolt travel")
		_check(lanes[0]["end"].distance_to(_expected_lane_end(shot["origin"], lanes[0]["heading"], params)) < 0.02
			and lanes[4]["end"].distance_to(_expected_lane_end(shot["origin"], lanes[4]["heading"], params)) < 0.02,
			"lanes the rock does not cover are not clipped by it")
		var bolt: Node3D = middle_bolt[0]
		var last := Vector3.ZERO
		while is_instance_valid(bolt):
			last = bolt.global_position
			await physics_frame
		_check(absf(last.z + 3.3) < 0.1, "the middle bolt bursts where its lane ends")
	else:
		_fail("The cover volley did not fire.")
	gunship.free()
	rock.free()
	await _until_no_bolts()
	_reset_leader()


## In open ground (far from every wall) the lanes are the full bolt travel, which includes the
## spawn offset, and a bolt bursts exactly where its lane ends.
func _test_gunship_range() -> void:
	_reset_leader()
	_clear_enemies()
	await _until_no_bolts()
	var gunship := _add_enemy("gunship", Vector3(500, 0, 500))
	var params: Dictionary = gunship.abilities.ability("primary").params
	var ends: Array[Vector3] = []
	var track := func(_index: int) -> void:
		for bolt: Node3D in get_nodes_in_group(Bolt.GROUP):
			bolt.tree_exiting.connect(func() -> void: ends.append(bolt.global_position))
	gunship.volley_fired.connect(track)
	var shot := await _gunship_volley(gunship)
	if shot["fired"] and shot["mesh_lanes"].size() == 5:
		var travel := float(params["range"]) - float(params["spawn_offset"])
		var full := true
		for lane: Dictionary in shot["mesh_lanes"]:
			full = full and absf(lane["start"].distance_to(lane["end"]) - travel) < 0.001
		_check(full, "open lanes run range minus spawn offset (%.1f) from the spawn point" % travel)
		# Observe the final position, including the last partial step before the bolt is freed.
		var reach_ok := await _until(8 * Engine.physics_ticks_per_second, func() -> bool: return ends.size() == 5)
		for end in ends:
			var travelled := end.distance_to(shot["origin"])
			reach_ok = reach_ok and absf(travelled - float(params["range"])) < 0.01
		_check(reach_ok, "every bolt flies exactly as far as its lane (range %.0f from the ship)" % float(params["range"]))
	else:
		_fail("The range volley did not fire.")
	gunship.free()
	await _until_no_bolts()
	_reset_leader()


## Brake 0.2 s to a stop, lock 0.7 s without moving, fire, drift again, and keep a 2.8 s cadence.
func _test_gunship_timing() -> void:
	_reset_leader()
	_clear_enemies()
	await _until_no_bolts()
	var gunship := _add_enemy("gunship", Vector3(0, 0, -8))
	gunship.seed_random(2)
	var settings: Dictionary = gunship.settings
	var rate := Engine.physics_ticks_per_second
	var ticks := [0]
	var fired_at: Array[int] = []
	gunship.volley_fired.connect(func(_index: int) -> void: fired_at.append(ticks[0]))
	gunship.set_volley_left(10.0)
	for _i in range(rate):
		await physics_frame
	_check(gunship.velocity.length() > 0.5 and not gunship.is_winding_up(), "a gunship drifts between volleys")
	gunship.abilities.ability("primary").cooldown_left = 0.0
	gunship.set_volley_left(0.0)
	var braking := await _until(5, func() -> bool: return gunship.phase == Gunship.Phase.BRAKE)
	_check(braking, "the telegraph starts with a brake")
	var brake_frames := 0
	while gunship.phase == Gunship.Phase.BRAKE and brake_frames < rate:
		await physics_frame
		brake_frames += 1
	var expected_brake := int(roundf(float(settings["brake_seconds"]) * rate))
	_check(absi(brake_frames - expected_brake) <= 1, "the brake lasts %.1f s (%d frames)" % [float(settings["brake_seconds"]), brake_frames])
	_check(gunship.is_locked() and gunship.velocity.length() < 0.001, "the gunship is stopped when the aim locks")
	var at_lock: Vector3 = gunship.global_position
	var yaw: float = gunship.rotation.y
	var lock_frames := 0
	var moved := false
	while gunship.is_locked() and lock_frames < 2 * rate:
		await physics_frame
		lock_frames += 1
		if gunship.is_locked():  # the frame it fires it is free to move again
			moved = moved or gunship.global_position.distance_to(at_lock) > 0.0001 or absf(gunship.rotation.y - yaw) > 0.0001
	var expected_lock := int(roundf(float(settings["windup_seconds"]) * rate))
	_check(absi(lock_frames - expected_lock) <= 1, "the lock lasts %.1f s (%d frames)" % [float(settings["windup_seconds"]), lock_frames])
	_check(not moved, "the gunship neither moves nor turns while locked")
	_check(fired_at.size() == 1, "the volley fires when the lock ends")
	# Count physics frames from here (one frame after the shot) to the next shot.
	ticks[0] = 0
	for _i in range(rate / 2):
		await physics_frame
		ticks[0] += 1
	_check(not gunship.is_winding_up() and gunship.velocity.length() > 0.3, "it resumes drifting after the volley")
	var frames := 0
	while fired_at.size() < 2 and frames < 5 * rate:
		await physics_frame
		ticks[0] += 1
		frames += 1
	_check(fired_at.size() == 2, "a second volley follows")
	_check(gunship.volleys == 2, "the volley count follows the shots")
	# volley_seconds is fire to fire: 2.8 s = 168 frames, give or take the frame of observation.
	var cadence := int(roundf(float(settings["volley_seconds"]) * rate))
	_check(fired_at.size() == 2 and absi(fired_at[1] - cadence) <= 2,
		"volleys keep a %.1f s cadence (%d frames)" % [float(settings["volley_seconds"]), fired_at[1] if fired_at.size() == 2 else -1])
	gunship.free()
	await _until_no_bolts()
	_reset_leader()


## Pausing the tree keeps the state, the lines and the remaining time exactly; resuming fires the
## very lanes that were shown.
func _test_gunship_pause() -> void:
	_reset_leader()
	_clear_enemies()
	await _until_no_bolts()
	var gunship := _add_enemy("gunship", Vector3(0, 0, -8))
	gunship.seed_random(4)
	var fired: Array = []
	var collect := func(_index: int) -> void:
		for bolt: Node3D in get_nodes_in_group(Bolt.GROUP):
			if not bolt.has_meta("seen"):
				bolt.set_meta("seen", true)
				fired.append({"heading": bolt.direction})
	gunship.volley_fired.connect(collect)
	gunship.set_volley_left(0.0)
	await _until(5, func() -> bool: return gunship.phase == Gunship.Phase.BRAKE)
	# Paused while braking.
	var left_braking: float = gunship.volley_left()
	var position_braking: Vector3 = gunship.global_position
	paused = true
	for _i in range(30):
		await physics_frame
	paused = false
	_check(gunship.phase == Gunship.Phase.BRAKE and is_equal_approx(gunship.volley_left(), left_braking) \
		and gunship.global_position.is_equal_approx(position_braking), "pausing during the brake keeps its state and time")
	var locked := await _until(60, func() -> bool: return gunship.is_locked())
	_check(locked, "the brake finishes after the pause")
	if not locked:
		gunship.free()
		return
	# Paused while locked.
	for _i in range(10):
		await physics_frame
	var left_locked: float = gunship.volley_left()
	var drawn_before := _mesh_lanes(gunship.warning)
	var to_ship: Vector3 = ship.global_position - gunship.global_position
	to_ship.y = 0.0
	to_ship = to_ship.normalized()
	paused = true
	for _i in range(45):
		await physics_frame
	_check(gunship.is_locked() and is_equal_approx(gunship.volley_left(), left_locked), "pausing during the lock keeps its time")
	_check(gunship.warning.is_showing() and _mesh_lanes(gunship.warning).size() == 5, "the lanes stay shown while paused")
	_check(get_nodes_in_group(Bolt.GROUP).is_empty(), "nothing fires while paused")
	paused = false
	await _until(2 * Engine.physics_ticks_per_second, func() -> bool: return not fired.is_empty())
	_check(fired.size() == 5, "the volley fires after the pause")
	if fired.size() == 5 and drawn_before.size() == 5:
		var lanes := _sorted_by_angle(drawn_before, to_ship)
		var bolts := _sorted_by_angle(fired, to_ship)
		var same := true
		for index in range(5):
			same = same and absf(lanes[index]["angle"] - bolts[index]["angle"]) < 0.005
		_check(same, "the volley after a pause flies the lanes that were shown")
	gunship.free()
	await _until_no_bolts()
	_reset_leader()


## Losing the target, dying, or being cancelled drops the lines and the shot; with a target again the
## gunship starts the whole telegraph over.
func _test_gunship_cancel() -> void:
	_reset_leader()
	_clear_enemies()
	await _until_no_bolts()
	var gunship := _add_enemy("gunship", Vector3(0, 0, -8))
	gunship.seed_random(6)
	var cancelled := [0]
	gunship.telegraph_cancelled.connect(func() -> void: cancelled[0] += 1)
	var rate := Engine.physics_ticks_per_second
	for phase_name: String in ["BRAKE", "LOCK"]:
		gunship.abilities.ability("primary").cooldown_left = 0.0
		gunship.set_volley_left(0.0)
		var wanted: int = Gunship.Phase[phase_name]
		var volleys_before: int = gunship.volleys
		await _until(rate, func() -> bool: return gunship.phase == wanted)
		_check(gunship.phase == wanted, "the gunship reaches the %s" % phase_name.to_lower())
		hull.remove_from_group(Hull.GROUP)  # no hostile ship is left to aim at
		for _i in range(3):
			await physics_frame
		_check(gunship.phase == Gunship.Phase.DRIFT and not gunship.warning.is_showing() \
			and gunship.warning.lanes.is_empty(), "losing the target in the %s cancels the telegraph and clears the lines" % phase_name.to_lower())
		for _i in range(rate):
			await physics_frame
		_check(get_nodes_in_group(Bolt.GROUP).is_empty() and gunship.volleys == volleys_before, "nothing fires without a target")
		hull.add_to_group(Hull.GROUP)
		var again := await _until(5, func() -> bool: return gunship.phase == Gunship.Phase.BRAKE)
		_check(again, "with a target again the telegraph starts over from the brake")
		var shot_seen := [false]
		var note_shot := func(_index: int) -> void: shot_seen[0] = true
		gunship.volley_fired.connect(note_shot, CONNECT_ONE_SHOT)
		await _until(2 * rate, func() -> bool: return shot_seen[0])
		_check(shot_seen[0], "and still fires after the full telegraph")
		await _until_no_bolts()
		_reset_leader()
		hull.add_to_group(Hull.GROUP)
	_check(cancelled[0] == 2, "each cancellation is announced once")

	# An explicit cancel (the end of a room) does the same.
	gunship.abilities.ability("primary").cooldown_left = 0.0
	gunship.set_volley_left(0.0)
	await _until(rate, func() -> bool: return gunship.is_locked())
	gunship.cancel_volley()
	_check(gunship.phase == Gunship.Phase.DRIFT and not gunship.warning.is_showing(), "cancel_volley drops a lock")
	gunship.free()

	# Death mid-lock: no lines, no volley.
	var doomed := _add_enemy("gunship", Vector3(0, 0, -8))
	var warning: MeshInstance3D = doomed.warning
	var doomed_shots := [0]
	doomed.volley_fired.connect(func(_index: int) -> void: doomed_shots[0] += 1)
	doomed.set_volley_left(0.0)
	await _until(rate, func() -> bool: return doomed.is_locked())
	Hull.of(doomed).take_damage(Damage.new(100000.0))
	for _i in range(5):
		await physics_frame
	_check(not is_instance_valid(warning) or not warning.is_showing(), "a destroyed gunship's lines are gone")
	for _i in range(2 * rate):
		await physics_frame
	_check(doomed_shots[0] == 0 and get_nodes_in_group(Bolt.GROUP).is_empty(), "a destroyed gunship never fires its locked volley")
	if is_instance_valid(doomed):
		doomed.free()
	await _until_no_bolts()
	_reset_leader()
	hull.add_to_group(Hull.GROUP)


## A dash through a gunship volley still dodges it; a still ship is hit.
func _test_gunship_dash() -> void:
	_reset_leader()
	_clear_enemies()
	await _until_no_bolts()
	var gunship := _add_enemy("gunship", Vector3(0, 0, -8))
	gunship.seed_random(8)
	var bolt_damage := float(gunship.abilities.ability("primary").params["damage"])
	var rate := Engine.physics_ticks_per_second
	gunship.set_volley_left(0.0)
	await _until(2 * rate, func() -> bool: return gunship.volleys == 1)
	await _until_no_bolts()
	_check(hull.hull <= hull.max_hull - bolt_damage + 0.001, "a still leader on the middle lane is hit by the volley")

	# The second volley would be turned by half a gap; make it the centred one again, so a bolt is
	# aimed straight at the leader.
	_reset_leader()
	gunship.volleys = 2
	gunship.abilities.ability("primary").cooldown_left = 0.0
	gunship.set_volley_left(0.0)
	await _until(2 * rate, func() -> bool: return gunship.volleys == 3)
	var middle: Node3D = null
	for bolt: Node3D in get_nodes_in_group(Bolt.GROUP):
		if middle == null or ship.global_position.distance_to(bolt.global_position) < ship.global_position.distance_to(middle.global_position):
			middle = bolt
	while is_instance_valid(middle) and middle.global_position.distance_to(ship.global_position) > 3.2:
		await physics_frame
	ship.move_input = Vector2(1, 0)
	ship.request_dash()
	await _until_no_bolts()
	ship.move_input = Vector2.ZERO
	_check(is_equal_approx(hull.hull, hull.max_hull), "a dash goes through a gunship volley untouched")
	gunship.free()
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
