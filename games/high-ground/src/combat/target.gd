class_name Target
extends CharacterBody3D
## One harmless test block. It walks toward the goal it is given, slides along solid geometry, stays on the
## ground and never attacks. Damage that brings its health to zero destroys it exactly once. `Targets`
## owns spawning, goals and the destruction count.

signal destroyed(target: Target)

const SLIDE_PASSES := 3
const AIM_HEIGHT := 0.6  ## height of the block's centre, where shots are aimed
const FLASH_TIME := 0.1
const BASE_COLOR := Color(0.78, 0.27, 0.35, 1)

var spawn_order := 0
var hp := 3
var speed := 2.0
var stop_distance := 1.3  ## it stops this far from its goal
var dead := false

var _flash := 0.0
var _material := StandardMaterial3D.new()

@onready var _mesh: MeshInstance3D = $Mesh


func _ready() -> void:
	_material.albedo_color = BASE_COLOR
	_material.roughness = 0.8
	_mesh.material_override = _material


func configure(data: Dictionary, order: int) -> void:
	spawn_order = order
	hp = int(data.get("hp", hp))
	speed = float(data.get("speed", speed))
	stop_distance = float(data.get("stop_distance", stop_distance))


## The world point shots are aimed at.
func aim_point() -> Vector3:
	return global_position + Vector3(0.0, AIM_HEIGHT, 0.0)


## Apply damage. Returns true only for the hit that destroys the block; later hits do nothing.
func take_damage(amount: int) -> bool:
	if dead or amount <= 0:
		return false
	hp -= amount
	_flash = FLASH_TIME
	if hp > 0:
		return false
	dead = true
	hide()
	collision_layer = 0
	destroyed.emit(self)
	return true


## Advance by `delta` toward `goal` (a Vector3, or null to stand still).
func step(delta: float, goal: Variant) -> void:
	if dead:
		return
	if goal != null:
		var to_goal: Vector3 = goal - global_position
		to_goal.y = 0.0
		if to_goal.length() > stop_distance:
			_slide(to_goal.normalized() * speed * delta)
	_flash = maxf(_flash - delta, 0.0)
	_material.albedo_color = BASE_COLOR.lerp(Color.WHITE, _flash / FLASH_TIME)


# Move along the floor, sliding along whatever it meets. A block cannot climb: it keeps its ground height.
func _slide(motion: Vector3) -> void:
	for _pass in SLIDE_PASSES:
		if motion.length_squared() < 0.000001:
			break
		var collision := move_and_collide(motion)
		if collision == null:
			break
		var normal := collision.get_normal()
		normal.y = 0.0
		if normal.length_squared() < 0.0001:
			break
		motion = collision.get_remainder().slide(normal.normalized())
		motion.y = 0.0
	global_position.y = 0.0
