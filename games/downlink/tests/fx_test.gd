extends SceneTree
## D16: the combat effects (DESIGN §13). Headless. Checks that each event spawns its effect, that a
## destroyed fighter leaves a wreck that stays until the room restarts, that scorches are gone after
## their fade time, and that effect groups and particle counts never exceed their caps
## (data/fx.json).

const Fx := preload("res://src/fx/fx.gd")
const Hull := preload("res://src/combat/hull.gd")
const Damage := preload("res://src/combat/damage.gd")
const Bolt := preload("res://src/enemies/bolt.gd")

var room: Node3D
var leader: CharacterBody3D
var failures := 0
var settings: Dictionary
var keep_leader_alive := true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(90.0, true, false, true).timeout.connect(_timed_out)
	settings = Fx.settings()
	await _load_room()
	await _test_ship_motion()
	_test_damage_smoke()
	await _test_missile()
	await _test_bolt()
	await _test_leader_hit()
	await _test_dash()
	await _test_fighter_destroyed()
	await _test_restart_clears_wrecks()
	await _test_caps()
	await _test_link_lost()
	_finish()


func _load_room() -> void:
	if change_scene_to_file("res://src/main.tscn") != OK:
		_fail("Could not load the main scene.")
		return
	await scene_changed
	current_scene.get_node("Briefing").free()  # the opening briefing would pause the room
	room = current_scene.get_node("RoomViewport/CanyonRoom")
	leader = room.get_node("Leader")
	leader.get_node("Pilot").process_mode = Node.PROCESS_MODE_DISABLED
	var leader_hull := Hull.of(leader)
	# Keep the leader alive while fighters attack it, except in the link-lost check.
	leader_hull.damaged.connect(_keep_alive.bind(leader_hull))
	# Fighters hold still, but their effects keep running.
	for fighter in _fighters():
		fighter.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE  # still hittable
		fighter.process_mode = Node.PROCESS_MODE_DISABLED
		fighter.get_node("Fx").process_mode = Node.PROCESS_MODE_PAUSABLE
	await physics_frame
	await physics_frame


func _keep_alive(_damage: RefCounted, left: float, hull: Node) -> void:
	if keep_leader_alive and left < hull.max_hull * 0.5:
		hull.repair(hull.max_hull)


# --- fans, exhaust, hover dust -------------------------------------------------------------------

func _test_ship_motion() -> void:
	var leader_fans := Fx.fans(leader.get_node("Visual"))
	var fighter_fans := Fx.fans(_fighters()[0].get_node("Visual"))
	_check(leader_fans.size() == 2, "the leader has two Fan meshes")
	_check(fighter_fans.size() == 4, "a fighter has four Fan meshes")
	var before: Basis = leader_fans[0].transform.basis
	var fighter_before: Basis = fighter_fans[0].transform.basis
	await _frames(10)
	_check(not leader_fans[0].transform.basis.is_equal_approx(before), "the leader's fans spin")
	_check(not fighter_fans[0].transform.basis.is_equal_approx(fighter_before), "a fighter's fans spin")
	_check(leader.get_node_or_null("Exhaust") is CPUParticles3D, "the leader has fan exhaust")

	var fx: Node = leader.get_node("Fx")
	var exhaust: CPUParticles3D = leader.get_node("Exhaust")
	var idle_scale := exhaust.scale_amount_max
	_check(not fx.is_raising_dust(), "a ship at rest raises no dust")
	leader.move_input = Vector2(1, 0)
	await _frames(40)
	_check(fx.speed_ratio() > 0.9, "the leader reaches top speed")
	_check(fx.is_raising_dust(), "fast low flight raises dust")
	_check(exhaust.scale_amount_max > idle_scale, "the exhaust grows with speed")
	leader.move_input = Vector2(-1, 0)
	await _frames(40)
	leader.move_input = Vector2.ZERO
	await _frames(60)
	_check(not fx.is_raising_dust(), "the dust stops when the ship slows")


# --- hull stages ----------------------------------------------------------------------------------

func _test_damage_smoke() -> void:
	keep_leader_alive = false
	for ship in [leader, _fighters()[0]]:
		var hull := Hull.of(ship)
		var thin: CPUParticles3D = ship.get_node("ThinDamageSmoke")
		var heavy: CPUParticles3D = ship.get_node("HeavyDamageSmoke")
		var exhaust: CPUParticles3D = ship.get_node("Exhaust")
		var effects: Node = ship.get_node("Fx")
		hull.reset()
		_check(not thin.emitting and not heavy.emitting, "%s is intact with no smoke" % ship.name)
		hull.take_damage(Damage.new(hull.max_hull * 0.34))
		_check(thin.emitting and not heavy.emitting, "%s trails thin smoke at 66%%" % ship.name)
		hull.take_damage(Damage.new(hull.max_hull * 0.33))
		_check(not thin.emitting and heavy.emitting, "%s trails heavy smoke at 33%%" % ship.name)
		effects._process(0.20)
		_check(not exhaust.emitting, "%s exhaust cuts out while crippled" % ship.name)
		effects._process(0.09)
		_check(exhaust.emitting, "%s exhaust relights between sputters" % ship.name)
		hull.repair(hull.max_hull * 0.1)
		_check(thin.emitting and not heavy.emitting and exhaust.emitting,
			"%s recovers steady exhaust and thin smoke above 33%%" % ship.name)
		hull.repair(hull.max_hull)
		_check(not thin.emitting and not heavy.emitting, "%s stops smoking after repair" % ship.name)
	keep_leader_alive = true


# --- missile ---------------------------------------------------------------------------------------

func _test_missile() -> void:
	var abilities: Node = leader.get_node("Abilities")
	abilities.bar.set_charge(3.0)
	# A clear line from the room's centre to the second fighter, so the hit is on open floor.
	leader.global_position = Vector3(0, leader.global_position.y, 0)
	leader.velocity = Vector3.ZERO
	await physics_frame
	var aim: Vector3 = room.get_node("Enemies/Fighter2").global_position
	_check(abilities.request("primary", aim), "the leader fires a missile")
	await physics_frame
	var missiles := get_nodes_in_group("missiles")
	_check(missiles.size() == 1, "one missile is in flight")
	if missiles.size() == 1:
		var missile: Node3D = missiles[0]
		_check(missile.get_node_or_null("Model") != null, "the missile uses the D15 model")
		_check(missile.get_node_or_null("Smoke") is CPUParticles3D, "the missile trails smoke")
	var flipbooks_before := _count(Fx.GROUP_FLIPBOOKS)
	for step in range(120):
		await physics_frame
		if get_nodes_in_group("missiles").is_empty():
			break
	_check(get_nodes_in_group("missiles").is_empty(), "the missile explodes")
	_check(_count(Fx.GROUP_FLIPBOOKS) > flipbooks_before, "the missile hit plays a flipbook")
	_check(_count(Fx.GROUP_SCORCHES) >= 1, "the missile hit leaves a scorch")
	_check(_count(Fx.GROUP_RELEASED) >= 1, "the smoke trail stays behind to fade")
	var shaker := room.get_node("IsometricCamera").get_node_or_null(Fx.SHAKE_NAME)
	_check(shaker != null, "the missile hit shakes the camera")

	var scorch: Node3D = get_nodes_in_group(Fx.GROUP_SCORCHES).back()
	var lifetime: float = scorch.lifetime()
	_check(absf(lifetime - 10.0) <= 1.0, "a scorch lasts about 10 seconds")
	await _wait(lifetime + 0.5)
	_check(not is_instance_valid(scorch), "the scorch is gone after its fade time")
	_check(_count(Fx.GROUP_SCORCHES) == 0, "no scorch outlives its fade time")
	var camera: Camera3D = room.get_node("IsometricCamera")
	_check(camera.h_offset == 0.0 and camera.v_offset == 0.0, "the camera settles after a shake")


# --- bolt ------------------------------------------------------------------------------------------

func _test_bolt() -> void:
	var fighter: Node3D = _fighters()[0]
	var bolt: Node3D = load(Bolt.SCENE_PATH).instantiate()
	bolt.direction = Vector3.RIGHT
	bolt.params = fighter.get_node("Abilities").ability("primary").params
	bolt.team = "hostile"
	bolt.source = fighter
	room.add_child(bolt)
	var start := Vector3(-3, leader.global_position.y, 6.5)
	bolt.launch(start, start)
	_check(bolt.get_node_or_null("Tail") is CPUParticles3D, "a bolt has a fading tail")
	var impacts_before := _flipbooks_with("bolt_impact")
	for step in range(600):
		await physics_frame
		if not is_instance_valid(bolt):
			break
	_check(not is_instance_valid(bolt), "the bolt ends")
	_check(_flipbooks_with("bolt_impact") > impacts_before, "a bolt ends in impact sparks")


# --- leader hit, dash ------------------------------------------------------------------------------

func _test_leader_hit() -> void:
	var fx: Node = leader.get_node("Fx")
	await _frames(20)  # past the dash invulnerability, if any
	Hull.of(leader).take_damage(Damage.new(5.0))
	_check(fx.is_flashing(), "a hit flashes the leader's hull")
	var mesh: MeshInstance3D = leader.get_node("Visual").find_children("*", "MeshInstance3D", true, false)[0]
	_check(mesh.material_overlay == Fx.flash_material(), "the flash is a white overlay")
	var shaker := room.get_node("IsometricCamera").get_node(Fx.SHAKE_NAME)
	_check(shaker.strength() > 0.0, "a hit on the leader shakes the camera")
	await _frames(20)
	_check(not fx.is_flashing() and mesh.material_overlay == null, "the flash ends")


func _test_dash() -> void:
	leader.global_position = Vector3(-3.0, leader.global_position.y, 6.5)
	leader.velocity = Vector3.ZERO
	var dash_start := leader.global_position
	var puff_origins: Array[Vector3] = []
	var record_puff_origin := func(node: Node) -> void:
		if node is CPUParticles3D and node.is_in_group(Fx.GROUP_RELEASED):
			puff_origins.append(node.global_position)
	node_added.connect(record_puff_origin)
	var released_before := _count(Fx.GROUP_RELEASED)
	leader.request_dash()
	await _frames(12)
	node_added.disconnect(record_puff_origin)
	_check(_count(Fx.GROUP_AFTERIMAGES) >= 2, "a dash leaves a streak of afterimages")
	_check(_count(Fx.GROUP_RELEASED) > released_before, "a dash kicks up a dust puff")
	_check(puff_origins.size() == 1 and Vector2(puff_origins[0].x, puff_origins[0].z).is_equal_approx(
		Vector2(dash_start.x, dash_start.z)), "the puff enters the room beneath the dash start")
	await _frames(40)
	_check(_count(Fx.GROUP_AFTERIMAGES) == 0, "the afterimages fade")


# --- fighter destroyed, restart ------------------------------------------------------------------

func _test_fighter_destroyed() -> void:
	var fighter: Node3D = _fighters()[0]
	var hull := Hull.of(fighter)
	var explosions_before := _flipbooks_with("fighter_explosion")
	hull.take_damage(Damage.new(hull.max_hull))
	_check(_flipbooks_with("fighter_explosion") == explosions_before + 1, "a destroyed fighter explodes")
	_check(_count(Fx.GROUP_DEBRIS) == int(settings["debris"]["count"]), "a destroyed fighter throws debris")
	_check(_count(Fx.GROUP_WRECKS) == 1, "a destroyed fighter leaves a wreck")
	var wreck: Node3D = get_nodes_in_group(Fx.GROUP_WRECKS)[0]
	_check(absf(wreck.global_position.y) < 0.01, "the wreck lies on the floor")
	var smoke := wreck.get_node_or_null("Smoke") as CPUParticles3D
	_check(smoke != null and smoke.emitting and is_equal_approx(smoke.lifetime, 1.5),
		"the wreck starts smoking with a 1.5-second particle lifetime")
	await _frames(90)
	_check(is_instance_valid(smoke) and not smoke.emitting, "the wreck stops emitting after one second")
	var landed := true
	for chunk in get_nodes_in_group(Fx.GROUP_DEBRIS):
		landed = landed and chunk.global_position.y < 0.5
	_check(landed, "debris falls back to the floor")
	var debris_life := float(settings["debris"]["rest_seconds"]) + float(settings["debris"]["sink_seconds"])
	await _wait(debris_life + 2.0)
	_check(is_instance_valid(wreck) and _count(Fx.GROUP_WRECKS) == 1, "the wreck stays for the rest of the room")
	_check(not is_instance_valid(smoke), "the dispersed smoke emitter is freed")
	_check(_count(Fx.GROUP_DEBRIS) == 0, "debris sinks away after resting")


func _test_restart_clears_wrecks() -> void:
	await _load_room()
	_check(_count(Fx.GROUP_WRECKS) == 0, "a restarted room has no wrecks")
	_check(_count(Fx.GROUP_SCORCHES) == 0 and _count(Fx.GROUP_FLIPBOOKS) == 0, "a restarted room has no leftover effects")


# --- caps ------------------------------------------------------------------------------------------

func _test_caps() -> void:
	var caps: Dictionary = settings["caps"]
	var at := Vector3(1, 0.9, 1)
	for index in range(60):
		Fx.flipbook(leader, at, "fighter_explosion")
		Fx.scorch(leader, at)
		Fx.puff(leader, at, settings["ships"]["leader"]["dash"]["puff"])
	# Three fighters exploding at once, again and again: the worst case.
	for wave in range(4):
		for fighter in _fighters():
			fighter.get_node("Fx").play_destruction()
	for index in range(10):
		Fx.afterimage(leader.get_node("Visual"), Color(0, 1, 1, 0.5), 1.0)
	_check(_count(Fx.GROUP_FLIPBOOKS) <= int(caps["flipbooks"]), "flipbooks stay within their cap")
	_check(_count(Fx.GROUP_SCORCHES) <= int(caps["scorches"]), "scorches stay within their cap")
	_check(_count(Fx.GROUP_DEBRIS) <= int(caps["debris"]), "debris stays within its cap")
	_check(_count(Fx.GROUP_WRECKS) <= int(caps["wrecks"]), "wrecks stay within their cap")
	_check(_count(Fx.GROUP_RELEASED) <= int(caps["released_emitters"]), "released emitters stay within their cap")
	_check(_count(Fx.GROUP_AFTERIMAGES) <= int(caps["afterimages"]), "afterimages stay within their cap")
	await physics_frame
	var particles := Fx.particle_count(self)
	_check(particles <= int(caps["particle_budget"]),
		"particles stay within the budget (%d of %d)" % [particles, int(caps["particle_budget"])])


# --- link lost -------------------------------------------------------------------------------------

func _test_link_lost() -> void:
	await _load_room()
	keep_leader_alive = false
	var hull := Hull.of(leader)
	var statics_before := _flipbooks_with("link_lost_static")
	hull.take_damage(Damage.new(hull.max_hull))
	_check(_flipbooks_with("fighter_explosion") >= 1, "the leader explodes")
	_check(_flipbooks_with("link_lost_static") == statics_before + 1, "link lost adds a static burst")
	var burst: Sprite3D = null
	for sprite in get_nodes_in_group(Fx.GROUP_FLIPBOOKS):
		if String(sprite.texture.resource_path).ends_with("link_lost_static.png"):
			burst = sprite
	_check(burst != null and not burst.visible, "the static waits for the explosion")
	_check(not paused, "the end screen waits for the static")
	await _wait(Fx.flipbook_seconds("fighter_explosion") + 0.1)
	_check(is_instance_valid(burst) and burst.visible, "the static plays after the explosion")


# --- helpers ---------------------------------------------------------------------------------------

func _fighters() -> Array[Node]:
	return get_nodes_in_group("fighters")


func _count(group: String) -> int:
	return get_nodes_in_group(group).size()


func _flipbooks_with(key: String) -> int:
	var path: String = settings["flipbooks"][key]["texture"]
	var found := 0
	for sprite in get_nodes_in_group(Fx.GROUP_FLIPBOOKS):
		if sprite.texture != null and sprite.texture.resource_path == path:
			found += 1
	return found


func _frames(count: int) -> void:
	for step in range(count):
		await physics_frame


## Waits `seconds` of game time, faster than real time.
func _wait(seconds: float) -> void:
	Engine.time_scale = 4.0
	await create_timer(seconds, true, true).timeout
	Engine.time_scale = 1.0


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok   " + message)
	else:
		_fail(message)


func _fail(message: String) -> void:
	failures += 1
	push_error(message)


func _timed_out() -> void:
	_fail("The effects test timed out.")
	_finish()


func _finish() -> void:
	Engine.time_scale = 1.0
	if failures == 0:
		print("Downlink effects test passed.")
		quit(0)
	else:
		print("Downlink effects test failed (%d)." % failures)
		quit(1)
