extends SceneTree
## D4: the charge bar, the ability system, the missile, hulls and the HUD bar. Headless.
## Run with a window and an absolute directory after `--` to also save a 1920×1080 HUD capture.

const Cursor := preload("res://src/input/cursor.gd")
const CombatHud := preload("res://src/hud/combat_hud.gd")
const Console := preload("res://art/ui/console.gd")
const WindowCapture := preload("res://tests/window_capture.gd")

const ChargeBar := preload("res://src/combat/charge_bar.gd")
const ShipAbilities := preload("res://src/combat/ship_abilities.gd")
const Hull := preload("res://src/combat/hull.gd")
const Damage := preload("res://src/combat/damage.gd")
const Missile := preload("res://src/combat/missile.gd")
const Round := preload("res://src/combat/autocannon_round.gd")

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
	await _test_autocannon()
	await _test_hud()
	await _test_damage_stages()
	_test_fighter_stages()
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


# --- autocannon and weapon swap (D29) --------------------------------------------------------------

func _test_autocannon() -> void:
	_reset_ship(Vector3.ZERO)
	var hud: Control = current_scene.get_node("CombatHud")
	_check(hud.active_weapon() == "MISSILE" and hud.weapon_marks().size() == 1,
		"with one weapon the HUD marks the missile")
	_check(not abilities.shift(1), "a single weapon cannot swap")
	var swaps: Array[String] = []
	abilities.swap_started.connect(func(role_id: String) -> void: swaps.append(role_id))
	_check(abilities.add_role("ravager") and abilities.active_role.id == "striker"
		and not abilities.add_role("ravager"), "the leader gains the Ravager role once and keeps the missile active")
	var marks: Array[Dictionary] = hud.weapon_marks()
	_check(marks.size() == 2 and marks[0]["name"] == "MISSILE" and marks[0]["active"]
		and marks[1]["name"] == "AUTOCANNON" and not marks[1]["active"],
		"the HUD lists both weapons and marks the missile active")

	# The swap takes swap_seconds, and nothing fires meanwhile.
	var swap: float = abilities.swap_seconds
	_check(is_equal_approx(swap, 0.3), "a weapon swap takes 0.3 s")
	abilities.bar.set_charge(3.0)
	await _wait_ready()
	_check(abilities.shift(1) and abilities.is_swapping() and swaps == ["ravager"], "a swap toward the autocannon starts")
	_check(not abilities.shift(1), "a second swap waits for the first")
	marks = hud.weapon_marks()
	_check(hud.active_weapon() == "" and marks[1]["incoming"] and not hud.primary_ready(),
		"during the swap the HUD marks the incoming autocannon")
	blocked_reasons.clear()
	_check(not abilities.request("primary", _ahead(6.0)) and blocked_reasons == ["swapping"],
		"nothing fires during the swap")
	await _seconds(swap - 0.05)
	_check(abilities.active_role.id == "striker", "the missile stays active until the swap ends")
	await _seconds(0.07)
	_check(abilities.active_role.id == "ravager" and not abilities.is_swapping(), "the autocannon is active after the swap")
	_check(hud.active_weapon() == "AUTOCANNON" and hud.primary_ready(), "the HUD marks the autocannon active")
	var cannon: RefCounted = abilities.ability("primary")
	_check(cannon.effect == "autocannon" and cannon.hold, "the Ravager's primary is the held autocannon")

	# Fire rate and drain: about 8 rounds a second, one segment per about 1.2 s, no refill while firing.
	used_count = 0
	abilities.bar.set_charge(3.0)
	await _hold_fire(1.2)
	var rate := used_count / 1.2
	_check(rate >= 7.0 and rate <= 8.5, "the autocannon fires about 8 rounds a second (%.1f)" % rate)
	var drained: float = 3.0 - abilities.bar.charge
	_check(absf(drained - 1.0) <= 0.12, "1.2 s of fire drains about one segment (%.2f)" % drained)
	_check(is_equal_approx(drained, used_count * cannon.drain), "the bar does not refill during sustained fire")
	await _until_no_rounds()

	# An empty bar stops it, and it needs a full segment to fire again.
	abilities.bar.set_charge(0.15)
	used_count = 0
	blocked_reasons.clear()
	await _hold_fire(0.5)
	_check(used_count == 1 and blocked_reasons.has("empty"), "an empty bar stops the autocannon")
	abilities.bar.set_charge(0.9)
	_check(not abilities.can_afford("primary") and not abilities.request("primary"),
		"after running dry it waits for a full segment")
	abilities.bar.set_charge(1.0)
	await _wait_ready()
	_check(abilities.request("primary", _ahead(6.0)), "a full segment lets it fire again")
	await _until_no_rounds()

	# Rounds fly straight, deal their damage and stop at the first hull.
	var round_params: Dictionary = cannon.params
	var front := _dummy(Vector3(0, 0, -6))
	var beside := _dummy(Vector3(2.5, 0, -7.5))
	var behind := _dummy(Vector3(0, 0, -9))
	last_damage = null
	Hull.of(front).damaged.connect(func(damage: RefCounted, _left: float) -> void: last_damage = damage)
	abilities.bar.set_charge(3.0)
	abilities.request("primary", front.global_position)
	await _until_no_rounds()
	_check(is_equal_approx(Hull.of(front).hull, 100.0 - float(round_params["damage"])), "a round deals its damage")
	_check(is_equal_approx(Hull.of(behind).hull, 100.0), "a round stops at the first hull")
	_check(is_equal_approx(Hull.of(beside).hull, 100.0), "rounds fly straight, without homing")
	_check(last_damage != null and last_damage.role == "ravager" and last_damage.kind == "autocannon_hit",
		"round damage records the Ravager role")
	for dummy in [front, beside, behind]:
		dummy.free()

	# Rocks block rounds.
	_set_rocks_solid(true)
	var rock: Node3D = room.get_node("Cover/EastCover")
	var rock_ground := Vector3(rock.global_position.x, 0, rock.global_position.z)
	var direction := Vector3(rock.global_basis.x.x, 0, rock.global_basis.x.z).normalized()
	_reset_ship(rock_ground - direction * 5.0)
	var hidden := _dummy(rock_ground + direction * 4.0)
	abilities.bar.set_charge(3.0)
	used_count = 0
	await _hold_fire(0.5, hidden.global_position)
	await _until_no_rounds()
	_check(used_count >= 3 and is_equal_approx(Hull.of(hidden).hull, 100.0), "a rock stops autocannon rounds")
	hidden.free()
	_set_rocks_solid(false)
	_reset_ship(Vector3.ZERO)

	# Through the player's controls: Tab and the wheel swap, and holding left click keeps firing.
	var pilot: Node = ship.get_node("Pilot")
	pilot.process_mode = Node.PROCESS_MODE_INHERIT
	await _push_key(KEY_TAB)
	_check(abilities.is_swapping() and abilities.swap_target().id == "striker", "Tab swaps back to the missile")
	await _seconds(swap)
	await _push_wheel(MOUSE_BUTTON_WHEEL_UP)
	_check(abilities.is_swapping() and abilities.swap_target().id == "ravager", "the scroll wheel swaps too")
	await _seconds(swap + 0.05)
	used_count = 0
	abilities.bar.set_charge(3.0)
	Input.action_press("fire_primary")
	await _seconds(0.5)
	Input.action_release("fire_primary")
	_check(used_count >= 3, "holding left click keeps the autocannon firing (%d rounds)" % used_count)
	pilot.process_mode = Node.PROCESS_MODE_DISABLED
	await _until_no_rounds()
	abilities.set_role("striker")
	abilities.bar.set_charge(3.0)


# --- HUD -----------------------------------------------------------------------------------------

func _test_hud() -> void:
	var hud: Control = current_scene.get_node("CombatHud")
	_check(hud.segment_count() == 3, "the HUD shows three segments")
	abilities.bar.set_charge(1.5)
	_check(is_equal_approx(hud.segment_fill(0), 1.0) and is_equal_approx(hud.segment_fill(1), 0.5) \
		and is_equal_approx(hud.segment_fill(2), 0.0), "the HUD follows the bar's fill")
	_check(hud.segment_state(0) == CombatHud.ChargeState.READY
		and hud.segment_state(1) == CombatHud.ChargeState.RECHARGING
		and hud.segment_state(2) == CombatHud.ChargeState.EMPTY, "the HUD distinguishes all three charge states")
	var original_heading: float = ship.rotation.y
	ship.rotation.y = -PI / 2.0
	_check(hud.heading_degrees() == 90, "eastward nose reads 090 degrees")
	ship.rotation.y = original_heading
	_check(hud.dash_status() == "READY", "the dash instrument starts ready")
	var at_1080 := Vector2(1920, 1080)
	var first: Rect2 = hud.segment_rect(0, at_1080)
	var last: Rect2 = hud.segment_rect(2, at_1080)
	var hull_track: Rect2 = hud.hull_rect(at_1080)
	_check(first.size.x >= 100.0 and first.size.y >= 18.0, "segments are at least 100×18 px at 1080p")
	_check(first.position.x > 0 and hull_track.end.x < 1920 and last.end.y < 1080,
		"the combat console fits on screen")
	_check(hull_track.position.x > last.end.x and hull_track.intersects(Rect2(last.position,
		Vector2(hull_track.end.x - last.position.x, last.size.y))) and hull_track.size.y >= 18.0,
		"the thick hull strip sits alongside the charge cells")
	_check(hud.primary_ready(), "the cursor requests a notch when a missile charge is ready")

	abilities.set_physics_process(false)
	abilities.bar.set_charge(0.0)
	hud._process(0.0)
	_check(not hud.is_ready_flashing(0) and not hud.primary_ready(), "spending clears the ready cue")
	abilities.request("primary")
	_check(hud.is_flashing(), "the HUD flashes when a shot is refused")
	abilities.bar.set_charge(0.75)
	hud._process(0.0)
	_check(not hud.is_ready_flashing(0) and not hud.primary_ready(),
		"partial recharge leaves the reticle plain")
	abilities.bar.set_charge(1.0)
	hud._process(0.0)
	_check(hud.is_ready_flashing(0) and hud.primary_ready(), "the first ready cell flashes and restores the notch")
	hud._process(1.0)
	_check(not hud.is_ready_flashing(0), "the flash expires while the cell remains ready")
	abilities.set_physics_process(true)

	var tail: Vector3 = ship.to_global(Vector3.BACK)
	hull.take_damage(Damage.new(66.0, null, "bolt_hit", "", tail))
	var tail_zone := CombatHud.AirframeZone.TAIL
	hud._process(hud.HIT_FLASH_SECONDS)
	_check(not hud.is_critical(), "34% hull is above the visual warning threshold")
	_check(hud._zone_color(tail_zone) == Console.AMBER, "damaged hull highlights the impacted zone in amber")
	hull.take_damage(Damage.new(1.0))
	_check(hud.is_critical(), "a hit to 33% hull triggers the visual warning")
	_check(hud._zone_color(tail_zone) == CombatHud.DAMAGE_RED, "crippled hull turns the impacted zone red")
	hull.repair(1.0)
	_check(not hud.is_critical(), "repair above 33% clears the warning")
	_check(hud._zone_color(tail_zone) == Console.AMBER, "repair above 33% returns the zone to amber")
	hull.repair(hull.max_hull)

	var plain := Cursor.RETICLE.get_image()
	var ready := Cursor.READY_RETICLE.get_image()
	_check(plain.get_size() == ready.get_size() and plain.get_pixelv(Vector2i(6, 6)) == ready.get_pixelv(Vector2i(6, 6))
		and plain.get_data() != ready.get_data(), "both reticles share the same center pixel and the ready sprite differs")
	_check(Cursor.hotspot(Cursor.scale_factor(Vector2i(640, 360))) == Vector2(6, 6)
		and Cursor.hotspot(Cursor.scale_factor(Vector2i(1920, 1080))) == Vector2(19, 19),
		"the shared cursor hotspot tracks the window scale")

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
	_check(WindowCapture.save(root, path) == OK, "saved " + path)
	ship.process_mode = Node.PROCESS_MODE_INHERIT


# --- damage stages (DESIGN §17) ------------------------------------------------------------------

func _test_damage_stages() -> void:
	_reset_ship(Vector3.ZERO)
	hull.setup(100.0, "squad")
	var multipliers: Array = ship.settings["damage_stages"]["speed_multipliers"]
	var max_speed := float(ship.settings["max_speed"])
	var stages: Array[int] = []
	var record := func(stage: int) -> void: stages.append(stage)
	hull.stage_changed.connect(record)
	_check(hull.stage == Hull.Stage.INTACT and is_equal_approx(ship.speed_multiplier(), 1.0),
		"a full hull is intact at full speed")

	hull.take_damage(Damage.new(33.0))
	_check(hull.stage == Hull.Stage.INTACT and stages.is_empty(), "67% hull is still intact")
	hull.take_damage(Damage.new(1.0))
	_check(hull.stage == Hull.Stage.DAMAGED and stages == [Hull.Stage.DAMAGED],
		"66% hull turns damaged and reports it once")
	_check(is_equal_approx(ship.speed_multiplier(), float(multipliers[1])) and is_equal_approx(multipliers[1], 0.85),
		"damaged flies at 85%")
	await _fly_right(0.6)
	_check(absf(ship.velocity.length() - max_speed * 0.85) < 0.05, "a damaged leader tops out at 85% speed")

	hull.take_damage(Damage.new(32.0))
	_check(hull.stage == Hull.Stage.DAMAGED, "34% hull is still damaged")
	hull.take_damage(Damage.new(1.0))
	_check(hull.stage == Hull.Stage.CRIPPLED and stages == [Hull.Stage.DAMAGED, Hull.Stage.CRIPPLED],
		"33% hull turns crippled")
	_check(is_equal_approx(multipliers[2], 0.70), "crippled flies at 70%")
	await _fly_right(0.6)
	_check(absf(ship.velocity.length() - max_speed * 0.70) < 0.05, "a crippled leader tops out at 70% speed")

	_reset_ship(Vector3(-3.0, 0, 0))
	ship.request_dash()
	ship.move_input = Vector2(1, 0)
	await physics_frame
	await physics_frame
	_check(ship.is_dashing() and is_equal_approx(ship.velocity.length(), float(ship.settings["dash"]["speed"])),
		"a crippled leader still dashes at full dash speed")
	while ship.is_dashing() or ship.is_invulnerable():
		await physics_frame
	_check(ship.velocity.length() <= max_speed * 0.70 + 0.01, "after the dash the crippled top speed applies again")
	ship.move_input = Vector2.ZERO

	hull.repair(40.0)
	_check(hull.stage == Hull.Stage.INTACT and stages.back() == Hull.Stage.INTACT
		and is_equal_approx(ship.speed_multiplier(), 1.0), "repair to 73% restores the intact stage")
	hull.take_damage(Damage.new(10.0))
	hull.reset()
	_check(hull.stage == Hull.Stage.INTACT, "a reset returns to intact")
	hull.stage_changed.disconnect(record)
	while not ship.dash_ready():  # the leader-hull test dashes next
		await physics_frame


func _test_fighter_stages() -> void:
	var fighter: CharacterBody3D = load("res://src/enemies/fighter.tscn").instantiate()
	room.add_child(fighter)
	var fighter_hull: Node = Hull.of(fighter)
	var top: float = fighter_hull.max_hull
	_check(fighter_hull.stage == Hull.Stage.INTACT and is_equal_approx(fighter.speed_multiplier(), 1.0),
		"a new fighter is intact")
	fighter_hull.take_damage(Damage.new(top * 0.34))
	_check(fighter_hull.stage == Hull.Stage.DAMAGED and is_equal_approx(fighter.speed_multiplier(), 0.85),
		"a fighter at 66% flies at 85%")
	fighter_hull.take_damage(Damage.new(top * 0.33))
	_check(fighter_hull.stage == Hull.Stage.CRIPPLED and is_equal_approx(fighter.speed_multiplier(), 0.70),
		"a fighter at 33% flies at 70%")
	fighter_hull.repair(top)
	_check(fighter_hull.stage == Hull.Stage.INTACT and is_equal_approx(fighter.speed_multiplier(), 1.0),
		"repair restores a fighter's full speed")
	fighter.free()


## Holds right long enough to reach top speed (from rest, away from the room bounds).
func _fly_right(seconds: float) -> void:
	_reset_ship(Vector3(-3.0, 0, 0))
	ship.move_input = Vector2(1, 0)
	await _seconds(seconds)
	ship.move_input = Vector2.ZERO


# --- hull ----------------------------------------------------------------------------------------

func _test_leader_hull() -> void:
	_reset_ship(Vector3(2.5, 0, 2.5))
	hull.setup(100.0, "squad")
	var hud: Control = current_scene.get_node("CombatHud")
	ship.request_dash()
	await physics_frame
	await physics_frame  # after a capture the test resumes at frame end, not before physics
	_check(hud.dash_status() == "ACTIVE", "the dash instrument follows the active dash")
	_check(hud.ground_speed() > float(ship.settings["max_speed"]), "ground speed reflects the dash movement")
	_check(ship.is_invulnerable() and hull.take_damage(Damage.new(30.0)) == 0.0 \
		and is_equal_approx(hull.hull, 100.0), "the dash's invulnerability blocks damage")
	while ship.is_invulnerable():
		await physics_frame
	_check(hud.dash_status() == "RECHARGING", "the dash instrument follows the cooldown")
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


## Holds the primary trigger for `seconds`, requesting every physics frame as the pilot does.
func _hold_fire(seconds: float, aim: Variant = null) -> void:
	for frame in range(roundi(seconds * Engine.physics_ticks_per_second)):
		abilities.request("primary", aim if aim != null else _ahead(8.0))
		await physics_frame


## Waits until every autocannon round has landed or faded and the cannon can fire again.
func _until_no_rounds() -> void:
	var frames := 0
	while not get_nodes_in_group(Round.GROUP).is_empty():
		frames += 1
		if frames > Engine.physics_ticks_per_second * 2:
			_fail("An autocannon round was still flying after 2 seconds.")
			return
		await physics_frame
	await _wait_ready()


func _push_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await _seconds(0.05)


## A scroll-wheel notch: pressed and released in the same frame.
func _push_wheel(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	Input.parse_input_event(event)
	var release := event.duplicate() as InputEventMouseButton
	release.pressed = false
	Input.parse_input_event(release)
	await _seconds(0.05)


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
