extends CharacterBody3D
## A guard's body for the stealth core (DESIGN §9): sight with line of sight, adjusted for
## Khai's stance; hearing; movement for each state; the vision cone and the "?" / "!" marker.
## It uses a grey stand-in. Guard types (S6) add their models, data routes and gear.
## Yaw 0 faces -Z and a positive yaw turns to the left, as for Khai.

signal state_changed(guard: Node, previous: String, current: String)
## The guard shoots at Khai while he is in sight during an alert. Damage comes with health.
signal fired(guard: Node, at: Vector3)
## Knocked out or killed (S8): condition is KNOCKED_OUT or DEAD.
signal went_down(guard: Node, condition: String)
signal woke(guard: Node)

const Config := preload("res://src/stealth/stealth_config.gd")
const Brain := preload("res://src/stealth/guard_brain.gd")
const VisionCone := preload("res://src/stealth/vision_cone.gd")
const Marker := preload("res://src/stealth/guard_marker.gd")
const WeaponsConfig := preload("res://src/weapons/weapons_config.gd")
const ACTIVE := "active"
const KNOCKED_OUT := "knocked_out"
const DEAD := "dead"
const GRAVITY := 24.0
const BODY_HEIGHT := 1.75
const BODY_RADIUS := 0.3

@export var profile_name: String = "default"
## The way the guard faces at his post when he has no route.
@export var post_yaw_degrees: float = 0.0
## Points to walk between, in world space. With fewer than two the guard holds his post.
@export var route: PackedVector3Array = PackedVector3Array()
@export var show_cone: bool = true

var brain: Brain
var profile: Dictionary = {}
var facing_yaw: float = 0.0
## What the guard saw on the last physics frame: one of the Brain SIGHT_ values.
var sight: int = Brain.SIGHT_NONE
var director: Node
var marker: Label3D
var cone: MeshInstance3D
## The side the guard fights for, for the kill record (DESIGN §6): "vc" or "us".
var side: String = "vc"
## ACTIVE, KNOCKED_OUT or DEAD (DESIGN §9 body rules).
var condition: String = ACTIVE
## Seconds until a knocked-out guard wakes.
var down_time_left: float = 0.0
## Seconds until a dart puts the guard to sleep; negative when no dart is working.
var dart_time_left: float = -1.0
## Seconds of the wake-up clip, during which the guard does not move.
var recovering_left: float = 0.0
## A body dropped in a hiding spot can never be found.
var hidden: bool = false
## A dead body some guard has already reported.
var found: bool = false
## The guard on his way to wake this knocked-out one.
var rescuer: Node

var _settings: Dictionary = {}
var _post: Vector3
var _route_index: int = 0
var _pause_left: float = 0.0
var _search_point: Vector3
var _has_search_point: bool = false
var _search_pause_left: float = 0.0
var _stuck_time: float = 0.0
var _last_position: Vector3
var _look_clock: float = 0.0
var _look_base_yaw: float = 0.0
var _fire_left: float = 0.0
var _body: Node3D
var _random := RandomNumberGenerator.new()
var _bodies: Dictionary = {}
var _rescuing: Node
var _was_knocked_out: bool = false


func _ready() -> void:
	_settings = Config.data()
	_bodies = WeaponsConfig.section("bodies")
	profile = Config.profile(profile_name)
	brain = Brain.new(_settings["states"], profile)
	brain.state_changed.connect(_on_brain_state_changed)
	brain.called_for_help.connect(_on_called_for_help)
	brain.sighted.connect(_on_sighted)
	collision_layer = int(_settings["guard_layer"])
	collision_mask = int(_settings["world_mask"])
	add_to_group("guards")
	_post = global_position
	_last_position = global_position
	facing_yaw = deg_to_rad(post_yaw_degrees)
	_build_stand_in()
	cone = VisionCone.new()
	add_child(cone)
	cone.setup(self)
	marker = Marker.new()
	add_child(marker)
	_find_director.call_deferred()


func _physics_process(delta: float) -> void:
	if brain == null:
		return
	if condition != ACTIVE:
		_tick_down(delta)
		return
	if dart_time_left >= 0.0:
		dart_time_left -= delta
		if dart_time_left < 0.0:
			knock_out()
			return
	var target := _target()
	sight = sight_of(target) if target != null else Brain.SIGHT_NONE
	brain.tick(delta, sight, target.global_position if target != null else Vector3.ZERO)
	_move(delta, target)


## How well the guard sees the target now: none, far or near (DESIGN §9).
func sight_of(target: Node3D) -> int:
	var to := target.global_position - global_position
	to.y = 0.0
	var distance := to.length()
	var reach := float(profile["range"]) * stance_factor(target) * brain.range_factor()
	var near := distance <= float(profile["near_radius"])
	# Close by he senses Khai over a wide arc, but not straight behind him (S8 takedowns).
	if near and distance > 0.01:
		var near_angle := deg_to_rad(float(profile.get("near_half_angle_degrees", 180.0)))
		if forward().angle_to(to / distance) > near_angle:
			return Brain.SIGHT_NONE
	if not near:
		if distance > reach:
			return Brain.SIGHT_NONE
		var half_angle := deg_to_rad(float(profile["half_angle_degrees"]))
		if forward().angle_to(to / distance) > half_angle:
			return Brain.SIGHT_NONE
	if not has_line_of_sight(target):
		return Brain.SIGHT_NONE
	if near or distance <= reach * float(profile["instant_alert_fraction"]):
		return Brain.SIGHT_NEAR
	return Brain.SIGHT_FAR


## The share of the guard's range that reaches the target in its stance. Guard types can
## override it: the tunnel sentry's lamp (S6) cancels the stance where it shines.
func stance_factor(target: Node3D) -> float:
	var stance := str(target.get("stance")) if "stance" in target else "stand"
	var stance_ranges: Dictionary = profile["stance_range"]
	return float(stance_ranges.get(stance, 1.0))


## True when any of the target's head, chest or feet is visible from the guard's eye.
func has_line_of_sight(target: Node3D) -> bool:
	if not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	var eye := global_position + Vector3.UP * float(profile["eye_height"])
	var top := float(target.call("eye_height")) + 0.1 if target.has_method("eye_height") else 1.6
	var exclude: Array[RID] = [get_rid()]
	if target is CollisionObject3D:
		exclude.append((target as CollisionObject3D).get_rid())
	for height: float in [top, top * 0.55, 0.15]:
		var point := target.global_position + Vector3.UP * height
		var query := PhysicsRayQueryParameters3D.create(eye, point, int(_settings["world_mask"]), exclude)
		if space.intersect_ray(query).is_empty():
			return true
	return false


func forward() -> Vector3:
	return Vector3(-sin(facing_yaw), 0.0, -cos(facing_yaw))


func state() -> String:
	return brain.state


func is_active() -> bool:
	return condition == ACTIVE


## Keep counted takedowns and downed guards consistent with the checkpoint's kill record.
func checkpoint_state() -> Dictionary:
	return {
		"condition": condition, "counted": _was_knocked_out, "hidden": hidden,
		"position": global_position, "yaw": facing_yaw, "down_time": down_time_left,
	}


func restore_checkpoint(saved: Dictionary) -> void:
	_was_knocked_out = bool(saved.get("counted", false))
	var saved_condition := str(saved.get("condition", ACTIVE))
	if saved_condition not in [DEAD, KNOCKED_OUT]:
		return
	global_position = saved.get("position", global_position)
	facing_yaw = float(saved.get("yaw", facing_yaw))
	_body.rotation.y = facing_yaw
	_go_down(saved_condition)
	down_time_left = float(saved.get("down_time", 0.0))
	hidden = bool(saved.get("hidden", false))
	visible = not hidden


func hear(position: Vector3) -> void:
	if is_active():
		brain.hear(position)


func call_in(position: Vector3) -> void:
	if is_active():
		brain.call_in(position)


func share_sighting(position: Vector3) -> void:
	if is_active():
		brain.share_sighting(position)


# --- Knocked out, dead and woken (S8, DESIGN §9) ---------------------------------------

## Knocks the guard out for seconds, or for a random time in the data range. Knocking out a
## guard who is already out resets his timer.
func knock_out(seconds: float = -1.0) -> void:
	if condition == DEAD:
		return
	if seconds < 0.0:
		seconds = _random.randf_range(float(_bodies["wake_min"]), float(_bodies["wake_max"]))
	down_time_left = seconds
	dart_time_left = -1.0
	if condition == KNOCKED_OUT:
		return
	if not _was_knocked_out:
		_was_knocked_out = true
		_record("record_knockout")
	_go_down(KNOCKED_OUT)


## Khai killed the guard: it counts in the kill record for the guard's side.
func kill() -> void:
	if condition == DEAD:
		return
	_record("record_kill")
	_go_down(DEAD)


## A sedative dart: he feels it and turns suspicious, then sleeps after the dart delay. A dart
## in a guard who is already out resets his timer.
func hit_by_dart() -> void:
	match condition:
		DEAD:
			return
		KNOCKED_OUT:
			knock_out()
		_:
			if dart_time_left < 0.0:
				dart_time_left = float(_bodies["dart_delay"])
			brain.hear(global_position)


## A knocked-out guard wakes, suspicious, and searches the spot. He raises a full alert only if
## he then sees Khai.
func wake() -> void:
	if condition != KNOCKED_OUT:
		return
	condition = ACTIVE
	rescuer = null
	# A guard hidden while out comes back out of his hiding spot.
	hidden = false
	visible = true
	down_time_left = 0.0
	recovering_left = float(_bodies["wake_up_time"])
	_stand_collision(true)
	cone.visible = show_cone
	search_spot(global_position)
	woke.emit(self)


## Suspicious, searching around position without a full alert.
func search_spot(position: Vector3) -> void:
	_has_search_point = false
	brain.search(position, float(_bodies["wake_search_time"]))


## He spotted a knocked-out guard: he goes over and wakes him, then both search the area.
func go_wake(body: Node) -> void:
	if not is_active() or body == self:
		return
	_rescuing = body
	body.set("rescuer", self)
	brain.investigate((body as Node3D).global_position)


func _tick_down(delta: float) -> void:
	velocity = Vector3.ZERO
	if condition == KNOCKED_OUT:
		down_time_left -= delta
		if down_time_left <= 0.0:
			wake()


func _go_down(next: String) -> void:
	condition = next
	dart_time_left = -1.0
	recovering_left = 0.0
	velocity = Vector3.ZERO
	found = false
	_drop_rescue()
	rescuer = null
	brain.reset()
	cone.visible = false
	marker.visible = false
	_stand_collision(false)
	_on_down()
	went_down.emit(self, next)


## Guard types react to going down, such as the sentry dropping his lamp.
func _on_down() -> void:
	pass


func _record(method: String) -> void:
	if not is_inside_tree():
		return
	var record := get_tree().get_first_node_in_group("kill_record")
	if record != null:
		record.call(method, side)


## Upright for a standing guard, lying along his facing for a body, so shots still hit him.
func _stand_collision(standing: bool) -> void:
	var collision := _collision_shape()
	if collision == null:
		return
	if standing:
		collision.basis = Basis.IDENTITY
		collision.position = Vector3(0.0, BODY_HEIGHT * 0.5, 0.0)
	else:
		collision.basis = Basis(Vector3.UP, facing_yaw) * Basis(Vector3.RIGHT, PI * 0.5)
		collision.position = Vector3(0.0, float(_bodies["lying_height"]), 0.0)


func _collision_shape() -> CollisionShape3D:
	for child in get_children():
		if child is CollisionShape3D:
			return child
	return null


func _finish_rescue() -> void:
	var body := _rescuing
	_rescuing = null
	if body == null or not is_instance_valid(body):
		return
	var spot := (body as Node3D).global_position
	if str(body.get("condition")) == KNOCKED_OUT:
		body.call("wake")
		body.call("search_spot", spot)
	search_spot(spot)


func _drop_rescue() -> void:
	if _rescuing != null and is_instance_valid(_rescuing) and _rescuing.get("rescuer") == self:
		_rescuing.set("rescuer", null)
	_rescuing = null


func _target() -> Node3D:
	if director == null or not is_instance_valid(director):
		return null
	var target: Variant = director.get("target")
	return target as Node3D


func _find_director() -> void:
	if director != null:
		return
	var found := get_tree().get_first_node_in_group("stealth_director")
	if found != null:
		found.call("register", self)


func _move(delta: float, target: Node3D) -> void:
	var speeds: Dictionary = _settings["speeds"]
	var speed := float(speeds.get(brain.state, 1.4))
	velocity.x = 0.0
	velocity.z = 0.0
	if recovering_left > 0.0:
		recovering_left -= delta
		_last_position = global_position
		return
	match brain.state:
		Brain.PATROL, Brain.CAUTION:
			_patrol(speed, delta)
		Brain.SUSPICIOUS:
			if brain.searching:
				_search(speed, delta)
			elif brain.arrived:
				if _rescuing != null:
					_finish_rescue()
				_look_around(delta)
			elif _step_toward(brain.focus, speed, delta):
				brain.mark_arrived()
				_start_looking()
				if _rescuing != null:
					_finish_rescue()
		Brain.ALERT:
			_alert(speed, delta, target)
		Brain.EVASION:
			_search(speed, delta)
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= GRAVITY * delta
	_last_position = global_position
	move_and_slide()
	_body.rotation.y = facing_yaw


func _patrol(speed: float, delta: float) -> void:
	if route.size() < 2:
		if _step_toward(_post, speed, delta):
			_turn_toward(deg_to_rad(post_yaw_degrees), delta)
		return
	if _pause_left > 0.0:
		_pause_left -= delta
		return
	if _step_toward(route[_route_index], speed, delta):
		_route_index = (_route_index + 1) % route.size()
		_pause_left = float(_settings["route_pause"])


func _alert(speed: float, delta: float, target: Node3D) -> void:
	var alert: Dictionary = (_settings["states"] as Dictionary)["alert"]
	_fire_left -= delta
	if sight != Brain.SIGHT_NONE and target != null:
		var to := target.global_position - global_position
		to.y = 0.0
		_turn_toward(_yaw_of(to), delta)
		if to.length() > float(alert["keep_distance"]):
			_step_toward(target.global_position, speed, delta)
		if _fire_left <= 0.0:
			_fire_left = float(alert["fire_interval"])
			fired.emit(self, target.global_position)
		return
	if _step_toward(brain.focus, speed, delta):
		_look_around(delta)


func _search(speed: float, delta: float) -> void:
	var evasion: Dictionary = (_settings["states"] as Dictionary)["evasion"]
	if not _has_search_point:
		var angle := _random.randf() * TAU
		var radius := sqrt(_random.randf()) * float(evasion["search_radius"])
		_search_point = brain.focus + Vector3(cos(angle), 0.0, sin(angle)) * radius
		_has_search_point = true
		_search_pause_left = float(evasion["search_pause"])
	if _step_toward(_search_point, speed, delta):
		_look_around(delta)
		_search_pause_left -= delta
		if _search_pause_left <= 0.0:
			_has_search_point = false


## Walks toward the goal and turns to face the way. Returns true once there, or once the
## guard has been blocked for the stuck time.
func _step_toward(goal: Vector3, speed: float, delta: float) -> bool:
	var to := goal - global_position
	to.y = 0.0
	var arrive := float((_settings["states"] as Dictionary)["suspicious"]["arrive_distance"])
	if to.length() <= arrive:
		_stuck_time = 0.0
		return true
	var progress := global_position.distance_to(_last_position)
	_stuck_time = _stuck_time + delta if progress < speed * delta * 0.2 else 0.0
	if _stuck_time >= float(_settings["stuck_time"]):
		_stuck_time = 0.0
		return true
	var direction := to.normalized()
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	_turn_toward(_yaw_of(direction), delta)
	return false


func _start_looking() -> void:
	_look_clock = 0.0
	_look_base_yaw = facing_yaw


func _look_around(delta: float) -> void:
	_look_clock += delta
	var sweep := deg_to_rad(float((_settings["states"] as Dictionary)["suspicious"]["look_sweep_degrees"]))
	_turn_toward(_look_base_yaw + sin(_look_clock * 1.4) * sweep, delta)


func _turn_toward(yaw: float, delta: float) -> void:
	var blend := 1.0 - exp(-float(_settings["turn_speed"]) * delta)
	facing_yaw = wrapf(lerp_angle(facing_yaw, yaw, blend), -PI, PI)


func _yaw_of(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)


func _on_brain_state_changed(previous: String, current: String) -> void:
	if current != Brain.SUSPICIOUS:
		_drop_rescue()
	match current:
		Brain.SUSPICIOUS:
			marker.show_mark("?", Config.color(Config.section("marker")["suspicious_color"]))
		Brain.ALERT:
			marker.show_mark("!", Config.color(Config.section("marker")["alert_color"]))
			_fire_left = 0.0
		Brain.EVASION:
			_has_search_point = false
	_start_looking()
	state_changed.emit(self, previous, current)


func _on_called_for_help(position: Vector3) -> void:
	if director != null:
		director.call("call_for_help", self, position)


func _on_sighted(position: Vector3) -> void:
	if director != null:
		director.call("share_sighting", self, position)


## Grey capsule with a nose block that shows which way the guard faces.
func _build_stand_in() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = BODY_RADIUS
	shape.height = BODY_HEIGHT
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = BODY_HEIGHT * 0.5
	add_child(collision)

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	material.albedo_color = Color(0.36, 0.40, 0.33)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	var capsule := CapsuleMesh.new()
	capsule.radius = BODY_RADIUS
	capsule.height = BODY_HEIGHT
	capsule.material = material
	var body_mesh := MeshInstance3D.new()
	body_mesh.mesh = capsule
	body_mesh.position.y = BODY_HEIGHT * 0.5
	_body.add_child(body_mesh)
	var nose := BoxMesh.new()
	nose.size = Vector3(0.16, 0.12, 0.22)
	nose.material = material
	var nose_mesh := MeshInstance3D.new()
	nose_mesh.mesh = nose
	nose_mesh.position = Vector3(0.0, float(profile["eye_height"]) - 0.05, -BODY_RADIUS - 0.08)
	_body.add_child(nose_mesh)
