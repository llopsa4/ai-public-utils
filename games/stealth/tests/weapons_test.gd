extends SceneTree
## First-half equipment (S8, DESIGN §6, §12): the kill record per side, the suppressed pistol,
## darts and their limit, the knife and the knockout takedown, stones and charges.

const Brain := preload("res://src/stealth/guard_brain.gd")
const Director := preload("res://src/stealth/stealth_director.gd")
const Guerrilla := preload("res://src/guards/guerrilla.gd")
const Equipment := preload("res://src/weapons/equipment.gd")
const WeaponsConfig := preload("res://src/weapons/weapons_config.gd")
const KillRecord := preload("res://src/story/kill_record.gd")
const Controls := preload("res://src/player/controls.gd")
const PLAYER_SCENE := preload("res://src/player/player.tscn")
const MAIN_SCENE := preload("res://src/main.tscn")
const FAR := Vector3(50.0, 0.0, 50.0)

var _failures: Array[String] = []
var _world: Node3D
var _director: Node3D
var _khai: CharacterBody3D
var _equipment: Node3D
var _record: Node
var _guards: Array[Node] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_data()
	_test_kill_record()
	await _build_world()
	await _test_pistol()
	await _test_darts()
	await _test_knife_and_takedown()
	await _test_stones()
	await _test_charges()
	await _test_sides()
	await _test_aim_facing()
	_world.queue_free()
	await _frames(2)
	await _test_greybox()

	if _failures.is_empty():
		print("Red Earth weapons test passed.")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


# --- Data and the kill record --------------------------------------------------------

func _test_data() -> void:
	Controls.register_defaults()
	var order: Array = WeaponsConfig.data()["order"]
	for item: String in ["pistol", "dart_pistol", "knife", "stones", "charges"]:
		_check(order.has(item), "The equipment has no %s." % item)
	_check(int(WeaponsConfig.item("dart_pistol")["ammo"]) > 0, "Darts are not limited.")
	_check(not bool(WeaponsConfig.item("dart_pistol")["lethal"]), "The dart pistol is lethal.")
	_check(bool(WeaponsConfig.item("pistol")["lethal"]), "The pistol is not lethal.")
	for action: String in ["aim", "fire", "interact", "equip_next", "equip_previous", "flashlight"]:
		_check(InputMap.has_action(action), "Action %s is not registered." % action)
	_check(Controls.binding_of("aim") == {"mouse": MOUSE_BUTTON_RIGHT}, "Right mouse does not aim.")
	_check(Controls.binding_of("fire") == {"mouse": MOUSE_BUTTON_LEFT}, "Left click does not fire.")
	var bodies := WeaponsConfig.section("bodies")
	_check(float(bodies["wake_min"]) >= 60.0 and float(bodies["wake_max"]) <= 90.0,
		"Knocked-out guards do not wake in 60-90 seconds.")


func _test_kill_record() -> void:
	var record := KillRecord.new()
	record.record_kill("vc")
	record.record_kill("vc")
	record.record_kill("us")
	record.record_knockout("vc")
	_check(record.kills_of("vc") == 2 and record.kills_of("us") == 1, "The kill record miscounts sides.")
	_check(record.total_kills() == 3, "The total is %d, not 3." % record.total_kills())
	var saved := record.snapshot()
	record.record_kill("us")
	record.restore(saved)
	_check(record.kills_of("us") == 1 and record.total_kills() == 3, "Restoring a snapshot does not roll back.")
	_check(int(record.knockouts["vc"]) == 1, "Restoring loses the knockouts.")
	record.free()


# --- A physics world -----------------------------------------------------------------

func _build_world() -> void:
	_world = Node3D.new()
	root.add_child(_world)
	var floor_body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(120.0, 0.5, 120.0)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	floor_body.add_child(collision)
	floor_body.position.y = -0.25
	_world.add_child(floor_body)
	_record = KillRecord.new()
	_world.add_child(_record)
	_director = Director.new()
	_director.footsteps_enabled = false
	_director.draw_rings = false
	_world.add_child(_director)
	_khai = PLAYER_SCENE.instantiate()
	_world.add_child(_khai)
	_equipment = Equipment.new()
	_khai.add_child(_equipment)
	_director.target = _khai
	_place_khai(FAR)
	await _frames(3)


func _test_pistol() -> void:
	var guard := await _fresh(Vector3(0.0, 0.0, -6.0), 0.0)
	_place_khai(Vector3.ZERO)
	_equipment.select("pistol")
	var before := int(_equipment.ammo["pistol"])
	_check(_equipment.use_at(guard.global_position + Vector3.UP), "The pistol does not fire.")
	_check(guard.condition == "dead", "A pistol shot does not kill the guard.")
	_check(_record.kills_of("vc") == 1, "A pistol kill is not counted: %d." % _record.kills_of("vc"))
	_check(int(_equipment.ammo["pistol"]) == before - 1, "Firing does not use a round.")
	_check(not _equipment.use_at(guard.global_position), "The pistol fires again before its interval.")
	_check(_director.phase == "", "A dead guard still sets the phase.")
	await _wait(1.0)
	# The suppressed shot is still heard close by.
	var listener := await _fresh(Vector3(2.0, 0.0, 0.0), -90.0)
	_place_khai(Vector3.ZERO)
	_check(_equipment.use_at(Vector3(0.0, 0.0, -10.0)), "The pistol does not fire.")
	await _frames(2)
	_check(listener.call("state") == Brain.SUSPICIOUS, "A guard 2 m away does not hear the shot.")
	_check(_record.kills_of("vc") == 1, "A miss changes the kill record.")


func _test_darts() -> void:
	var kills: int = _record.total_kills()
	var guard := await _fresh(Vector3(0.0, 0.0, -6.0), 0.0)
	_place_khai(Vector3.ZERO)
	_equipment.select("dart_pistol")
	_equipment._cooldown = 0.0
	_check(_equipment.use_at(guard.global_position + Vector3.UP), "The dart pistol does not fire.")
	await _frames(2)
	_check(guard.condition == "active" and guard.call("state") == Brain.SUSPICIOUS,
		"A darted guard does not first turn suspicious: %s, %s." % [guard.condition, guard.call("state")])
	await _wait(float(WeaponsConfig.section("bodies")["dart_delay"]) + 0.3)
	_check(guard.condition == "knocked_out", "The dart does not put the guard to sleep.")
	_check(_record.total_kills() == kills, "A dart counts as a kill.")
	_check(int(_record.knockouts["vc"]) >= 1, "A dart knockout is not recorded.")
	guard.down_time_left = 5.0
	_equipment._cooldown = 0.0
	_equipment.use_at(guard.global_position + Vector3.UP * 0.3)
	_check(guard.down_time_left >= float(WeaponsConfig.section("bodies")["wake_min"]),
		"A second dart does not reset the sleep timer: %.1f s." % guard.down_time_left)
	_equipment.ammo["dart_pistol"] = 0
	_equipment._cooldown = 0.0
	_check(not _equipment.use_at(guard.global_position), "The dart pistol fires with no darts.")


func _test_knife_and_takedown() -> void:
	_equipment.select("knife")
	var kills: int = _record.kills_of("vc")
	var guard := await _fresh(Vector3(0.0, 0.0, -1.0), 0.0)
	_place_khai(Vector3.ZERO)
	await _frames(2)
	_check(_equipment.interaction() == "takedown", "No takedown prompt behind a guard: %s." % _equipment.interaction())
	_check(_equipment.use_at(Vector3.ZERO), "The knife does not strike from behind.")
	_check(guard.condition == "dead", "The knife does not kill.")
	_check(_record.kills_of("vc") == kills + 1, "A knife kill is not counted.")
	await _wait(float(WeaponsConfig.section("takedown")["lock_time"]) + 0.1)
	_check(not _khai.locked, "Khai stays locked after the takedown.")

	guard = await _fresh(Vector3(0.0, 0.0, -1.0), 180.0)
	_place_khai(Vector3.ZERO)
	await _frames(2)
	_check(_equipment.interaction() == "", "A takedown is offered from in front of the guard.")
	guard = await _fresh(Vector3(0.0, 0.0, -1.0), 0.0)
	_place_khai(Vector3.ZERO)
	await _frames(2)
	_check(_equipment.interact() == "takedown", "The interaction does not take the guard down.")
	_check(guard.condition == "knocked_out", "The interaction takedown is not a knockout.")
	_check(_record.kills_of("vc") == kills + 1, "A knockout takedown counts as a kill.")
	await _wait(float(WeaponsConfig.section("takedown")["lock_time"]) + 0.1)
	_check(_equipment.use_at(Vector3.ZERO), "The knife does not finish a knocked-out guard.")
	_check(guard.condition == "dead" and _record.kills_of("vc") == kills + 2,
		"Killing a knocked-out guard is not counted.")
	await _wait(float(WeaponsConfig.section("takedown")["lock_time"]) + 0.1)

	var alert := await _fresh(Vector3(0.0, 0.0, -1.0), 0.0)
	alert.brain.raise_alert(Vector3(0.0, 0.0, -10.0))
	_place_khai(Vector3.ZERO)
	await _frames(1)
	_check(_equipment.interaction() == "", "A guard on alert can be taken down.")


func _test_stones() -> void:
	_equipment.select("stones")
	var guard := await _fresh(Vector3.ZERO, 0.0)
	# Off to the side, so the guard checking the stone does not see Khai on the way.
	_place_khai(Vector3(10.0, 0.0, 8.0))
	var landing := Vector3(0.0, 0.0, 4.0)
	_check(_equipment.use_at(landing), "The stone is not thrown.")
	_check(guard.call("state") == Brain.PATROL, "The guard reacts before the stone lands.")
	await _wait(float(WeaponsConfig.item("stones")["flight_time"]) + 0.1)
	_check(guard.call("state") == Brain.SUSPICIOUS, "A stone landing near a guard does not make him suspicious.")
	_check(guard.brain.focus.distance_to(landing) < 0.5, "The guard does not check where the stone landed.")
	var reached := false
	for step in 240:
		await physics_frame
		if guard.global_position.distance_to(landing) < 1.5:
			reached = true
			break
	_check(reached, "The guard does not walk to the stone: at %s, %s." % [guard.global_position, guard.call("state")])
	var limit := float(WeaponsConfig.item("stones")["max_distance"])
	var far: Vector3 = _equipment.stone_landing(_khai.global_position + Vector3(0.0, 0.0, -limit * 3.0))
	_check(absf(far.distance_to(_khai.global_position) - limit) < 0.1, "A throw goes past the maximum distance.")
	_check(int(_equipment.ammo["stones"]) < 0, "Stones run out.")


func _test_charges() -> void:
	_equipment.select("charges")
	_equipment._cooldown = 0.0
	var kills: int = _record.kills_of("vc")
	var near := await _fresh(Vector3(0.0, 0.0, -2.0), 0.0)
	var distant := await _fresh(Vector3(30.0, 0.0, 0.0), 0.0, false)
	_place_khai(Vector3.ZERO)
	var before := int(_equipment.ammo["charges"])
	_check(_equipment.use_at(Vector3.ZERO), "The charge is not planted.")
	_check(int(_equipment.ammo["charges"]) == before - 1, "Planting does not use a charge.")
	var charges := get_nodes_in_group("charges")
	_check(charges.size() == 1, "%d charges are planted, not 1." % charges.size())
	if charges.size() != 1:
		return
	var charge: Node = charges[0]
	_check(near.condition == "active", "The charge blows before its fuse.")
	charge.call("detonate")
	_check(near.condition == "dead", "The blast does not kill a guard beside it.")
	_check(distant.condition == "active", "The blast kills a guard 30 m away.")
	_check(_record.kills_of("vc") == kills + 1, "A blast kill is not counted.")
	await _frames(2)
	_check(distant.call("state") == Brain.SUSPICIOUS, "A distant guard does not hear the blast.")


func _test_sides() -> void:
	var guard := await _fresh(Vector3(0.0, 0.0, -1.0), 0.0)
	guard.side = "us"
	var us: int = _record.kills_of("us")
	var vc: int = _record.kills_of("vc")
	guard.kill()
	_check(_record.kills_of("us") == us + 1 and _record.kills_of("vc") == vc,
		"A US kill is not counted on the US side.")


func _test_aim_facing() -> void:
	_clear_guards()
	_place_khai(Vector3.ZERO)
	_equipment.set_physics_process(false)
	_khai.aim_override = true
	_khai.aim_override_yaw = PI * 0.5
	await _frames(40)
	_check(absf(angle_difference(_khai.facing_yaw, PI * 0.5)) < 0.05, "Khai does not face the aim point.")
	_khai.aim_override = false
	_equipment.set_physics_process(true)


# --- The greybox ---------------------------------------------------------------------

func _test_greybox() -> void:
	var main := MAIN_SCENE.instantiate()
	root.add_child(main)
	await _frames(5)
	var world: SubViewport = main.get_node("PixelDisplay/World")
	_check(world.get_node_or_null("Greybox/Khai/Equipment") != null, "Khai has no equipment in the greybox.")
	_check(world.get_node_or_null("Greybox/Bodies") != null, "The greybox has no body watch.")
	_check(get_first_node_in_group("kill_record") != null, "The greybox has no kill record.")
	_check(get_nodes_in_group("hiding_spots").size() >= 1, "The greybox marks no hiding spot.")
	var panel: Node = main.get_node_or_null("EquipmentPanel")
	_check(panel != null and panel.get("item_label").text.begins_with("PISTOL"),
		"The equipment panel does not show the pistol.")
	main.queue_free()
	await _frames(2)


# --- Helpers -------------------------------------------------------------------------

func _fresh(at: Vector3, yaw_degrees: float, clear: bool = true) -> Node:
	if clear:
		_clear_guards()
	_place_khai(FAR)
	var guard: Node = Guerrilla.new()
	guard.post_yaw_degrees = yaw_degrees
	guard.position = at
	_world.add_child(guard)
	_guards.append(guard)
	await _frames(3)
	return guard


func _clear_guards() -> void:
	for guard in _guards:
		if is_instance_valid(guard):
			guard.queue_free()
	_guards.clear()
	for node in get_nodes_in_group("charges"):
		node.queue_free()


func _place_khai(at: Vector3) -> void:
	_khai.global_position = at
	_khai.velocity = Vector3.ZERO


func _wait(seconds: float) -> void:
	await _frames(ceili(seconds * Engine.physics_ticks_per_second))


func _frames(count: int) -> void:
	for step in count:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
