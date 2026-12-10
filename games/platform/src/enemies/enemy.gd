class_name Enemy
extends CharacterBody3D
## Shared enemy body: health, hit flash, strike target (group Combat.TARGETS) and hero hazard (group
## Combat.HAZARDS). `position` is the body's centre on the play plane. Each type keeps its decisions
## in `think()`, which reads only its own fields and the hero's centre, so tests can call it without
## a scene. Stats: data/enemies.json, merged with the placement entry (e.g. "range").

signal slain(enemy: Enemy)

const DATA_PATH := "res://data/enemies.json"
const LAYER_ENEMY := 4
const GRAVITY := 40.0
const FLASH_TIME := 0.1
const FAR := Vector2(1e6, 1e6)

## The enemy type key in data/enemies.json; the world pays currency by it.
var kind: String
var data: Dictionary
var size: Vector2
var health: Health
var pogo_able := true
var contact_damage: int
var attack_damage: int
var spawn: Vector2
var facing := 1
var defeated := false
## Strikes that landed; tests read it.
var hits := 0

var _flash := 0.0
var _blocked_flash := 0.0
var _material: StandardMaterial3D
var _look: Node3D


static func load_type(type_name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))[type_name]


## `base` is the floor point under a walker, or the centre of a flyer.
func _init(type_name: String, base: Vector2, extra: Dictionary = {}) -> void:
	kind = type_name
	data = load_type(type_name)
	data.merge(extra, true)
	size = Vector2(data["size"][0], data["size"][1])
	health = Health.new(int(data["health"]))
	contact_damage = int(data["contact_damage"])
	attack_damage = int(data.get("attack_damage", 0))
	facing = int(data.get("facing", -1))
	spawn = base if data.get("flies", false) else base + Vector2(0.0, size.y * 0.5)
	position = Vector3(spawn.x, spawn.y, 0.0)


func _ready() -> void:
	add_to_group(Combat.TARGETS)
	add_to_group(Combat.HAZARDS)
	collision_layer = LAYER_ENEMY
	collision_mask = 0 if data.get("flies", false) else 1
	axis_lock_linear_z = true
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, size.y, 0.8)
	shape.shape = box
	add_child(shape)
	_material = StandardMaterial3D.new()
	_look = Node3D.new()
	add_child(_look)
	_build_look()


func center() -> Vector2:
	return Vector2(position.x, position.y)


func combat_rect() -> Rect2:
	return Rect2(center() - size * 0.5, size)


func hazard_rect() -> Rect2:
	return combat_rect()


## The active part of an attack; empty when not attacking.
func attack_rect() -> Rect2:
	return Rect2()


## Telegraph shown before an attack; tests and looks read it.
func is_telegraphing() -> bool:
	return false


func take_strike(direction: Vector2, damage: int, origin: Vector2) -> bool:
	if defeated:
		return false
	if blocks(direction, origin):
		_blocked_flash = FLASH_TIME
		return false
	hits += 1
	_flash = FLASH_TIME
	_on_struck(direction)
	if health.damage(damage):
		defeat()
	return true


## True when this blow is stopped (shield sentinel).
func blocks(_direction: Vector2, _origin: Vector2) -> bool:
	return false


func defeat() -> void:
	set_down()
	slain.emit(self)


## Out of the fight without paying or unlocking anything (a saved boss loading as beaten).
func set_down() -> void:
	defeated = true
	remove_from_group(Combat.TARGETS)
	remove_from_group(Combat.HAZARDS)
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED


## Bosses stay down once beaten and their defeat is saved.
func is_boss() -> bool:
	return false


## Name of this enemy in a save: the placement's "id", else its type.
func save_id() -> String:
	return str(data.get("id", kind))


## Back to the spawn with full health (shrine rest or the hero dying).
func reset() -> void:
	defeated = false
	health.refill()
	position = Vector3(spawn.x, spawn.y, 0.0)
	velocity = Vector3.ZERO
	facing = int(data.get("facing", -1))
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	add_to_group(Combat.TARGETS)
	add_to_group(Combat.HAZARDS)
	_on_reset()


func _physics_process(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	_blocked_flash = maxf(_blocked_flash - delta, 0.0)
	var hero := get_tree().get_first_node_in_group(Player.GROUP) as Player
	_act(delta, hero.center() if hero != null else FAR)
	position.z = 0.0
	_update_look()


# --- For each type ---------------------------------------------------------------------------

func _act(_delta: float, _hero: Vector2) -> void:
	pass


func _on_struck(_direction: Vector2) -> void:
	pass


func _on_reset() -> void:
	pass


func _build_look() -> void:
	pass


func _base_color() -> Color:
	return Color(0.5, 0.5, 0.5)


# --- Shared helpers --------------------------------------------------------------------------

## Is the hero within the aggro box (horizontal range, vertical tolerance)?
func _aware_of(hero: Vector2) -> bool:
	var to := hero - center()
	return absf(to.x) < float(data["aggro_range"]) and absf(to.y) < float(data["aggro_height"])


## Patrol turn: past the placement's "range" from the spawn while walking away.
func _beyond_range() -> bool:
	var r: float = data.get("range", 0.0)
	return r > 0.0 and (center().x - spawn.x) * facing > r


## A walker steps: x velocity from its decision, gravity, slide along the world.
func _walk(vx: float, delta: float) -> void:
	velocity.x = vx
	velocity.y = 0.0 if is_on_floor() else maxf(velocity.y - GRAVITY * delta, -24.0)
	move_and_slide()


## A wall or a drop ahead in the facing direction.
func _blocked_ahead() -> bool:
	if not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	var front := position.x + facing * (size.x * 0.5 + 0.15)
	var feet := position.y - size.y * 0.5
	var wall := PhysicsRayQueryParameters3D.create(position, Vector3(front + facing * 0.1, position.y, 0.0), 1)
	if not space.intersect_ray(wall).is_empty():
		return true
	var drop := PhysicsRayQueryParameters3D.create(Vector3(front, feet + 0.3, 0.0), Vector3(front, feet - 0.6, 0.0), 1)
	return space.intersect_ray(drop).is_empty()


func _part(box: Vector3, at: Vector3, parent: Node3D = null, material: Material = null) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = box
	mesh.mesh = b
	mesh.material_override = material if material != null else _material
	mesh.position = at
	(parent if parent != null else _look).add_child(mesh)
	return mesh


func _update_look() -> void:
	_look.scale.x = facing
	var c := _base_color()
	if is_telegraphing():
		c = Color(0.95, 0.45, 0.15)
	if _blocked_flash > 0.0:
		c = Color(0.6, 0.75, 1.0)
	if _flash > 0.0:
		c = Color(1.0, 1.0, 1.0)
	_material.albedo_color = c
	_material.emission_enabled = is_telegraphing()
	_material.emission = Color(0.9, 0.3, 0.05)
