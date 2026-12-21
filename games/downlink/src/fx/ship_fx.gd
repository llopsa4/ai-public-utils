extends Node
## A ship's own effects (DESIGN §13): spinning `Fan*` meshes, faint fan exhaust that grows with
## speed, dust kicked up in fast low flight, a white flash on every hit, the dash streak and dust
## puff, and on destruction the debris, the smoking wreck or the link-lost static. Add it as a child
## named "Fx" of a ship body with a "Visual" child and a "Hull". `profile` picks an entry of
## data/fx.json "ships". The explosion itself comes from the hull (fx.gd ship_destroyed).

const Fx := preload("res://src/fx/fx.gd")
const Hull := preload("res://src/combat/hull.gd")
## Height above the floor where hover dust and the dash puff start.
const DUST_HEIGHT := 0.08

static var _smoke_material: StandardMaterial3D

@export var profile := "leader"

var config: Dictionary

var _fans: Array[Node3D] = []
var _meshes: Array[MeshInstance3D] = []
var _exhaust: CPUParticles3D
var _dust: CPUParticles3D
var _thin_smoke: CPUParticles3D
var _heavy_smoke: CPUParticles3D
var _damage_stage := Hull.Stage.INTACT
var _sputter_time := 0.0
var _flash_left := 0.0
var _ghosts_left := 0
var _ghost_wait := 0.0

@onready var body: Node3D = get_parent()
@onready var visual: Node3D = body.get_node("Visual")


func _ready() -> void:
	config = Fx.settings()["ships"][profile]
	Fx.warm_up()
	_fans = Fx.fans(visual)
	for mesh in visual.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(mesh)
	if config.has("exhaust"):
		_build_exhaust()
	if config.has("hover_dust"):
		_build_dust()
	var smoke: Dictionary = Fx.settings()["damage_smoke"]
	_thin_smoke = _build_damage_smoke("ThinDamageSmoke", smoke["damaged"])
	_heavy_smoke = _build_damage_smoke("HeavyDamageSmoke", smoke["crippled"])
	_sync_damage_smoke.call_deferred()
	var hull := body.get_node_or_null("Hull")
	if hull != null:
		hull.damaged.connect(_on_damaged)
		hull.destroyed.connect(_on_destroyed)
		hull.stage_changed.connect(_on_stage_changed)
		_on_stage_changed(hull.stage)
	if body.has_signal("dashed"):
		body.dashed.connect(_on_dashed)


func _notification(what: int) -> void:
	# The emitters join the body one frame late; free them if the ship went first.
	if what == NOTIFICATION_PREDELETE:
		for emitter in [_exhaust, _dust, _thin_smoke, _heavy_smoke]:
			if is_instance_valid(emitter) and emitter.get_parent() == null:
				emitter.free()


## Ground speed as a share of the ship's top speed, 0 to 1.
func speed_ratio() -> float:
	return clampf(_ground_speed() / maxf(float(config["full_speed"]), 0.01), 0.0, 1.0)


func is_flashing() -> bool:
	return _flash_left > 0.0


func is_raising_dust() -> bool:
	return _dust != null and _dust.emitting


## The destruction effects without removing the ship (benchmarks).
func play_destruction() -> void:
	Fx.ship_destroyed(body)
	_on_destroyed(null)


func _process(delta: float) -> void:
	var ratio := speed_ratio()
	var fans: Dictionary = config["fans"]
	var revs := lerpf(float(fans["idle_revs"]), float(fans["full_revs"]), ratio)
	for fan in _fans:
		fan.rotate_object_local(Vector3.UP, TAU * revs * delta)

	if _exhaust != null:
		var exhaust: Dictionary = config["exhaust"]
		_exhaust.color = Fx.color(exhaust["color"]).lerp(Fx.color(exhaust["full_color"]), ratio)
		var growth := lerpf(1.0, float(exhaust["full_size"]) / float(exhaust["size"]), ratio)
		_exhaust.scale_amount_min = growth
		_exhaust.scale_amount_max = growth
		if _damage_stage == Hull.Stage.CRIPPLED:
			_sputter_time = fposmod(_sputter_time + delta, 0.65)
			_exhaust.emitting = _sputter_time < 0.16 or (_sputter_time > 0.25 and _sputter_time < 0.38)
	if _dust != null:
		_dust.emitting = _ground_speed() >= float(config["hover_dust"]["min_speed"])
		_dust.position.y = DUST_HEIGHT - body.global_position.y

	if _flash_left > 0.0:
		_flash_left = maxf(_flash_left - delta, 0.0)
		if _flash_left == 0.0:
			_set_flash(false)

	if _ghosts_left > 0:
		_ghost_wait -= delta
		if _ghost_wait <= 0.0:
			var dash: Dictionary = config["dash"]
			Fx.afterimage(visual, Fx.color(dash["ghost_color"]), float(dash["ghost_seconds"]))
			_ghosts_left -= 1
			_ghost_wait = float(dash["ghost_interval"])


func _ground_speed() -> float:
	var velocity: Vector3 = body.velocity if body is CharacterBody3D else Vector3.ZERO
	return Vector2(velocity.x, velocity.z).length()


func _build_exhaust() -> void:
	var exhaust: Dictionary = config["exhaust"]
	_exhaust = Fx.particles(exhaust)
	_exhaust.name = "Exhaust"
	_exhaust.direction = Vector3.DOWN
	_exhaust.spread = 20.0
	var points := PackedVector3Array()
	for fan in _fans:
		points.append(body.global_transform.affine_inverse() * fan.global_position + Vector3(0, -0.1, 0))
	if points.is_empty():
		points.append(Vector3(0, -0.2, 0))
	_exhaust.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	_exhaust.emission_points = points
	body.add_child.call_deferred(_exhaust)


func _build_dust() -> void:
	var dust: Dictionary = config["hover_dust"]
	_dust = Fx.particles(dust)
	_dust.name = "HoverDust"
	_dust.emitting = false
	_dust.direction = Vector3.RIGHT
	_dust.spread = 180.0
	_dust.flatness = 1.0
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_dust.emission_ring_axis = Vector3.UP
	_dust.emission_ring_height = 0.0
	_dust.emission_ring_radius = float(dust["radius"])
	_dust.emission_ring_inner_radius = float(dust["radius"]) * 0.6
	body.add_child.call_deferred(_dust)


func _build_damage_smoke(emitter_name: String, smoke: Dictionary) -> CPUParticles3D:
	var emitter := Fx.particles(smoke)
	emitter.name = emitter_name
	emitter.emitting = false
	emitter.fixed_fps = 30
	emitter.position = Vector3(0, 0.25, 0.55)
	emitter.direction = Vector3(0.0, 0.8, 0.6)
	emitter.spread = float(smoke["spread"])
	if _smoke_material == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color.WHITE)
		gradient.add_point(0.6, Color.WHITE)
		gradient.set_color(2, Color(1.0, 1.0, 1.0, 0.0))
		var texture := GradientTexture2D.new()
		texture.width = 8
		texture.height = 8
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		_smoke_material = emitter.mesh.material.duplicate()
		_smoke_material.albedo_texture = texture
		_smoke_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	emitter.material_override = _smoke_material
	body.add_child.call_deferred(emitter)
	return emitter


func _on_stage_changed(stage: int) -> void:
	_damage_stage = stage
	_sputter_time = 0.0
	if _exhaust != null and _exhaust.is_inside_tree():
		_exhaust.emitting = true
	if _thin_smoke.is_inside_tree():
		_sync_damage_smoke()


func _sync_damage_smoke() -> void:
	_thin_smoke.emitting = _damage_stage == Hull.Stage.DAMAGED
	_heavy_smoke.emitting = _damage_stage == Hull.Stage.CRIPPLED


func _set_flash(on: bool) -> void:
	for mesh in _meshes:
		if is_instance_valid(mesh):
			mesh.material_overlay = Fx.flash_material() if on else null


func _on_damaged(_damage: RefCounted, _hull_left: float) -> void:
	_flash_left = float(Fx.settings()["hull_flash"]["seconds"])
	_set_flash(true)
	Fx.shake(body, String(config["hit_shake"]))


func _on_destroyed(_damage: RefCounted) -> void:
	_damage_stage = Hull.Stage.INTACT
	if _thin_smoke.is_inside_tree():
		_sync_damage_smoke()
	if _exhaust != null:
		_exhaust.emitting = false
	var at := body.global_position
	if config["debris"]:
		Fx.debris(body, at)
	if config["wreck"]:
		Fx.wreck(body, at, body.global_rotation.y)
	if config["link_lost"]:
		Fx.flipbook(body, at, "link_lost_static", Fx.flipbook_seconds("fighter_explosion"))


func _on_dashed(_direction: Vector3) -> void:
	var dash: Dictionary = config["dash"]
	_ghosts_left = int(dash["ghosts"])
	_ghost_wait = 0.0
	var at := body.global_position
	Fx.puff(body, Vector3(at.x, DUST_HEIGHT, at.z), dash["puff"])
