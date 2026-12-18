extends SceneTree
## D4: the charge bar, the ability system, the missile, hulls and the HUD bar. Headless.
## Run with a window and an absolute directory after `--` to also save a 1920×1080 HUD capture.

const ChargeBar := preload("res://src/combat/charge_bar.gd")
const ShipAbilities := preload("res://src/combat/ship_abilities.gd")
const Hull := preload("res://src/combat/hull.gd")
const Damage := preload("res://src/combat/damage.gd")
const Missile := preload("res://src/combat/missile.gd")

var room: Node3D
var ship: CharacterBody3D
var abilities: Node
var hull: Node
var params: Dictionary
var failures := 0
var used_count := 0
var blocked_reasons: Array[String] = []
var last_damage: RefCounted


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
	abilities = ship.get_node("Abilities")
	hull = ship.get_node("Hull")
	ship.get_node("Pilot").process_mode = Node.PROCESS_MODE_DISABLED
	params = abilities.ability("primary").params
	abilities.used.connect(func(_ability: RefCounted, _slot: String) -> void: used_count += 1)
	abilities.blocked.connect(func(_slot: String, reason: String) -> void: blocked_reasons.append(reason))

	_test_charge_bar()
	_test_loadout()
	_test_role_modules()
	# Clear the room: enemy fighters off, rocks not solid, so only the test's own targets count.
	room.get_node("Enemies").free()
	_set_rocks_solid(false)
	await _test_firing()
	await _test_refill()
	await _test_hit_and_splash()
	await _test_homing()
	await _test_rock_blocks()
	await _test_destroy_dummy()
	await _test_hud()
	await _test_leader_hull()
	_finish()


# --- charge bar ----------------------------------------------------------------------------------

func _test_charge_bar() -> void:
	var bar := ChargeBar.new({"segments": 3, "seconds_per_segment": 1.5})
	_check(bar.full_segments() == 3, "a new bar starts full")
	_check(bar.spend(1) and bar.full_segments() == 2, "spending takes one segment")
	_check(bar.spend(2) and bar.full_segments() == 0, "spending can empty the bar")
	_check(not bar.can_spend(1) and not bar.spend(1), "an empty bar refuses a spend")
	bar.tick(1.4)
	_check(bar.full_segments() == 0 and bar.segment_fill(0) > 0.9, "a segment fills gradually")
	bar.tick(0.11)
	_check(bar.full_segments() == 1, "a segment is ready after seconds_per_segment")
	bar.set_charge(1.5)
	_check(bar.spend(1) and is_equal_approx(bar.charge, 0.5), "a half-filled segment keeps its progress after a spend")
	bar.tick(100.0)
	_check(is_equal_approx(bar.charge, 3.0), "refill stops at the top")
	var delayed := ChargeBar.new({"segments": 2, "seconds_per_segment": 1.0, "refill_delay": 0.5})
	delayed.spend(1)
	delayed.tick(0.5)
	_check(is_equal_approx(delayed.charge, 1.0), "refill waits for the delay after a spend")
	delayed.tick(0.25)
	_check(is_equal_approx(delayed.charge, 1.25), "refill resumes after the delay")


func _test_loadout() -> void:
	var table := ShipAbilities.load_table()
	var leader: Dictionary = table["loadouts"]["leader"]
	_check(abilities.bar != null and abilities.bar.segments == 3, "the leader has a 3-segment bar")
	_check(abilities.active_role.id == "striker", "the leader starts as Striker")
	_check(abilities.ability("primary").effect == "missile" and abilities.ability("primary").cost == 1,
		"the leader's primary is the missile at one segment")
	_check(hull.team == leader["team"] and is_equal_approx(hull.max_hull, leader["hull"]),
		"the loadout sets the leader's hull and team")


## Paradigm shifts and enemy use go through the same node: two roles switch, and a bar-less
## loadout fires on its cooldown alone.
func _test_role_modules() -> void:
	var table := ShipAbilities.load_table()
	table["roles"]["test_role"] = {"name": "Test", "primary": "missile"}
	var body := Node3D.new()
	var test_abilities: Node = ShipAbilities.new()
	test_abilities.name = "Abilities"
	body.add_child(test_abilities)
	room.add_child(body)
	test_abilities.configure({"roles": ["striker", "test_role"]}, table)
	var changed: Array[String] = []
	test_abilities.role_changed.connect(func(role_id: String) -> void: changed.append(role_id))
	var striker_primary: RefCounted = test_abilities.ability("primary")
	_check(test_abilities.set_role("test_role") and changed == ["test_role"], "set_role switches the active role")
	_check(test_abilities.ability("primary") != striker_primary, "each role module has its own abilities")
	_check(not test_abilities.set_role("missing"), "set_role refuses a role the ship lacks")
	_check(test_abilities.bar == null and test_abilities.request("primary"),
		"a loadout without a bar fires for free")
	_check(not test_abilities.request("primary"), "it still waits for the cooldown")
	body.free()
	for missile: Node in get_nodes_in_group(Missile.GROUP):
		missile.free()


# --- firing --------------------------------------------------------------------------------------

func _test_firing() -> void:
	_reset_ship(Vector3.ZERO)
	abilities.bar.set_charge(3.0)
	used_count = 0
	blocked_reasons.clear()
	_check(abilities.request("primary", _ahead(6.0)), "left click fires with a full bar")
	_check(abilities.bar.full_segments() == 2, "firing spends one segment")
	_check(get_nodes_in_group(Missile.GROUP).size() == 1, "firing launches a missile")
	var missile_ability: RefCounted = abilities.ability("primary")
	var buffer: float = ShipAbilities.load_table()["input_buffer"]
	_check(not abilities.request("primary", _ahead(6.0)), "a second shot waits for the cooldown")
	await _seconds(float(missile_ability.cooldown) + 0.05)
	_check(used_count == 1, "a press well before the cooldown ends is dropped")
	abilities.request("primary", _ahead(6.0))
	while missile_ability.cooldown_left > buffer * 0.5:
		await physics_frame
	_check(not abilities.request("primary", _ahead(6.0)), "a press just before the cooldown ends waits")
	await _seconds(buffer)
	_check(used_count == 3 and abilities.bar.full_segments() == 0,
		"a press within the input buffer fires when the cooldown ends")
	await _wait_ready()
	abilities.bar.set_charge(0.0)
	_check(not abilities.request("primary", _ahead(6.0)), "an empty bar blocks firing")
	_check(blocked_reasons == ["empty"], "the block is reported as empty")
	await _seconds(0.3)
	_check(used_count == 3, "the blocked shot never fires later")
	await _until_no_missiles()


func _test_refill() -> void:
	var per_segment: float = abilities.bar.seconds_per_segment
	abilities.bar.set_charge(0.0)
	await _seconds(per_segment - 0.1)
	_check(abilities.bar.full_segments() == 0, "no segment is ready before its refill time")
	await _seconds(0.2)
	_check(abilities.bar.full_segments() == 1, "one segment refills in seconds_per_segment")
	await _seconds(per_segment * 3.0)
	_check(abilities.bar.full_segments() == 3 and is_equal_approx(abilities.bar.charge, 3.0),
		"the bar refills to full and stops")


# --- missile -------------------------------------------------------------------------------------

func _test_hit_and_splash() -> void:
	_reset_ship(Vector3.ZERO)
	var direct := _dummy(Vector3(0, 0, -6))
	var near := _dummy(Vector3(1.4, 0, -6.6))
	var far := _dummy(Vector3(-4.5, 0, -6))
	var direct_hull := Hull.of(direct)
	direct_hull.damaged.connect(func(damage: RefCounted, _left: float) -> void: last_damage = damage)
	abilities.bar.set_charge(3.0)
	abilities.request("primary", direct.global_position)
	await _until_no_missiles()
	_check(is_equal_approx(direct_hull.hull, 100.0 - float(params["hit_damage"])),
		"a direct hit deals hit_damage, without splash on top")
	_check(is_equal_approx(Hull.of(near).hull, 100.0 - float(params["splash_damage"])),
		"a ship inside the blast takes splash_damage")
	_check(is_equal_approx(Hull.of(far).hull, 100.0), "a ship outside the blast is untouched")
	_check(is_equal_approx(hull.hull, hull.max_hull), "the missile never hurts its own ship")
	_check(last_damage != null and last_damage.role == "striker" and last_damage.source == ship,
		"damage records its source and role, for Stagger later")
	for dummy in [direct, near, far]:
		dummy.free()


func _test_homing() -> void:
	_reset_ship(Vector3.ZERO)
	var target := _dummy(Vector3(2.5, 0, -7.5))
	abilities.bar.set_charge(3.0)
	abilities.request("primary", _ahead(7.0))  # aimed straight ahead, beside the target
	await _until_no_missiles()
	_check(Hull.of(target).hull <= 100.0 - float(params["hit_damage"]) + 0.01,
		"homing curves the missile into a target beside the aim line")

	Hull.of(target).setup(100.0, "hostile")
	var saved_turn = params["homing_turn_degrees"]
	params["homing_turn_degrees"] = 0.0
	abilities.request("primary", _ahead(7.0))
	await _until_no_missiles()
	params["homing_turn_degrees"] = saved_turn
	_check(is_equal_approx(Hull.of(target).hull, 100.0), "with homing off, the same shot flies past")
	target.free()


func _test_rock_blocks() -> void:
	_set_rocks_solid(true)
	var rock: Node3D = room.get_node("Cover/EastCover")
	var rock_ground := Vector3(rock.global_position.x, 0, rock.global_position.z)
	var direction := Vector3(rock.global_basis.x.x, 0, rock.global_basis.x.z).normalized()
	_reset_ship(rock_ground - direction * 5.0)
	var hidden := _dummy(rock_ground + direction * (2.0 + float(params["splash_radius"])))
	abilities.bar.set_charge(3.0)
	abilities.request("primary", hidden.global_position)
	await _until_no_missiles()
	_check(is_equal_approx(Hull.of(hidden).hull, 100.0), "a rock stops the missile and shields what is behind it")
	hidden.free()
	_set_rocks_solid(false)


func _test_destroy_dummy() -> void:
	_reset_ship(Vector3.ZERO)
	var weak := _dummy(Vector3(0, 0, -6), float(params["hit_damage"]) - 1.0)
	var destroyed: Array[bool] = []
	Hull.of(weak).destroyed.connect(func(_damage: RefCounted) -> void: destroyed.append(true))
	abilities.bar.set_charge(3.0)
	abilities.request("primary", weak.global_position)
	await _until_no_missiles()
	await physics_frame
	_check(destroyed == [true], "a hull reaching zero reports destruction")
	_check(not is_instance_valid(weak), "a destroyed ship is removed")


# --- HUD -----------------------------------------------------------------------------------------

func _test_hud() -> void:
	var hud: Control = current_scene.get_node("CombatHud")
	_check(hud.segment_count() == 3, "the HUD shows three segments")
	abilities.bar.set_charge(1.5)
	_check(is_equal_approx(hud.segment_fill(0), 1.0) and is_equal_approx(hud.segment_fill(1), 0.5) \
		and is_equal_approx(hud.segment_fill(2), 0.0), "the HUD follows the bar's fill")
	var at_1080 := Vector2(1920, 1080)
	var first: Rect2 = hud.segment_rect(0, at_1080)
	var last: Rect2 = hud.segment_rect(2, at_1080)
	_check(first.size.x >= 100.0 and first.size.y >= 18.0, "segments are at least 100×18 px at 1080p")
	_check(first.position.x > 0 and last.end.x < 1920 and last.end.y < 1080 \
		and absf((first.position.x + last.end.x) / 2.0 - 960.0) < 1.0, "the bar sits centered on screen")
	_check(hud.hull_rect(at_1080).end.y < first.position.y, "the hull bar sits above the segments")
	abilities.bar.set_charge(0.4)
	abilities.request("primary")
	_check(hud.is_flashing(), "the HUD flashes when a shot is refused")

	if DisplayServer.get_name() == "headless":
		return
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 1 or DirAccess.make_dir_recursive_absolute(arguments[0]) != OK:
		_fail("Pass a writable absolute capture directory after --.")
		return
	root.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
	ship.process_mode = Node.PROCESS_MODE_DISABLED
	hull.setup(100.0, "squad")
	hull.hull = 70.0
	abilities.bar.set_charge(1.6)
	for frame in range(20):
		await RenderingServer.frame_post_draw
	while hud.is_flashing():
		await RenderingServer.frame_post_draw
	var path: String = arguments[0].path_join("hud-%dx%d.png" % [root.size.x, root.size.y])
	_check(root.get_texture().get_image().save_png(path) == OK, "saved " + path)
	ship.process_mode = Node.PROCESS_MODE_INHERIT


# --- hull ----------------------------------------------------------------------------------------

func _test_leader_hull() -> void:
	_reset_ship(Vector3(2.5, 0, 2.5))
	hull.setup(100.0, "squad")
	ship.request_dash()
	await physics_frame
	await physics_frame  # after a capture the test resumes at frame end, not before physics
	_check(ship.is_invulnerable() and hull.take_damage(Damage.new(30.0)) == 0.0 \
		and is_equal_approx(hull.hull, 100.0), "the dash's invulnerability blocks damage")
	while ship.is_invulnerable():
		await physics_frame
	_check(hull.take_damage(Damage.new(30.0)) == 30.0 and is_equal_approx(hull.hull, 70.0),
		"the leader takes damage outside the dash")
	hull.take_damage(Damage.new(1000.0))
	await physics_frame
	_check(not is_instance_valid(ship), "the leader is destroyed at zero hull")


# --- helpers -------------------------------------------------------------------------------------

## A hostile stand-in ship: a solid cylinder at hover height with a Hull.
func _dummy(ground: Vector3, max_hull := 100.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.6
	cylinder.height = 0.6
	shape.shape = cylinder
	body.add_child(shape)
	var dummy_hull: Node = Hull.new()
	dummy_hull.name = Hull.NODE_NAME
	dummy_hull.max_hull = max_hull
	dummy_hull.team = "hostile"
	body.add_child(dummy_hull)
	room.add_child(body)
	body.global_position = Vector3(ground.x, ship.settings["hover_height"], ground.z)
	return body


func _ahead(distance: float) -> Vector3:
	return ship.global_position + Vector3(0, 0, -distance)


func _reset_ship(ground: Vector3) -> void:
	ship.global_position = Vector3(ground.x, ship.settings["hover_height"], ground.z)
	ship.velocity = Vector3.ZERO
	ship.move_input = Vector2.ZERO
	ship.rotation = Vector3.ZERO


func _set_rocks_solid(solid: bool) -> void:
	for rock: StaticBody3D in room.get_node("Cover").get_children():
		rock.collision_layer = 1 if solid else 0


## Waits out the missile's cooldown, so the next request fires at once instead of being buffered.
func _wait_ready() -> void:
	while not abilities.ability("primary").is_ready():
		await physics_frame


## Waits until every missile has exploded and the launcher can fire again.
func _until_no_missiles() -> void:
	var frames := 0
	while not get_nodes_in_group(Missile.GROUP).is_empty():
		frames += 1
		if frames > Engine.physics_ticks_per_second * 3:
			_fail("A missile was still flying after 3 seconds.")
			return
		await physics_frame
	await _wait_ready()


func _seconds(seconds: float) -> void:
	for frame in range(ceili(seconds * Engine.physics_ticks_per_second)):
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
		print("Downlink combat test passed.")
		quit()
	else:
		push_error("Downlink combat test: %d failure(s)." % failures)
		quit(1)
