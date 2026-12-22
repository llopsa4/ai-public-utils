class_name Enemy
extends CharacterBody3D
## Shared enemy body: health, hit flash, strike target (group Combat.TARGETS) and hero hazard (group
## Combat.HAZARDS). Looks: an EnemyView with the type's model, posed from `view_pose()`. `position` is the body's centre on the play plane. Each type keeps its decisions
## in `think()`, which reads only its own fields and the hero's centre, so tests can call it without
## a scene. Stats: data/enemies.json, merged with the placement entry (e.g. "range").

signal slain(enemy: Enemy)

const DATA_PATH := "res://data/enemies.json"
const LAYER_ENEMY := 4
const GRAVITY := 40.0
const FLASH_TIME := 0.1
const FAR := Vector2(1e6, 1e6)
## How long a flinch shows the hurt clip.
const HURT_TIME := 0.3
const TELEGRAPH_TINT := Color(1.0, 0.45, 0.1, 0.45)
const HIT_TINT := Color(1.0, 1.0, 1.0, 0.65)
const BLOCK_TINT := Color(0.6, 0.75, 1.0, 0.5)

## The enemy type key in data/enemies.json; the world pays currency by it.
var kind: String
var data: Dictionary
var size: Vector2
var health: Health
## Health in data/enemies.json; the difficulty scales it (DESIGN §15).
var base_health: int
var pogo_able := true
var contact_damage: int
var attack_damage: int
var spawn: Vector2
var facing := 1
var defeated := false
## Strikes that landed; tests read it.
var hits := 0
var view: EnemyView

var _flash := 0.0
var _was_telegraphing := false
var _blocked_flash := 0.0
var _hurt := 0.0


static func load_type(type_name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))[type_name]


## `base` is the floor point under a walker, or the centre of a flyer.
func _init(type_name: String, base: Vector2, extra: Dictionary = {}) -> void:
	kind = type_name
	data = load_type(type_name)
	data.merge(extra, true)
	size = Vector2(data["size"][0], data["size"][1])
	base_health = int(data["health"])
	health = Health.new(Difficulty.enemy_health(base_health))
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
	# "model" borrows another type's model until this one has its own.
	view = EnemyView.new(str(data.get("model", kind)))
	# Walker models stand on the floor; the bat's is centred like its body.
	view.position.y = 0.0 if data.get("flies", false) else -size.y * 0.5
	add_child(view)
	_update_look(0.0)


func _enter_tree() -> void:
	if not Difficulty.events.changed.is_connected(_on_difficulty_changed):
		Difficulty.events.changed.connect(_on_difficulty_changed)


func _exit_tree() -> void:
	if Difficulty.events.changed.is_connected(_on_difficulty_changed):
		Difficulty.events.changed.disconnect(_on_difficulty_changed)


## A preset change applies at once: the new maximum, and the health left kept in proportion (rounded
## up, so a change never defeats anything).
func _on_difficulty_changed(_preset: String) -> void:
	var old_max := health.max_points
	health.max_points = Difficulty.enemy_health(base_health)
	if health.points >= old_max:
		health.points = health.max_points
	elif health.points > 0:
		health.points = clampi(ceili(float(health.points) * health.max_points / old_max - 0.0001), 1, health.max_points)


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
	if _flinches():
		_hurt = HURT_TIME
	if health.damage(damage):
		defeat()
	return true


## True when this blow is stopped (shield sentinel).
func blocks(_direction: Vector2, _origin: Vector2) -> bool:
	return false


func defeat() -> void:
	if view != null and view.is_inside_tree():
		view.leave_corpse()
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


## In a fight to the finish with the hero (a boss from waking until it is defeated or reset); the
## boss music plays while this is true.
func fighting() -> bool:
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
	_was_telegraphing = false
	_flash = 0.0
	_blocked_flash = 0.0
	_hurt = 0.0
	process_mode = Node.PROCESS_MODE_INHERIT
	add_to_group(Combat.TARGETS)
	add_to_group(Combat.HAZARDS)
	_on_reset()


func _physics_process(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	_blocked_flash = maxf(_blocked_flash - delta, 0.0)
	_hurt = maxf(_hurt - delta, 0.0)
	var hero := get_tree().get_first_node_in_group(Player.GROUP) as Player
	_act(delta, hero.center() if hero != null else FAR)
	var telegraphing := is_telegraphing()
	if telegraphing and not _was_telegraphing:
		Sfx.emit(self, "telegraph", center())
	_was_telegraphing = telegraphing
	position.z = 0.0
	_update_look(delta)


## The clip for the current state: [clip, at]. `at` 0..1 holds the clip at that point (state
## timers drive attacks); a negative `at` loops it at -at times normal speed.
func view_pose() -> Array:
	return [&"idle", -1.0]


## The overlay colour now: hit white over block blue over the orange telegraph; alpha 0 = none.
func view_tint() -> Color:
	if _flash > 0.0:
		return HIT_TINT
	if _blocked_flash > 0.0:
		return BLOCK_TINT
	if is_telegraphing():
		return TELEGRAPH_TINT
	return Color(0, 0, 0, 0)


## Is the hurt clip showing (a flinch, never over a windup or an attack)?
func flinching() -> bool:
	return _hurt > 0.0 and not is_telegraphing() and not attack_rect().has_area()


# --- For each type ---------------------------------------------------------------------------

func _act(_delta: float, _hero: Vector2) -> void:
	pass


func _on_struck(_direction: Vector2) -> void:
	pass


func _on_reset() -> void:
	pass


## Does a landed blow show the hurt clip? Called after `_on_struck`.
func _flinches() -> bool:
	return true


# --- Shared helpers --------------------------------------------------------------------------

## Is the hero within the aggro box (horizontal range, vertical tolerance)?
func _aware_of(hero: Vector2) -> bool:
	var to := hero - center()
	return absf(to.x) < float(data["aggro_range"]) and absf(to.y) < float(data["aggro_height"])


## Is his middle on the screen? Those who strike from afar only notice a hero, and only start an
## attack, while the player can see them: the camera shows less behind the hero than ahead, and stops
## at the edge of the hero's room.
func _in_view() -> bool:
	var cam := get_viewport().get_camera_3d() as SideCamera
	return cam == null or cam.view_rect().has_point(center())


## Patrol turn: past the placement's "range" from the spawn while walking away.
func _beyond_range() -> bool:
	var r: float = data.get("range", 0.0)
	return r > 0.0 and (center().x - spawn.x) * facing > r


## Loop rate for walking: the move clip at the walk speed, idle when standing.
func _walk_pose(speed: float) -> Array:
	var rate := absf(velocity.x) / speed
	return [&"move", -maxf(rate, 0.5)] if rate > 0.1 else [&"idle", -1.0]


## How far a state timer counting down from `total` has run, 0..1.
static func _ran(time_left: float, total: float) -> float:
	return clampf(1.0 - time_left / total, 0.0, 1.0) if total > 0.0 else 1.0


## A walker steps: x velocity from its decision, gravity, slide along the world.
func _walk(vx: float, delta: float) -> void:
	velocity.x = vx
	velocity.y = 0.0 if is_on_floor() else maxf(velocity.y - GRAVITY * delta, -24.0)
	move_and_slide()


## Metres from `from` toward `to` before the world gets in the way.
func _open_distance(from: Vector2, to: Vector2) -> float:
	var wall := get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(Vector3(from.x, from.y, 0.0), Vector3(to.x, to.y, 0.0), 1))
	return from.distance_to(to) if wall.is_empty() else from.distance_to(Vector2(wall["position"].x, wall["position"].y))


## The floor under `at`; where there is none (a pit), a point level with the feet of a hero there.
func _floor_below(at: Vector2) -> Vector2:
	var from := Vector3(at.x, at.y, 0.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, from - Vector3(0.0, 40.0, 0.0), 1))
	return Vector2(at.x, hit["position"].y) if not hit.is_empty() else Vector2(at.x, at.y - 0.95)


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


func _update_look(delta: float) -> void:
	if view == null or view.model == null:
		return
	var p := [&"hurt", 1.0 - _hurt / HURT_TIME] if flinching() else view_pose()
	var at: float = p[1]
	if at < 0.0:
		view.pose(p[0], facing, delta * -at, true)
	else:
		view.pose(p[0], facing, 0.0, false, at)
	view.tint(view_tint())
