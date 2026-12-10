class_name Player
extends CharacterBody3D
## The hero body: reads input, steps PlayerMotor and Sword, moves on the z = 0 play plane, and
## resolves strikes and hazards (src/combat/). Grey capsule stand-in until the knight (P9): it greys
## out while dodging and blinks after a hit; a pale slab shows the sword's active frames.

signal health_changed(points: int, max_points: int)
signal died

const PLANE_Z := 0.0
const BLINK := 0.08
const GROUP := "hero"
## Collision layers: 1 world, 2 hero, 3 enemies. The hero and enemies collide only with the world.
const LAYER_HERO := 2
## How far past the hurtbox side a wall still counts as touching (wall cling, wall jump).
const WALL_REACH := 0.12
## How far a hazard must be for a standing spot to count as the last safe ledge.
const SAFE_MARGIN := 0.6

var motor := PlayerMotor.new()
var sword := Sword.new()
var health: Health
## Where spikes return the hero: the last spot stood on with ground under both feet and no hazard near.
var last_safe := Vector3.INF
## The side a wall touches the hero on this frame (-1 left, 1 right, 0 none); tests read it.
var wall_side := 0
## -1 faces left, 1 faces right; the camera leads in this direction.
var facing: int:
	get:
		return motor.facing
	set(value):
		motor.facing = value

var _hurtbox_size := Vector2(0.8, 1.8)
var _jump_was_held := false
var _dodge_was_held := false
var _attack_was_held := false
var _hitstop := 0.0
var _hurt_blink := 0.0
var _material: StandardMaterial3D
var _slash: MeshInstance3D
var _slash_mesh: BoxMesh
var _display: HealthDisplay

@onready var _mesh: MeshInstance3D = $Mesh
@onready var _nose: Node3D = $Nose


func _ready() -> void:
	Controls.ensure()
	add_to_group(GROUP)
	collision_layer = LAYER_HERO
	collision_mask = 1
	axis_lock_linear_z = true
	position.z = PLANE_Z
	var data := PlayerMotor.load_data()
	health = Health.new(int(data["max_health"]))
	_hurtbox_size = Vector2(data["hurtbox_width"], data["hurtbox_height"])
	_material = StandardMaterial3D.new()
	_mesh.material_override = _material
	_build_slash()
	_display = HealthDisplay.new()
	add_child(_display)
	health_changed.connect(_display.show_health)
	health_changed.emit(health.points, health.max_points)


func _physics_process(delta: float) -> void:
	var move := Input.get_axis(Controls.MOVE_LEFT, Controls.MOVE_RIGHT)
	var aim := Input.get_axis(Controls.AIM_DOWN, Controls.AIM_UP)
	var jump_held := Input.is_action_pressed(Controls.JUMP)
	var dodge_held := Input.is_action_pressed(Controls.DODGE)
	var attack_held := Input.is_action_pressed(Controls.ATTACK)
	var jump_pressed := jump_held and not _jump_was_held
	var dodge_pressed := dodge_held and not _dodge_was_held
	var attack_pressed := attack_held and not _attack_was_held
	_jump_was_held = jump_held
	_dodge_was_held = dodge_held
	_attack_was_held = attack_held
	_hurt_blink = maxf(_hurt_blink - delta, 0.0)
	if attack_pressed and not motor.is_stunned():
		sword.press()

	if _hitstop > 0.0:
		_hitstop -= delta
		_update_look()
		return

	var on_floor := is_on_floor()
	motor.wall_jump_enabled = Abilities.has(Abilities.WALL_JUMP)
	wall_side = 0 if on_floor else _touching_wall(move)
	motor.velocity = Vector2(velocity.x, velocity.y)
	motor.step(move, jump_pressed, jump_held, dodge_pressed, on_floor, delta, wall_side)
	if motor.is_dodging() or motor.is_stunned():
		sword.cancel(motor.is_stunned())
	else:
		sword.step(delta, aim, on_floor, motor.facing)
	_sync_velocity()
	move_and_slide()
	position.z = PLANE_Z
	_resolve_combat()
	_update_look()


func is_invulnerable() -> bool:
	return motor.is_invulnerable()


func center() -> Vector2:
	return Vector2(position.x, position.y)


func hurt_rect() -> Rect2:
	return Rect2(center() - _hurtbox_size * 0.5, _hurtbox_size)


## A blow from something at `from_x`; ignored while invulnerable (dodge or recent hit).
## `to_safe` (spikes): instead of knockback, the hero is put back on the last safe ledge.
func take_damage(amount: int, from_x: float, to_safe := false) -> void:
	if motor.is_invulnerable() or health.is_dead():
		return
	var away := signf(position.x - from_x)
	motor.hurt(int(away) if away != 0.0 else -motor.facing)
	sword.cancel(true)
	_hurt_blink = motor.hurt_iframes
	var emptied := health.damage(amount)
	if to_safe and not emptied and last_safe != Vector3.INF:
		position = last_safe
		motor.velocity = Vector2.ZERO
	_sync_velocity()
	health_changed.emit(health.points, health.max_points)
	if emptied:
		died.emit()


## Full health again (resting at a shrine).
func restore() -> void:
	health.refill()
	health_changed.emit(health.points, health.max_points)


## Put the hero back at `at` with full health (ShrineLoop picks the shrine).
func respawn(at: Vector3) -> void:
	position = at
	motor.reset()
	sword.cancel(true)
	velocity = Vector3.ZERO
	_hitstop = 0.0
	_hurt_blink = 0.0
	last_safe = at
	restore()


func _resolve_combat() -> void:
	var bounced := false
	if sword.is_active():
		var result := Combat.strike(sword, center(), get_tree().get_nodes_in_group(Combat.TARGETS))
		if result["pogo"]:
			motor.pogo(sword.pogo_height)
			_sync_velocity()
			bounced = true
		elif result["hits"] > 0 or result["blocked"] > 0:
			if sword.dir == Sword.Dir.SIDE:
				var push := sword.block_recoil_speed if result["blocked"] > 0 else sword.recoil_speed
				motor.recoil(-sword.facing * push)
				_sync_velocity()
			_hitstop = sword.hitstop
	if bounced:
		return
	var hazards := get_tree().get_nodes_in_group(Combat.HAZARDS)
	var hit := Combat.hazard_hit(hurt_rect(), hazards)
	if not hit.is_empty():
		take_damage(hit["damage"], hit["from_x"], hit["return"])
	elif is_on_floor() and _safe_here(hazards):
		last_safe = position


## Ground under both feet and no hazard body within SAFE_MARGIN.
func _safe_here(hazards: Array) -> bool:
	var near := hurt_rect().grow(SAFE_MARGIN)
	for h: Object in hazards:
		if near.intersects(h.hazard_rect()):
			return false
	var space := get_world_3d().direct_space_state
	var feet := position.y - _hurtbox_size.y * 0.5
	for dx: float in [-_hurtbox_size.x * 0.45, _hurtbox_size.x * 0.45]:
		var q := PhysicsRayQueryParameters3D.create(
			Vector3(position.x + dx, feet + 0.2, 0.0), Vector3(position.x + dx, feet - 0.3, 0.0), 1)
		if space.intersect_ray(q).is_empty():
			return false
	return true


## A wall beside the hero at chest and knee height; the side held toward is checked first.
func _touching_wall(move: float) -> int:
	var space := get_world_3d().direct_space_state
	var first := 1 if move > 0.0 else (-1 if move < 0.0 else motor.facing)
	for side: int in [first, -first]:
		var touching := true
		for dy: float in [0.5, -0.5]:
			var from := Vector3(position.x, position.y + dy, 0.0)
			var to := from + Vector3(side * (_hurtbox_size.x * 0.5 + WALL_REACH), 0.0, 0.0)
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty():
				touching = false
				break
		if touching:
			return side
	return 0


func _sync_velocity() -> void:
	velocity = Vector3(motor.velocity.x, motor.velocity.y, 0.0)


func _build_slash() -> void:
	_slash_mesh = BoxMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 1.0, 0.95, 0.55)
	_slash_mesh.material = m
	_slash = MeshInstance3D.new()
	_slash.mesh = _slash_mesh
	_slash.top_level = true
	_slash.visible = false
	add_child(_slash)


func _update_look() -> void:
	_nose.position.x = 0.35 * motor.facing
	var tint := Color(0.62, 0.62, 0.64)
	if motor.is_dodging():
		tint = Color(0.85, 0.85, 0.9)
	elif motor.is_clinging():
		tint = Color(0.55, 0.6, 0.7)
	_material.albedo_color = tint
	_mesh.visible = _hurt_blink <= 0.0 or int(_hurt_blink / BLINK) % 2 == 0
	_slash.visible = sword.is_active()
	if _slash.visible:
		var box := sword.hitbox(center())
		_slash_mesh.size = Vector3(box.size.x, box.size.y, 0.1)
		_slash.global_position = Vector3(box.get_center().x, box.get_center().y, 0.6)
