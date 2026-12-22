class_name EnemyShot
extends Node3D
## One round from an enemy (DESIGN §6): a visible tracer that travels along a straight line, so it can
## be jumped, dodged through or stopped by a wall. It is a hero hazard (Combat.HAZARDS), so the hero
## resolves the hit; Player calls `spend()` when it lands, while a dodge lets it fly on. It lives
## beside its shooter and outlives them. Looks: "enemy_tracer" in data/fx.json.

const WORLD_LAYER := 1

var contact_damage := 1
## Unit vector the round travels along.
var along := Vector2.RIGHT
var speed := 18.0
## Metres left before the round is gone.
var left := 14.0
var spent := false

var _size := 0.3


func _init(from := Vector2.ZERO, direction := Vector2.RIGHT, spec: Dictionary = {}) -> void:
	position = Vector3(from.x, from.y, 0.0)
	along = direction.normalized()
	speed = float(spec.get("shot_speed", speed))
	left = float(spec.get("shot_range", left))
	_size = float(spec.get("shot_size", _size))
	contact_damage = int(spec.get("shot_damage", contact_damage))


func _ready() -> void:
	add_to_group(Combat.HAZARDS)
	var cfg: Dictionary = Fx.load_data()["enemy_tracer"]
	var c: Array = cfg["color"]
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(c[0], c[1], c[2])
	var box := BoxMesh.new()
	box.size = Vector3(float(cfg["length"]), float(cfg["width"]), float(cfg["width"]))
	box.material = material
	var streak := MeshInstance3D.new()
	streak.mesh = box
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The streak trails behind the point that hurts.
	var back := -along * float(cfg["length"]) * 0.5
	streak.position = Vector3(back.x, back.y, Fx.BURST_Z)
	streak.rotation.z = along.angle()
	add_child(streak)


func center() -> Vector2:
	return Vector2(position.x, position.y)


func hazard_rect() -> Rect2:
	return Rect2(center() - Vector2.ONE * _size * 0.5, Vector2.ONE * _size)


## The round is used up (it hit the hero or a wall, flew its range, or its shooter was reset).
func spend() -> void:
	if spent:
		return
	spent = true
	visible = false
	remove_from_group(Combat.HAZARDS)
	queue_free()


func _physics_process(delta: float) -> void:
	if spent:
		return
	var step := minf(speed * delta, left)
	var to := center() + along * step
	var wall := get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(position, Vector3(to.x, to.y, 0.0), WORLD_LAYER))
	if not wall.is_empty():
		var fx := Fx.of(get_tree().get_first_node_in_group(Player.GROUP))
		if fx != null:
			fx.burst("wall_dust", Vector2(wall["position"].x, wall["position"].y), along)
		spend()
		return
	position = Vector3(to.x, to.y, 0.0)
	left -= step
	if left <= 0.0:
		spend()
