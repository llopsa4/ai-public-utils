class_name SlashTrail
extends Node3D
## The visible arc of one melee swing (P18). A child of the hero, centred on the hero's body. It is
## drawn only for the swing's active frames: the head sweeps along an elliptical arc sized from the
## melee's hitbox while a fading tail follows it, then the whole arc fades out and the node frees
## itself. Purely cosmetic: the hit area is still the strike's rectangle. Numbers: data/fx.json "trail".

const GROUP := "fx_trail"

## Strips drawn on the last frame (0 while nothing shows); tests read it.
var drawn := 0

var _melee: Melee
var _cfg: Dictionary
var _dir: int
var _facing: int
var _a0 := 0.0
var _a1 := 0.0
var _radii := Vector2.ONE
var _center := Vector2.ZERO
var _color := Color.WHITE
var _mesh := ImmediateMesh.new()
var _material: StandardMaterial3D
var _head := 0.0
var _seen_active := false
var _ended := false
var _fade := 1.0


## Call right after the swing starts, so `melee.dir` and `melee.facing` are the swing's own.
func setup(melee: Melee, config: Dictionary) -> void:
	_melee = melee
	_cfg = config
	_dir = melee.dir
	_facing = melee.facing
	var arc: Array = config["arcs"][["side", "up", "down"][_dir]]
	_a0 = deg_to_rad(arc[0])
	_a1 = deg_to_rad(arc[1])
	match _dir:
		Melee.Dir.UP:
			_radii = Vector2(melee.up_width * 0.5, melee.up_reach)
		Melee.Dir.DOWN:
			_radii = Vector2(melee.down_width * 0.5, melee.down_reach)
		_:
			_radii = Vector2(melee.side_reach, melee.side_height * 0.5)
			_center = Vector2(0.0, melee.side_offset_y)
	var c: Array = config["color"]
	_color = Color(c[0], c[1], c[2], float(config["alpha"]))


func _ready() -> void:
	add_to_group(GROUP)
	position.z = float(_cfg["z"])
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.vertex_color_use_as_albedo = true
	var view := MeshInstance3D.new()
	view.mesh = _mesh
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)


## Stepped with the physics frame, after the hero's melee (a child runs after its parent).
func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if not _ended:
		match _melee.phase:
			Melee.Phase.ACTIVE:
				_seen_active = true
				_head = _melee.phase_progress()
			Melee.Phase.STARTUP:
				pass
			_:
				# Recovery means the blade finished its sweep; a cancel (dodge, hurt) stops it where it was.
				_ended = true
				if _melee.phase == Melee.Phase.RECOVERY:
					_head = 1.0
	if _ended:
		_fade -= delta / float(_cfg["fade_time"])
		if _fade <= 0.0 or not _seen_active:
			drawn = 0
			_mesh.clear_surfaces()
			queue_free()
			return
	_draw(_head if _seen_active else 0.0)


func _draw(head: float) -> void:
	_mesh.clear_surfaces()
	drawn = 0
	var tail := maxf(0.0, head - float(_cfg["tail_fraction"]))
	if head - tail < 0.01 or not _seen_active:
		return
	var segments := int(_cfg["segments"])
	var inner_ratio := float(_cfg["inner_ratio"])
	var inner_alpha := float(_cfg["inner_alpha"])
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _material)
	for i in segments + 1:
		var u := float(i) / segments
		var a := lerpf(_a0, _a1, lerpf(tail, head, u))
		var rim := Vector2(cos(a) * _facing * _radii.x, sin(a) * _radii.y)
		var alpha := _color.a * u * u * _fade
		_mesh.surface_set_color(Color(_color, alpha))
		_mesh.surface_add_vertex(Vector3(rim.x + _center.x, rim.y + _center.y, 0.0))
		_mesh.surface_set_color(Color(_color, alpha * inner_alpha))
		_mesh.surface_add_vertex(Vector3(rim.x * inner_ratio + _center.x, rim.y * inner_ratio + _center.y, 0.0))
	_mesh.surface_end()
	drawn = segments
