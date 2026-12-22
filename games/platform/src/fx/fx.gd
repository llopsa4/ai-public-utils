class_name Fx
extends Node3D
## Procedural combat effects (P18, P42, DESIGN §14): hit and block sparks, the slash trail, the gun's
## muzzle flash, tracer, blood, shield sparks and wall dust, hurt, enemy death, hero death and aid
## station bursts, and screen shake. No asset files. One `Fx` node lives
## beside the hero in the level; `Fx.of(hero)` finds it or makes it, so callers need no setup.
## Numbers: data/fx.json. Particles are one-shot CPUParticles3D that free themselves.

const DATA_PATH := "res://data/fx.json"
const NODE_NAME := "Fx"
## Every spawned burst and light is in one of these groups, with the preset name in meta "preset".
const GROUP_BURST := "fx_burst"
const GROUP_LIGHT := "fx_light"
const GROUP_TRACER := "fx_tracer"
## Bursts sit a little in front of the play plane so nothing hides them.
const BURST_Z := 0.3
## A round that ends this much short of the gun's reach hit scenery, not open air.
const WALL_MARGIN := 0.05

var shake: ScreenShake

var _data: Dictionary
var _meshes := {}
var _ramps := {}
var _shrink: Curve


static func load_data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))


## The Fx beside `anchor` (the hero), created on first use. Null when the anchor has no parent yet.
static func of(anchor: Node) -> Fx:
	var host := anchor.get_parent() if anchor != null else null
	if host == null:
		return null
	var found := host.get_node_or_null(NODE_NAME) as Fx
	if found != null:
		return found
	var fx := Fx.new()
	host.add_child(fx)
	return fx


func _init() -> void:
	name = NODE_NAME
	_data = load_data()


func _ready() -> void:
	shake = ScreenShake.new()
	shake.setup(_data["shake"])
	add_child(shake)
	_shrink = Curve.new()
	_shrink.add_point(Vector2(0.0, 1.0))
	_shrink.add_point(Vector2(1.0, 0.25))


# --- Events ----------------------------------------------------------------------------------

## The melee's active swing connected: `result` is Combat.strike's answer, `blow` the way it travels.
func strike_landed(result: Dictionary, blow: Vector2) -> void:
	for at: Vector2 in result.get("points", []):
		burst("hit", at, blow)
		shake.kick(_kick("hit"))
	for at: Vector2 in result.get("blocked_points", []):
		burst("block", at, blow)
		shake.kick(_kick("block"))


## A round was fired: `result` is Combat.shoot's answer, `reach` the gun's range. Draws the muzzle
## flash and the tracer, then what the round met: a blood puff on a body, sparks on a shield, dust
## where it stopped short at a wall or the floor.
func shot(result: Dictionary, along: Vector2, reach := INF, muzzle := Vector2.INF) -> void:
	var from: Vector2 = result["from"]
	var to: Vector2 = result["to"]
	if muzzle.is_finite():
		# A wall or nearby target can stop a round inside the rifle model.
		var visible_start := from.move_toward(to, from.distance_to(muzzle))
		burst("muzzle", visible_start, along)
		_tracer(visible_start, to, 0.0)
	else:
		burst("muzzle", from, along)
		_tracer(from, to, float(_data["tracer"]["muzzle"]))
	for at: Vector2 in result["points"]:
		burst("blood", at, along)
	for at: Vector2 in result["blocked_points"]:
		burst("shield", at, along)
	var stopped_short: bool = Vector2(result["from"]).distance_to(result["to"]) < reach - WALL_MARGIN
	if stopped_short and result["points"].is_empty() and result["blocked_points"].is_empty():
		burst("wall_dust", result["to"], along)
	shake.kick(_kick("shot"))


## A swing began: draws its arc on the hero.
func slash(hero: Node3D, melee: Melee) -> SlashTrail:
	var trail := SlashTrail.new()
	trail.setup(melee, _data["trail"])
	hero.add_child(trail)
	return trail


func hero_hurt(at: Vector2) -> void:
	burst("hurt", at)
	shake.kick(_kick("hurt"))


## A grenade or mine went off at `at`.
func blast(at: Vector2) -> void:
	burst("blast", at)
	shake.kick(_kick("blast"))


## A grenade or mine was shot or struck and went out harmlessly.
func pop(at: Vector2) -> void:
	burst("pop", at)


func hero_death(at: Vector2) -> void:
	burst("hero_death", at)
	shake.kick(_kick("hero_death"))


func enemy_death(at: Vector2, boss := false) -> void:
	burst("enemy_death", at)
	shake.kick(_kick("boss_death" if boss else "enemy_death"))


## Golden motes rise from `at` (the shrine's orb) and a warm light pulses once.
func rest(at: Vector2) -> void:
	burst("rest", at)
	var cfg: Dictionary = _data["rest_light"]
	var c: Array = cfg["color"]
	var light := OmniLight3D.new()
	light.light_color = Color(c[0], c[1], c[2])
	light.light_energy = 0.0
	light.omni_range = float(cfg["range"])
	light.position = Vector3(at.x, at.y, float(cfg["z"]))
	light.add_to_group(GROUP_LIGHT)
	light.set_meta("preset", "rest")
	add_child(light)
	var time := float(cfg["time"])
	var tween := light.create_tween()
	tween.tween_property(light, "light_energy", float(cfg["energy"]), time * 0.3)
	tween.tween_property(light, "light_energy", 0.0, time * 0.7)
	tween.tween_callback(light.queue_free)


## A bright line from the muzzle to the end of the round's path, gone in a few frames.
func _tracer(from: Vector2, to: Vector2, muzzle: float) -> void:
	var cfg: Dictionary = _data["tracer"]
	from = from.move_toward(to, muzzle)
	var length := from.distance_to(to)
	if length < 0.05:
		return
	var c: Array = cfg["color"]
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(c[0], c[1], c[2], float(cfg["alpha"]))
	var box := BoxMesh.new()
	box.size = Vector3(length, float(cfg["width"]), float(cfg["width"]))
	box.material = material
	var line := MeshInstance3D.new()
	line.mesh = box
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var middle := (from + to) * 0.5
	line.position = Vector3(middle.x, middle.y, BURST_Z)
	line.rotation.z = (to - from).angle()
	line.add_to_group(GROUP_TRACER)
	add_child(line)
	var tween := line.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, float(cfg["time"]))
	tween.tween_callback(line.queue_free)


# --- Bursts ----------------------------------------------------------------------------------

## A one-shot spray of particles at `at` on the play plane. `blow` is the direction a strike travels
## (used by presets that aim "blow" or "back"). The node frees itself after its lifetime.
func burst(preset: String, at: Vector2, blow := Vector2.UP) -> CPUParticles3D:
	var cfg: Dictionary = _data["bursts"][preset]
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = int(cfg["amount"])
	p.lifetime = float(cfg["lifetime"])
	p.local_coords = false
	p.mesh = _mesh(preset, cfg)
	p.direction = _aim(String(cfg["aim"]), blow)
	p.spread = float(cfg["spread"])
	p.initial_velocity_min = float(cfg["speed"][0])
	p.initial_velocity_max = float(cfg["speed"][1])
	p.gravity = Vector3(0.0, float(cfg["gravity"]), 0.0)
	p.color_ramp = _ramp(preset, cfg)
	p.scale_amount_curve = _shrink
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = Vector3(at.x, at.y, BURST_Z)
	p.add_to_group(GROUP_BURST)
	p.set_meta("preset", preset)
	add_child(p)
	p.emitting = true
	# A child timer goes away with the burst and pauses with the game, as the particles do.
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = p.lifetime + 0.2
	timer.timeout.connect(p.queue_free)
	p.add_child(timer)
	timer.start()
	return p


func _kick(key: String) -> float:
	return float(_data["shake"][key])


func _aim(mode: String, blow: Vector2) -> Vector3:
	var along := Vector3(blow.x, blow.y, 0.0)
	if along.length() < 0.001:
		along = Vector3.UP
	match mode:
		"blow":
			return along.normalized()
		"back":
			return -along.normalized()
	return Vector3.UP


func _mesh(preset: String, cfg: Dictionary) -> QuadMesh:
	if _meshes.has(preset):
		return _meshes[preset]
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * float(cfg["size"])
	quad.material = material
	_meshes[preset] = quad
	return quad


func _ramp(preset: String, cfg: Dictionary) -> Gradient:
	if _ramps.has(preset):
		return _ramps[preset]
	var from: Array = cfg["color"]
	var to: Array = cfg["fade"]
	var gradient := Gradient.new()
	gradient.set_color(0, Color(from[0], from[1], from[2], from[3]))
	gradient.set_color(1, Color(to[0], to[1], to[2], to[3]))
	_ramps[preset] = gradient
	return gradient
