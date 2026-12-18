extends SceneTree
## Slice guard types (S6): every state transition for the guerrilla patrol and the tunnel
## sentry, the data route, the sentry's tight cone, lamp and gong, and the guard clips.

const Brain := preload("res://src/stealth/guard_brain.gd")
const Config := preload("res://src/stealth/stealth_config.gd")
const Director := preload("res://src/stealth/stealth_director.gd")
const GuardType := preload("res://src/guards/guard_type.gd")
const Guerrilla := preload("res://src/guards/guerrilla.gd")
const Sentry := preload("res://src/guards/tunnel_sentry.gd")
const GuardView := preload("res://src/guards/guard_view.gd")
const PLAYER_SCENE := preload("res://src/player/player.tscn")
const MAIN_SCENE := preload("res://src/main.tscn")
const Controls := preload("res://src/player/controls.gd")
const TYPES: Array[String] = ["guerrilla", "tunnel_sentry"]
## Every transition the shared states allow (DESIGN §9).
const TRANSITIONS: Array[String] = [
	"patrol>suspicious", "patrol>alert", "suspicious>patrol", "suspicious>alert",
	"suspicious>caution", "alert>evasion", "evasion>alert", "evasion>caution",
	"caution>suspicious", "caution>alert", "caution>patrol",
]

var _failures: Array[String] = []
var _world: Node3D
var _director: Node3D
var _khai: CharacterBody3D
var _guards: Array[Node] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_data()
	_test_clips()
	for type in TYPES:
		_test_transitions(type)

	await _build_world()
	await _test_route()
	await _test_guerrilla_checks_noise()
	await _test_guerrilla_cycle()
	await _test_sentry_holds_post()
	await _test_sentry_cone()
	await _test_sentry_lamp()
	await _test_sentry_gong()
	await _test_sentry_cycle()
	_world.queue_free()
	await _frames(2)
	await _test_greybox()

	if _failures.is_empty():
		print("Red Earth guards test passed.")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


# --- Data and clips ------------------------------------------------------------------

func _test_data() -> void:
	var default := Config.profile("default")
	var sentry := GuardType.type_profile("tunnel_sentry")
	_check(float(sentry["half_angle_degrees"]) < float(default["half_angle_degrees"]) * 0.6,
		"The sentry's cone is not tight: %s degrees." % sentry["half_angle_degrees"])
	_check(sentry.has("stance_range"), "The sentry's profile loses the default values.")
	_check(GuardType.type_profile("guerrilla") == default, "The guerrilla does not use the default profile.")
	var route := GuardType.route_points("greybox_patrol")
	_check(route.size() >= 2, "The greybox patrol route has %d points." % route.size())
	_check(GuardType.route_points("missing").is_empty(), "An unknown route has points.")


func _test_clips() -> void:
	var cases := [
		["patrol", 0.0, &"idle"], ["patrol", 1.3, &"walk"], ["suspicious", 1.6, &"walk"],
		["alert", 0.0, &"aim"], ["alert", 3.6, &"run"], ["evasion", 2.2, &"run"],
		["caution", 0.0, &"idle"], ["evasion", 0.05, &"idle"],
	]
	for entry: Array in cases:
		var clip := GuardView.clip_for(entry[0], entry[1], 0.1, 2.0)
		_check(clip == entry[2], "A guard in %s at %.2f m/s plays %s, not %s." % [entry[0], entry[1], clip, entry[2]])


# --- Every transition, per type ------------------------------------------------------

func _test_transitions(type: String) -> void:
	var profile := GuardType.type_profile(type)
	var states: Dictionary = Config.section("states")
	var look := float(states["suspicious"]["look_time"])
	var lose := float(states["alert"]["lose_time"])
	var search := float(states["evasion"]["time"])
	var caution := float(states["caution"]["time"])
	var confirm := float(profile["confirm_time"])
	var spot := Vector3(2.0, 0.0, -5.0)
	var seen := {}
	var record := func(from: String, to: String) -> void: seen["%s>%s" % [from, to]] = true

	var brain := Brain.new(states, profile)
	brain.state_changed.connect(record)
	brain.hear(spot)
	brain.mark_arrived()
	_tick_for(brain, look + 0.1)
	_check(brain.state == Brain.PATROL, "%s: checking a noise does not end in patrol." % type)
	brain.tick(confirm * 0.5, Brain.SIGHT_FAR, spot)
	brain.tick(confirm * 0.6, Brain.SIGHT_FAR, spot)
	_check(brain.state == Brain.ALERT, "%s: a long far sighting does not raise the alert." % type)
	_tick_for(brain, lose + 0.1)
	brain.tick(0.1, Brain.SIGHT_NEAR, spot)
	_check(brain.state == Brain.ALERT, "%s: a sighting during evasion does not raise the alert." % type)
	_tick_for(brain, lose + search + 0.2)
	_check(brain.state == Brain.CAUTION, "%s: evasion does not fall back to caution." % type)
	brain.hear(spot)
	brain.mark_arrived()
	_tick_for(brain, look + 0.1)
	_check(brain.state == Brain.CAUTION, "%s: checking a noise in caution does not return to caution." % type)
	brain.tick(0.1, Brain.SIGHT_NEAR, spot)
	_tick_for(brain, lose + search + caution + 0.5)
	_check(brain.state == Brain.PATROL, "%s: caution does not return to patrol." % type)
	brain.tick(0.1, Brain.SIGHT_NEAR, spot)
	_check(brain.state == Brain.ALERT, "%s: a near sighting in patrol does not raise the alert." % type)

	for transition in TRANSITIONS:
		_check(seen.has(transition), "%s: the transition %s is not covered." % [type, transition])


func _tick_for(brain: RefCounted, seconds: float) -> void:
	var step := 1.0 / 60.0
	var left := seconds
	while left > 0.0:
		brain.tick(minf(step, left), Brain.SIGHT_NONE, Vector3.ZERO)
		left -= step


# --- Guards in a physics world -------------------------------------------------------

func _build_world() -> void:
	Controls.register_defaults()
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
	_director = Director.new()
	_director.footsteps_enabled = false
	_world.add_child(_director)
	_khai = PLAYER_SCENE.instantiate()
	_world.add_child(_khai)
	_director.target = _khai
	_place_khai(Vector3(50.0, 0.0, 50.0))
	await _frames(3)


func _test_route() -> void:
	_clear_guards()
	var route := GuardType.route_points("greybox_patrol")
	var guard: Node = Guerrilla.new()
	guard.route_id = "greybox_patrol"
	guard.position = route[route.size() - 1]
	_world.add_child(guard)
	_guards.append(guard)
	await _frames(3)
	_check(guard.route == route, "The guerrilla does not take its route from data.")
	_check(guard.view != null and guard.view.animation_player != null, "The guerrilla has no model.")
	var reached: Array[int] = []
	Engine.time_scale = 6.0
	for step in 1500:
		await physics_frame
		for index in route.size():
			var flat: Vector3 = guard.global_position - route[index]
			flat.y = 0.0
			if flat.length() < 0.8 and (reached.is_empty() or reached[-1] != index):
				reached.append(index)
		if reached.size() >= route.size() + 2:
			break
	Engine.time_scale = 1.0
	_check(reached.size() >= route.size() + 2, "The guerrilla does not walk its route: reached %s." % [reached])
	for index in range(1, reached.size()):
		_check(reached[index] == (reached[index - 1] + 1) % route.size(), "The guerrilla skips route points: %s." % [reached])
	_check(guard.call("state") == Brain.PATROL, "The guerrilla leaves patrol on an empty route.")


func _test_guerrilla_checks_noise() -> void:
	var guard := await _fresh(Guerrilla, Vector3.ZERO, 0.0)
	var noise := Vector3(0.0, 0.0, 4.0)
	_director.make_noise(noise, 5.0)
	await _frames(2)
	_check(guard.call("state") == Brain.SUSPICIOUS, "The guerrilla does not hear a noise behind him.")
	await _frames(180)
	_check(guard.global_position.distance_to(noise) < 1.5, "The guerrilla does not go to check the noise.")
	await _frames(2)
	_check(guard.view.current_clip == &"idle" or guard.view.current_clip == &"walk",
		"The guerrilla plays %s while checking." % guard.view.current_clip)


func _test_guerrilla_cycle() -> void:
	var caller := await _fresh(Guerrilla, Vector3.ZERO, 0.0)
	var helper := await _fresh(Guerrilla, Vector3(10.0, 0.0, 8.0), 180.0, false)
	_place_khai(Vector3(0.0, 0.0, -4.0))
	await _frames(3)
	_check(caller.call("state") == Brain.ALERT, "The guerrilla does not raise the alert on seeing Khai.")
	_check(helper.call("state") == Brain.ALERT, "The guerrilla does not call a nearby guerrilla for help.")
	var guard := await _fresh(Guerrilla, Vector3.ZERO, 0.0)
	await _expect_cycle(guard, "guerrilla")


func _test_sentry_holds_post() -> void:
	var post := Vector3(3.0, 0.0, 2.0)
	var sentry := await _fresh(Sentry, post, 90.0)
	await _frames(120)
	_check(sentry.global_position.distance_to(post) < 0.05, "The sentry leaves his post while calm.")
	_check(absf(angle_difference(sentry.facing_yaw, deg_to_rad(90.0))) < 0.05, "The sentry does not face his post direction.")
	_check(sentry.route.is_empty(), "The sentry has a route.")


func _test_sentry_cone() -> void:
	var sentry := await _fresh(Sentry, Vector3.ZERO, 0.0)
	var guerrilla := await _fresh(Guerrilla, Vector3(40.0, 0.0, 0.0), 0.0, false)
	_place_khai(Vector3(3.6, 0.0, -9.0))
	await _frames(2)
	_check(sentry.sight_of(_khai) == Brain.SIGHT_NONE, "The sentry sees Khai 22 degrees off his line.")
	_place_khai(guerrilla.global_position + Vector3(3.6, 0.0, -9.0))
	await _frames(2)
	_check(guerrilla.sight_of(_khai) != Brain.SIGHT_NONE, "The guerrilla's wider cone misses Khai at 22 degrees.")
	_place_khai(Vector3(0.0, 0.0, -12.0))
	await _frames(2)
	_check(sentry.sight_of(_khai) == Brain.SIGHT_FAR, "The sentry does not see Khai 12 m down his line.")
	_place_khai(Vector3(50.0, 0.0, 50.0))


func _test_sentry_lamp() -> void:
	var sentry := await _fresh(Sentry, Vector3.ZERO, 0.0)
	var lamp: Dictionary = sentry.lamp
	var center: Vector3 = sentry.lamp_center()
	_check(center.distance_to(Vector3(0.0, 0.0, -float(lamp["distance"]))) < 0.01, "The lamp pool is not ahead of the sentry.")
	_khai.cycle_stance()
	_khai.cycle_stance()
	_check(_khai.stance == "crawl", "Khai could not crawl for the lamp test.")
	_place_khai(center + Vector3(0.0, 0.0, -1.0))
	await _frames(2)
	_check(sentry.is_lit(_khai.global_position), "Khai is not in the lamp's light.")
	_check(sentry.sight_of(_khai) != Brain.SIGHT_NONE, "The lamp does not reveal Khai crawling in its light.")
	_place_khai(center + Vector3(0.0, 0.0, -float(lamp["radius"]) - 1.0))
	await _frames(2)
	_check(not sentry.is_lit(_khai.global_position), "Khai is lit beyond the lamp's pool.")
	_check(sentry.sight_of(_khai) == Brain.SIGHT_NONE, "The sentry sees Khai crawling in the dark beyond the lamp.")
	_khai.cycle_stance()
	_check(_khai.stance == "stand", "Khai could not stand after the lamp test.")
	_place_khai(Vector3(50.0, 0.0, 50.0))
	await _frames(2)
	var pool: Node3D = sentry.get_node("LampPool")
	_check(pool.global_position.distance_to(sentry.lamp_center()) < 0.1, "The lamp pool is not drawn at the lit spot.")


func _test_sentry_gong() -> void:
	var sentry := await _fresh(Sentry, Vector3.ZERO, 0.0)
	var gong: Dictionary = sentry.gong
	var call_radius := float(Config.section("states")["alert"]["call_radius"])
	var far_away := Vector3(call_radius + 6.0, 0.0, 0.0)
	_check(far_away.distance_to(sentry.gong_position) <= float(gong["radius"]), "The test guard is outside the gong's reach.")
	var distant := await _fresh(Guerrilla, far_away, 90.0, false)
	var beyond := await _fresh(Guerrilla, Vector3(-float(gong["radius"]) - 5.0, 0.0, 0.0), 0.0, false)
	var strikes: Array[Vector3] = []
	sentry.connect("gong_struck", func(_s: Node, at: Vector3) -> void: strikes.append(at))
	_place_khai(Vector3(0.0, 0.0, -4.0))
	await _frames(3)
	_check(sentry.call("state") == Brain.ALERT, "The sentry does not see Khai in front of him.")
	_check(sentry.gong_pending, "The sentry does not head for his gong on alert.")
	_check(distant.call("state") == Brain.PATROL, "A guard beyond the call radius is alerted before the gong.")
	_place_khai(Vector3(50.0, 0.0, -50.0))
	var limit := int((float(gong["strike_delay"]) + 4.0) * 60.0)
	while strikes.is_empty() and limit > 0:
		await physics_frame
		limit -= 1
	_check(strikes.size() == 1, "The sentry does not strike the gong.")
	_check(sentry.global_position.distance_to(sentry.gong_position) <= float(gong["reach"]) + 0.2,
		"The sentry strikes the gong from away.")
	await _frames(2)
	_check(distant.call("state") == Brain.ALERT, "The gong does not alert a guard beyond the call radius.")
	_check(beyond.call("state") == Brain.PATROL, "The gong alerts a guard beyond its reach.")
	await _frames(120)
	_check(strikes.size() == 1, "The sentry strikes the gong more than once in one alert.")


func _test_sentry_cycle() -> void:
	var post := Vector3(-2.0, 0.0, 1.0)
	var sentry := await _fresh(Sentry, post, 0.0)
	await _expect_cycle(sentry, "sentry")
	await _frames(120)
	_check(sentry.global_position.distance_to(post) < 1.0, "The sentry does not return to his post after the alert.")
	_check(sentry.gong_strikes == 1, "The sentry struck the gong %d times in one alert." % sentry.gong_strikes)


## Raises an alert on the guard, hides Khai, and checks the guard goes back to patrol.
func _expect_cycle(guard: Node, label: String) -> void:
	var order: Array[String] = []
	guard.connect("state_changed", func(_g: Node, _from: String, to: String) -> void: order.append(to))
	_place_khai(guard.global_position + guard.call("forward") * 4.0)
	await _frames(3)
	_place_khai(Vector3(50.0, 0.0, -50.0))
	Engine.time_scale = 8.0
	var limit := 6000
	while guard.call("state") != Brain.PATROL and limit > 0:
		await physics_frame
		limit -= 1
	Engine.time_scale = 1.0
	await _frames(2)
	var expected: Array[String] = ["alert", "evasion", "caution", "patrol"]
	_check(order == expected, "In the world the %s went %s." % [label, order])
	_check(_director.phase == "", "The phase does not clear after the %s's cycle: %s." % [label, _director.phase])


func _fresh(script: GDScript, at: Vector3, yaw_degrees: float, clear: bool = true) -> Node:
	if clear:
		_clear_guards()
	_place_khai(Vector3(50.0, 0.0, 50.0))
	var guard: Node = script.new()
	guard.post_yaw_degrees = yaw_degrees
	guard.position = at
	_world.add_child(guard)
	_guards.append(guard)
	await _frames(3)
	return guard


func _clear_guards() -> void:
	for guard in _guards:
		guard.queue_free()
	_guards.clear()


func _place_khai(at: Vector3) -> void:
	_khai.global_position = at
	_khai.velocity = Vector3.ZERO


# --- The greybox ---------------------------------------------------------------------

func _test_greybox() -> void:
	var main := MAIN_SCENE.instantiate()
	root.add_child(main)
	await _frames(5)
	var world: SubViewport = main.get_node("PixelDisplay/World")
	var director: Node = world.get_node("Greybox/Stealth")
	var sentry: Node = director.get_node("Sentry")
	var patrol: Node = director.get_node("Patrol")
	_check(sentry.call("type_name") == "tunnel_sentry", "The greybox sentry is not a tunnel sentry.")
	_check(patrol.call("type_name") == "guerrilla", "The greybox patrol is not a guerrilla.")
	_check(patrol.route == GuardType.route_points("greybox_patrol"), "The greybox patrol does not use its data route.")
	_check(director.guards.size() == 2, "The greybox registers %d guards, not 2." % director.guards.size())
	main.queue_free()
	await _frames(2)


func _frames(count: int) -> void:
	for step in count:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
