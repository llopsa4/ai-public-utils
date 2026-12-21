class_name Robot
extends CharacterBody3D
## One hover robot: a floating body that slides along solid geometry, dashes with its own cooldown, and
## shows its facing, selection and propulsion with primitive cues. The squad drives it by calling
## `step()`, so a test can advance it with an exact delta. Forward is -Z; `heading` is the world
## direction it faces.

const DATA_PATH := "res://data/robots.json"
const ScrapRig := preload("res://src/squad/scrap_rig.gd")
const SCRAP_CHASSIS := {
	"booster_trike": ScrapRig.Kind.TRIKE,
	"split_tail_interceptor": ScrapRig.Kind.INTERCEPTOR,
}
const SLIDE_PASSES := 3
## A posted robot fires only within 45 degrees either side of its post direction (a 90-degree cone).
const POST_HALF_ANGLE := deg_to_rad(45.0)
const TRANSIT_SPEED := 8.0  ## m/s along the boost path between the ground and a perch
const TRANSIT_CLEARANCE := 0.9  ## how far above the perch top the boost path travels

signal transit_finished(robot: Robot)

static var _data: Dictionary = {}

var variant_id := "balanced"
var variant_name := "Balanced"
var slot := -1  ## roster slot index, 0-based; -1 while unassigned
var heading := Vector3(-1, 0, -1).normalized()

var move_speed := 5.0
var dash_speed := 15.0
var dash_time := 0.25
var dash_cooldown := 1.5  ## seconds; an individual upgrade may shorten it
var cooldown_left := 0.0
var dash_left := 0.0
var dash_dir := Vector3.ZERO

## A posted or transitioning robot ignores movement and dash commands. `posted` is true once the robot
## holds a ground post or has settled on a perch; `transitioning` is true during a perch ascent or a
## recall descent. `post_direction` is the horizontal aim of the post (zero when there is none, including
## during a descent). `perch` is the perch it holds or is travelling to or from.
var posted := false
var transitioning := false
var post_direction := Vector3.ZERO
var perch: Perch = null

## The live weapon and dash settings: the variant's base values with the earned upgrade effects applied.
var weapon_range := 8.0
var damage := 1
var shot_interval := 0.5
## The variant's own values, and the effects (`stat` with `add` and/or `scale`) applied on top of them.
var base_range := 8.0
var base_damage := 1
var base_shot_interval := 0.5
var base_dash_cooldown := 1.5
var upgrade_effects: Array[Dictionary] = []

var _move_dir := Vector3.ZERO
var _time := 0.0
var _transit_path: Array[Vector3] = []
var _transit_index := 0
var _descending := false
var _chassis_key := ""
var _applied_chassis := ""
var _scrap_chassis: ScrapRig

@onready var _visual: Node3D = $Visual
@onready var _plumes: Array[Node3D] = [$Visual/LeftPlume, $Visual/RightPlume]
@onready var _select_ring: Node3D = $SelectRing
@onready var _squad_ring: Node3D = $SquadRing
@onready var _label: Label3D = $SlotLabel


static func load_data() -> Dictionary:
	if _data.is_empty():
		var file := FileAccess.open(DATA_PATH, FileAccess.READ)
		_data = JSON.parse_string(file.get_as_text()) if file != null else {}
	return _data


func _ready() -> void:
	_label.text = str(slot + 1) if slot >= 0 else ""
	_face(heading)
	_refresh_chassis()


## Apply a variant's tuning from data/robots.json. Returns false for an unknown variant.
func configure(id: String) -> bool:
	var data := load_data()
	var variants: Dictionary = data.get("variants", {})
	if not variants.has(id):
		return false
	var movement: Dictionary = data.get("movement", {})
	variant_id = id
	move_speed = movement.get("speed", move_speed)
	dash_speed = movement.get("dash_speed", dash_speed)
	dash_time = movement.get("dash_time", dash_time)
	var variant: Dictionary = variants[id]
	variant_name = variant.get("name", id)
	_chassis_key = variant.get("chassis", "")
	base_range = variant.get("range", base_range)
	base_damage = int(variant.get("damage", base_damage))
	base_shot_interval = variant.get("shot_interval", base_shot_interval)
	base_dash_cooldown = movement.get("dash_cooldown", base_dash_cooldown)
	upgrade_effects.clear()
	_apply_effects()
	_refresh_chassis()
	return true


func _refresh_chassis() -> void:
	if _visual == null or _chassis_key == _applied_chassis:
		return
	if _scrap_chassis != null:
		_scrap_chassis.get_parent().remove_child(_scrap_chassis)
		_scrap_chassis.queue_free()
		_scrap_chassis = null

	_applied_chassis = _chassis_key
	var use_scrap := SCRAP_CHASSIS.has(_chassis_key)
	for child in _visual.get_children():
		(child as Node3D).visible = not use_scrap
	if not use_scrap:
		return
	var kind: ScrapRig.Kind = SCRAP_CHASSIS[_chassis_key]
	_scrap_chassis = ScrapRig.new()
	_scrap_chassis.name = "ScrapChassis"
	_scrap_chassis.build(_visual, kind)
	# The trike takes position from the grounded body and yaw from the visual pivot.
	var chassis_parent: Node3D = self if kind == ScrapRig.Kind.TRIKE else _visual
	chassis_parent.add_child(_scrap_chassis)


## Replace the earned upgrade effects and recompute the live settings from the variant's base values. A
## `damage` or `range` effect has an `add`; a `shot_interval` or `dash_cooldown` effect has a `scale`.
func set_upgrades(effects: Array) -> void:
	upgrade_effects.clear()
	for effect in effects:
		upgrade_effects.append(effect)
	_apply_effects()


## Return to a fresh robot of `id` standing at `world_position` facing `facing`: no post, perch, dash,
## cooldown or movement, and the variant's own tuning. The run controller uses it on a restart.
func reset_to(id: String, world_position: Vector3, facing: Vector3) -> void:
	configure(id)
	posted = false
	transitioning = false
	post_direction = Vector3.ZERO
	perch = null
	_descending = false
	_transit_path.clear()
	_transit_index = 0
	cooldown_left = 0.0
	dash_left = 0.0
	dash_dir = Vector3.ZERO
	_move_dir = Vector3.ZERO
	velocity = Vector3.ZERO
	heading = facing
	global_position = Vector3(world_position.x, 0.0, world_position.z)
	_face(heading)
	if _scrap_chassis != null:
		_scrap_chassis.animate(0.0, velocity, false, false, false)


func _apply_effects() -> void:
	weapon_range = _stat(base_range, "range")
	damage = int(roundf(_stat(float(base_damage), "damage")))
	shot_interval = _stat(base_shot_interval, "shot_interval")
	dash_cooldown = _stat(base_dash_cooldown, "dash_cooldown")


# One stat: the base plus every `add`, times every `scale`, among the effects that name it.
func _stat(base: float, stat: String) -> float:
	var added := 0.0
	var scaled := 1.0
	for effect in upgrade_effects:
		if effect.get("stat", "") == stat:
			added += float(effect.get("add", 0.0))
			scaled *= float(effect.get("scale", 1.0))
	return snappedf((base + added) * scaled, 0.0001)


func set_slot(index: int) -> void:
	slot = index
	if _label != null:
		_label.text = str(index + 1)


## Show this robot as the active one, and whether squad mode is on (dim ring on the others).
func set_selection(active: bool, squad_mode: bool) -> void:
	_select_ring.visible = active
	_squad_ring.visible = squad_mode and not active and is_mobile()


func is_mobile() -> bool:
	return not posted and not transitioning


func is_dashing() -> bool:
	return dash_left > 0.0


func dash_ready() -> bool:
	return is_mobile() and not is_dashing() and cooldown_left <= 0.0


## World-space direction to move this step; the length is clamped to 1. Ignored while not mobile.
func set_move_direction(direction: Vector3) -> void:
	direction.y = 0.0
	_move_dir = direction.limit_length(1.0) if is_mobile() else Vector3.ZERO


## Start a dash along `direction`, or along the last heading when it has no length. Returns whether it
## started. The cooldown runs from the start of the dash.
func try_dash(direction: Vector3) -> bool:
	if not dash_ready():
		return false
	direction.y = 0.0
	dash_dir = direction.normalized() if direction.length_squared() > 0.0001 else heading
	dash_left = dash_time
	cooldown_left = dash_cooldown
	_face(dash_dir)
	return true


## Hold the current ground position, aimed along `direction` (the last heading when it has no length).
## Returns false unless the robot is mobile. A dash in progress is dropped.
func post_here(direction: Vector3) -> bool:
	if not is_mobile():
		return false
	_begin_post(direction)
	posted = true
	return true


## Boost up to a perch this robot has reserved, then settle there aimed along `direction`. Returns
## false unless the robot is mobile and holds the perch's reservation.
func begin_ascent(target: Perch, direction: Vector3) -> bool:
	if not is_mobile() or target == null or target.reserved_by != self:
		return false
	_begin_post(direction)
	perch = target
	transitioning = true
	_descending = false
	var landing := target.slot_position()
	var height := landing.y + TRANSIT_CLEARANCE
	var start := global_position
	_transit_path = [Vector3(start.x, height, start.z), Vector3(landing.x, height, landing.z), landing]
	_transit_index = 0
	return true


## Recall from a post. A ground post clears at once; a perched robot descends to the perch's ground
## landing point and becomes mobile there. Returns false unless the robot is posted and settled.
func recall() -> bool:
	if not posted or transitioning:
		return false
	posted = false
	post_direction = Vector3.ZERO
	if perch == null:
		return true
	transitioning = true
	_descending = true
	var height := perch.slot_position().y + TRANSIT_CLEARANCE
	var landing := perch.ground_landing()
	var start := global_position
	_transit_path = [Vector3(start.x, height, start.z), Vector3(landing.x, height, landing.z), landing]
	_transit_index = 0
	return true


## True while the robot holds a settled post on a perch.
func is_elevated() -> bool:
	return posted and perch != null


## The horizontal direction the post faces, or zero without a settled post.
func aim_direction() -> Vector3:
	return post_direction if posted else Vector3.ZERO


## Whether the post allows a shot along the horizontal `direction`. A transitioning robot cannot fire, a
## posted one only inside its cone, and any other robot in every direction.
func can_aim_at(direction: Vector3) -> bool:
	if transitioning:
		return false
	if not posted:
		return true
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return true
	return absf(post_direction.angle_to(direction)) <= POST_HALF_ANGLE + 0.0001


func step(delta: float) -> void:
	_time += delta
	cooldown_left = maxf(cooldown_left - delta, 0.0)
	var before := global_position
	if transitioning:
		_advance_transit(delta)
	else:
		_move(delta)
	# Keep the speed actually achieved, so a robot pushed against a wall stops showing thrust.
	velocity = (global_position - before) / delta if delta > 0.0 else Vector3.ZERO
	_animate(delta)


func _move(delta: float) -> void:
	var motion := Vector3.ZERO
	if is_dashing():
		# A dash covers exactly dash_speed x dash_time, whatever the frame length.
		var dash_step := minf(delta, dash_left)
		motion = dash_dir * dash_speed * dash_step
		dash_left = maxf(dash_left - dash_step, 0.0)
		if dash_left < 0.0001:
			dash_left = 0.0
	elif is_mobile():
		motion = _move_dir * move_speed * delta
		if _move_dir.length_squared() > 0.0001:
			heading = _move_dir.normalized()
	_slide(motion)


func _begin_post(direction: Vector3) -> void:
	direction.y = 0.0
	post_direction = direction.normalized() if direction.length_squared() > 0.0001 else heading
	heading = post_direction
	dash_left = 0.0
	_move_dir = Vector3.ZERO
	_face(heading)


# Follow the boost path at a fixed speed, straight through the air (it does not collide), whatever the
# frame length. The path rises clear of the perch, crosses over it and then drops to the end point.
func _advance_transit(delta: float) -> void:
	var remaining := TRANSIT_SPEED * delta
	while remaining > 0.0 and _transit_index < _transit_path.size():
		var to_target := _transit_path[_transit_index] - global_position
		var distance := to_target.length()
		if distance <= remaining:
			global_position = _transit_path[_transit_index]
			remaining -= distance
			_transit_index += 1
		else:
			global_position += to_target / distance * remaining
			remaining = 0.0
	if _transit_index >= _transit_path.size():
		_finish_transit()


func _finish_transit() -> void:
	transitioning = false
	_transit_path.clear()
	if _descending:
		global_position.y = 0.0
		perch.release(self)
		perch = null
		_descending = false
	else:
		posted = true
	transit_finished.emit(self)


# Move by `motion` along the floor, sliding along whatever it meets. Done by hand so the distance
# follows the given delta, in or out of a physics frame.
func _slide(motion: Vector3) -> void:
	for _pass in SLIDE_PASSES:
		if motion.length_squared() < 0.000001:
			return
		var collision := move_and_collide(motion)
		if collision == null:
			return
		var normal := collision.get_normal()
		normal.y = 0.0
		if normal.length_squared() < 0.0001:
			return
		motion = collision.get_remainder().slide(normal.normalized())
		motion.y = 0.0
	global_position.y = 0.0


func _animate(delta: float) -> void:
	if _visual == null:
		return
	_face(heading, delta)
	var thrust := 0.0
	if is_dashing() or transitioning:
		thrust = 2.0
	elif velocity.length_squared() > 0.01:
		thrust = 1.0
	for plume in _plumes:
		var target := 0.3 + 0.35 * thrust
		plume.scale.y = lerpf(plume.scale.y, target, minf(delta * 20.0, 1.0))
	# Lean toward the motion, and bob a little so the hover reads from the game camera.
	var ground_speed := Vector2(velocity.x, velocity.z).length()
	var lean := clampf(ground_speed / dash_speed, 0.0, 1.0) * 0.28
	_visual.rotation.x = lerpf(_visual.rotation.x, -lean, minf(delta * 12.0, 1.0))
	_visual.position.y = sin(_time * 3.0 + float(slot) * 1.7) * 0.04
	if _scrap_chassis != null:
		_scrap_chassis.animate(delta, velocity, is_dashing(), transitioning, posted)


func _face(direction: Vector3, delta := -1.0) -> void:
	if _visual == null or direction.length_squared() < 0.0001:
		return
	var target := atan2(-direction.x, -direction.z)
	_visual.rotation.y = target if delta < 0.0 else lerp_angle(_visual.rotation.y, target, minf(delta * 16.0, 1.0))
