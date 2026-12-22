extends RefCounted
## Combat effects (DESIGN §13, effects table). Every effect here is visual only. Each one lives
## under an "FxLayer" node beside the room's camera, so a restart clears it with the room. Sizes,
## counts, timings and caps come from data/fx.json. When a group is over its cap, the oldest effect
## goes first. Flipbooks are drawn at the 3D's pixel size and snapped to the pixel grid, so they
## stay as crisp as the ships (art/STYLE.md, Effects).

const SETTINGS_PATH := "res://data/fx.json"
const LAYER_NAME := "FxLayer"
const SHAKE_NAME := "FxShake"

const GROUP_FLIPBOOKS := "fx_flipbooks"
const GROUP_SCORCHES := "fx_scorches"
const GROUP_DEBRIS := "fx_debris"
const GROUP_WRECKS := "fx_wrecks"
const GROUP_RELEASED := "fx_released"
const GROUP_AFTERIMAGES := "fx_afterimages"

const Flipbook := preload("res://src/fx/flipbook.gd")
const Scorch := preload("res://src/fx/scorch.gd")
const CameraShake := preload("res://src/fx/camera_shake.gd")
const Debris := preload("res://src/fx/debris.gd")
const Afterimage := preload("res://src/fx/afterimage.gd")

static var _settings: Dictionary = {}
static var _square_material: StandardMaterial3D
static var _flash_material: StandardMaterial3D
static var _square_meshes := {}
## Effect scenes and textures stay loaded once used: reloading them on every explosion hitched.
static var _resources := {}


static func settings() -> Dictionary:
	if _settings.is_empty():
		_settings = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	return _settings


## Loads every effect scene and texture ahead of the first explosion (called when a ship enters
## the room).
static func warm_up() -> void:
	var config := settings()
	for key: String in config["flipbooks"]:
		resource(config["flipbooks"][key]["texture"])
	resource(config["scorch"]["texture"])
	resource(config["wreck"]["scene"])
	for path: String in config["debris"]["scenes"]:
		resource(path)


## A loaded resource, kept for the rest of the session.
static func resource(path: String) -> Resource:
	if not _resources.has(path):
		_resources[path] = load(path)
	return _resources[path]


## The node that holds the room's effects (created on first use), or null outside a 3D room.
static func layer(from: Node) -> Node3D:
	if from == null or not from.is_inside_tree():
		return null
	var camera := from.get_viewport().get_camera_3d()
	var host: Node = camera.get_parent() if camera != null else from.get_viewport()
	var found := host.get_node_or_null(LAYER_NAME) as Node3D
	if found == null:
		found = Node3D.new()
		found.name = LAYER_NAME
		host.add_child(found)
	return found


## World units covered by one pixel of the 640×360 room image (the camera keeps its height).
static func world_per_pixel(from: Node) -> float:
	var viewport := from.get_viewport()
	var camera := viewport.get_camera_3d()
	var height := viewport.get_visible_rect().size.y
	if camera == null or camera.projection != Camera3D.PROJECTION_ORTHOGONAL or height <= 0.0:
		return 0.05
	return camera.size / height


## Moves a point within its camera plane so that it lands on a pixel corner of the room image.
static func snap_to_pixels(from: Node, at: Vector3) -> Vector3:
	var camera := from.get_viewport().get_camera_3d()
	if camera == null:
		return at
	var pixel := world_per_pixel(from)
	var local := camera.global_transform.affine_inverse() * at
	local.x = roundf(local.x / pixel) * pixel
	local.y = roundf(local.y / pixel) * pixel
	return camera.global_transform * local


static func flipbook_seconds(key: String) -> float:
	var config: Dictionary = settings()["flipbooks"][key]
	return float(config["frames"]) * float(config["frame_seconds"])


## Plays one of the D15 flipbooks once at a point, after an optional delay.
static func flipbook(from: Node, at: Vector3, key: String, delay := 0.0) -> Node3D:
	var host := layer(from)
	if host == null:
		return null
	var sprite: Sprite3D = Flipbook.new()
	var config: Dictionary = settings()["flipbooks"][key]
	sprite.setup(config, resource(config["texture"]), world_per_pixel(from), delay)
	_add(host, sprite, GROUP_FLIPBOOKS, "flipbooks")
	sprite.global_position = snap_to_pixels(from, at)
	return sprite


## A ground scorch under a point. It holds, then fades out.
static func scorch(from: Node, at: Vector3) -> Node3D:
	var host := layer(from)
	if host == null:
		return null
	var config: Dictionary = settings()["scorch"]
	var mark: MeshInstance3D = Scorch.new()
	mark.setup(config, resource(config["texture"]))
	# A small, varying lift keeps overlapping scorches from flickering through each other.
	var lift := float(config["lift"]) + 0.004 * float(host.get_tree().get_nodes_in_group(GROUP_SCORCHES).size() % 5)
	_add(host, mark, GROUP_SCORCHES, "scorches")
	mark.global_position = Vector3(at.x, lift, at.z)
	mark.rotation.y = randf() * TAU
	return mark


## Shakes the room camera by whole pixels. `key` names an entry of fx.json "shake".
static func shake(from: Node, key: String) -> void:
	if key.is_empty() or from == null or not from.is_inside_tree():
		return
	var camera := from.get_viewport().get_camera_3d()
	if camera == null:
		return
	var shaker := camera.get_node_or_null(SHAKE_NAME)
	if shaker == null:
		shaker = CameraShake.new()
		shaker.name = SHAKE_NAME
		camera.add_child(shaker)
	var config: Dictionary = settings()["shake"][key]
	shaker.add(float(config["pixels"]), float(config["seconds"]), world_per_pixel(from))


## The explosion of any ship whose hull reaches zero (the same for the leader and fighters).
static func ship_destroyed(body: Node3D) -> void:
	flipbook(body, body.global_position, "fighter_explosion")
	shake(body, "ship_destroyed")


## Debris chunks thrown from a point. They tumble, land, rest, then sink away.
static func debris(from: Node, at: Vector3) -> void:
	var host := layer(from)
	if host == null:
		return
	var config: Dictionary = settings()["debris"]
	var scenes: Array = config["scenes"]
	for index in range(int(config["count"])):
		var chunk: Node3D = Debris.new()
		chunk.add_child(resource(scenes[index % scenes.size()]).instantiate())
		chunk.setup(config)
		_add(host, chunk, GROUP_DEBRIS, "debris")
		chunk.global_position = at
		chunk.rotation = Vector3(randf(), randf(), randf()) * TAU


## The smoke disperses after the crash. The wreck stays until the room restarts.
static func wreck(from: Node, at: Vector3, yaw: float) -> Node3D:
	var host := layer(from)
	if host == null:
		return null
	var config: Dictionary = settings()["wreck"]
	var remains := Node3D.new()
	remains.name = "Wreck"
	remains.add_child(resource(config["scene"]).instantiate())
	var smoke := particles(config["smoke"])
	smoke.name = "Smoke"
	smoke.position = vector(config["smoke"]["offset"])
	smoke.direction = Vector3(0.4, 1.0, 0.0)
	smoke.spread = 15.0
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.2
	remains.add_child(smoke)
	_add(host, remains, GROUP_WRECKS, "wrecks")
	remains.global_position = Vector3(at.x, 0.0, at.z)
	remains.rotation.y = yaw
	var lifetime := smoke.create_tween()
	lifetime.tween_interval(float(config["smoke"]["emit_seconds"]))
	lifetime.tween_callback(smoke.set.bind("emitting", false))
	lifetime.tween_interval(smoke.lifetime + 0.1)
	lifetime.tween_callback(smoke.queue_free)
	return remains


## A ghost of a ship's visual that fades out where it was (the dash streak).
static func afterimage(visual: Node3D, color: Color, seconds: float) -> void:
	var host := layer(visual)
	if host == null:
		return
	var ghost: Node3D = Afterimage.new()
	var copy := visual.duplicate()
	copy.visible = true
	ghost.add_child(copy)
	ghost.setup(color, seconds)
	_add(host, ghost, GROUP_AFTERIMAGES, "afterimages")
	ghost.global_transform = visual.global_transform


## A single burst of particles at a point (the dash dust puff).
static func puff(from: Node, at: Vector3, config: Dictionary) -> void:
	var host := layer(from)
	if host == null:
		return
	var burst := particles(config)
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.direction = Vector3.RIGHT
	burst.spread = 180.0
	burst.flatness = 1.0
	# World-space particles can emit as the node enters the tree.
	burst.position = host.to_local(at)
	_add(host, burst, GROUP_RELEASED, "released_emitters")
	host.get_tree().create_timer(burst.lifetime + 0.1, false).timeout.connect(burst.queue_free)


## Moves a trail out of a projectile that is about to vanish, so its particles fade in place.
static func release(emitter: CPUParticles3D) -> void:
	if emitter == null or not emitter.is_inside_tree():
		return
	var host := layer(emitter)
	if host == null:
		return
	var transform := emitter.global_transform
	emitter.get_parent().remove_child(emitter)
	emitter.emitting = false
	_add(host, emitter, GROUP_RELEASED, "released_emitters")
	emitter.global_transform = transform
	host.get_tree().create_timer(emitter.lifetime + 0.1, false).timeout.connect(emitter.queue_free)


## Square-sprite particles (art/STYLE.md, Effects), world-space so they trail behind what moves.
## The config gives amount, lifetime, size, grow (end scale), velocity [min, max], rise (upward
## acceleration) and color (RGBA, faded out over the lifetime).
static func particles(config: Dictionary) -> CPUParticles3D:
	var emitter := CPUParticles3D.new()
	emitter.amount = int(config["amount"])
	emitter.lifetime = float(config["lifetime"])
	emitter.local_coords = false
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitter.mesh = _square_mesh(float(config["size"]))
	emitter.color = color(config["color"])
	var speeds: Array = config["velocity"]
	emitter.initial_velocity_min = float(speeds[0])
	emitter.initial_velocity_max = float(speeds[1])
	emitter.gravity = Vector3(0.0, float(config["rise"]), 0.0)
	var grow := float(config["grow"])
	var curve := Curve.new()
	curve.max_value = maxf(grow, 1.0)
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, grow))
	emitter.scale_amount_curve = curve
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	emitter.color_ramp = fade
	return emitter


## A flat square of light that always faces the camera (flares, bolt slugs).
static func glow(rgba: Array, size: float) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.albedo_color = color(rgba)
	if material.albedo_color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = material
	var mesh := MeshInstance3D.new()
	mesh.mesh = quad
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh


## The white overlay used for a hull hit flash.
static func flash_material() -> StandardMaterial3D:
	if _flash_material == null:
		_flash_material = StandardMaterial3D.new()
		_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_material.albedo_color = color(settings()["hull_flash"]["color"])
	return _flash_material


## The `Fan*` meshes of a ship model (D15c); they spin about their local Y.
static func fans(root: Node) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for node in root.find_children("Fan*", "Node3D", true, false):
		found.append(node)
	return found


static func color(rgba: Array) -> Color:
	return Color(float(rgba[0]), float(rgba[1]), float(rgba[2]), float(rgba[3]) if rgba.size() > 3 else 1.0)


static func vector(xyz: Array) -> Vector3:
	return Vector3(float(xyz[0]), float(xyz[1]), float(xyz[2]))


## Total particles that every emitter under the effects layer and the ships can show at once.
static func particle_count(tree: SceneTree) -> int:
	var total := 0
	for emitter in tree.root.find_children("*", "CPUParticles3D", true, false):
		if emitter.is_inside_tree() and not emitter.is_queued_for_deletion():
			total += emitter.amount
	return total


static func _add(host: Node3D, node: Node3D, group: String, cap_key: String) -> void:
	node.add_to_group(group)
	host.add_child(node)
	var cap := int(settings()["caps"][cap_key])
	var members := host.get_tree().get_nodes_in_group(group)
	for index in range(members.size() - cap):
		members[index].remove_from_group(group)
		members[index].queue_free()


static func _square_mesh(size: float) -> QuadMesh:
	if not _square_meshes.has(size):
		if _square_material == null:
			_square_material = StandardMaterial3D.new()
			_square_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_square_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_square_material.vertex_color_use_as_albedo = true
			_square_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		var quad := QuadMesh.new()
		quad.size = Vector2(size, size)
		quad.material = _square_material
		_square_meshes[size] = quad
	return _square_meshes[size]
