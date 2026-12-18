extends "res://src/guards/guard_type.gd"
## Tunnel sentry (DESIGN §10): stands at his post with a tight cone, carries a lamp whose pool
## of light cancels Khai's stance, and on his own alert goes to his gong and strikes it, which
## calls every guard within the gong's radius. Give him no route.

signal gong_struck(sentry: Node, at: Vector3)

const NoiseRing := preload("res://src/stealth/noise_ring.gd")

var lamp: Dictionary = {}
var gong: Dictionary = {}
## Where the gong hangs, in world space, set beside the post at startup.
var gong_position: Vector3
## True from the sentry's own alert until he strikes the gong.
var gong_pending: bool = false
var gong_strikes: int = 0

var _strike_left: float = 0.0
var _pool: MeshInstance3D
var _lamp_light: OmniLight3D
var _lantern: MeshInstance3D


func type_name() -> String:
	return "tunnel_sentry"


func _ready() -> void:
	super._ready()
	lamp = type_data["lamp"]
	gong = type_data["gong"]
	var offset: Array = gong["offset"]
	var local := Vector3(float(offset[0]), float(offset[1]), float(offset[2]))
	gong_position = _post + Basis(Vector3.UP, deg_to_rad(post_yaw_degrees)) * local
	_build_lamp()
	_build_gong()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _pool != null:
		_pool.global_position = lamp_center() + Vector3.UP * 0.03


## The centre of the lamp's pool of light on the ground, ahead of the sentry.
func lamp_center() -> Vector3:
	var center := global_position + forward() * float(lamp["distance"])
	center.y = global_position.y
	return center


func is_lit(point: Vector3) -> bool:
	var offset := point - lamp_center()
	offset.y = 0.0
	return offset.length() <= float(lamp["radius"])


## In the lamp's light, crouching or crawling does not hide Khai.
func stance_factor(target: Node3D) -> float:
	if is_lit(target.global_position):
		return 1.0
	return super.stance_factor(target)


func _alert(speed: float, delta: float, target: Node3D) -> void:
	if not gong_pending:
		super._alert(speed, delta, target)
		return
	var to := gong_position - global_position
	to.y = 0.0
	if to.length() > float(gong["reach"]):
		_step_toward(gong_position, speed, delta)
		return
	_turn_toward(_yaw_of(to), delta)
	_strike_left -= delta
	if _strike_left <= 0.0:
		_strike_gong()


func _strike_gong() -> void:
	gong_pending = false
	gong_strikes += 1
	if director != null:
		var ring := NoiseRing.new()
		director.add_child(ring)
		ring.start(gong_position, float(gong["ring_radius"]))
		var reach := float(gong["radius"])
		for other: Node in director.get("guards"):
			if other != self and (other as Node3D).global_position.distance_to(gong_position) <= reach:
				other.call("call_in", brain.focus)
	gong_struck.emit(self, gong_position)


## His own sighting: he calls nearby guards as usual, then heads for the gong.
func _on_called_for_help(position: Vector3) -> void:
	super._on_called_for_help(position)
	gong_pending = true
	_strike_left = float(gong["strike_delay"])


func _on_brain_state_changed(previous: String, current: String) -> void:
	if current == Brain.EVASION or current == Brain.PATROL:
		gong_pending = false
	super._on_brain_state_changed(previous, current)


## Knocked out or killed: no gong, and the dropped lamp no longer lights the ground.
func _on_down() -> void:
	gong_pending = false
	if _pool != null:
		_pool.visible = false
	if _lamp_light != null:
		_lamp_light.visible = false
	if _lantern != null:
		_lantern.visible = false


func wake() -> void:
	super.wake()
	if not is_active():
		return
	if _pool != null:
		_pool.visible = true
	if _lamp_light != null:
		_lamp_light.visible = true
	if _lantern != null:
		_lantern.visible = true


func _build_lamp() -> void:
	var color := Config.color(lamp["color"])
	var hand: Array = lamp["hand_offset"]
	var lantern_material := StandardMaterial3D.new()
	lantern_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lantern_material.albedo_color = color
	var lantern := BoxMesh.new()
	lantern.size = Vector3(0.12, 0.18, 0.12)
	lantern.material = lantern_material
	var lantern_mesh := MeshInstance3D.new()
	lantern_mesh.name = "Lamp"
	lantern_mesh.mesh = lantern
	lantern_mesh.position = Vector3(float(hand[0]), float(hand[1]), float(hand[2]))
	_body.add_child(lantern_mesh)
	_lantern = lantern_mesh
	_lamp_light = OmniLight3D.new()
	_lamp_light.light_color = color
	_lamp_light.light_energy = float(lamp["light_energy"])
	_lamp_light.omni_range = float(lamp["light_range"])
	_lamp_light.position = lantern_mesh.position
	_body.add_child(_lamp_light)

	var pool_material := StandardMaterial3D.new()
	pool_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pool_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pool_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pool_material.albedo_color = Color(color, float(lamp["pool_alpha"]))
	var disc := CylinderMesh.new()
	disc.top_radius = float(lamp["radius"])
	disc.bottom_radius = float(lamp["radius"])
	disc.height = 0.01
	disc.radial_segments = 24
	disc.rings = 1
	disc.material = pool_material
	_pool = MeshInstance3D.new()
	_pool.name = "LampPool"
	_pool.mesh = disc
	_pool.top_level = true
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pool)
	_pool.global_position = lamp_center() + Vector3.UP * 0.03


## A grey stand-in gong on a frame until the slice art (S10) replaces it.
func _build_gong() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	material.albedo_color = Color(0.55, 0.45, 0.25)
	var frame := Node3D.new()
	frame.name = "Gong"
	frame.top_level = true
	add_child(frame)
	frame.global_position = gong_position
	frame.rotation.y = deg_to_rad(post_yaw_degrees)
	var post := BoxMesh.new()
	post.size = Vector3(0.08, 1.6, 0.08)
	post.material = material
	for side: float in [-0.45, 0.45]:
		var post_mesh := MeshInstance3D.new()
		post_mesh.mesh = post
		post_mesh.position = Vector3(side, 0.8, 0.0)
		frame.add_child(post_mesh)
	var plate := CylinderMesh.new()
	plate.top_radius = 0.35
	plate.bottom_radius = 0.35
	plate.height = 0.04
	plate.radial_segments = 16
	plate.material = material
	var plate_mesh := MeshInstance3D.new()
	plate_mesh.mesh = plate
	plate_mesh.position = Vector3(0.0, 1.05, 0.0)
	plate_mesh.rotation.x = PI * 0.5
	frame.add_child(plate_mesh)
