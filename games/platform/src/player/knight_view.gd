extends Node3D
## Presentation of the live Player state. The rig never moves the collision body.

const KNIGHT := "res://art/models/knight.glb"
const STRIKES := [&"attack_side", &"attack_up", &"attack_down"]
const RIM_LAYER := 1 << 1

## The file the model on show came from (Standard or High).
var model_path := ""

var _model: Node3D
var _sweep: MeshInstance3D
var _sweep_material: StandardMaterial3D
var _animation: AnimationPlayer
var _clip: StringName
var _time := 0.0


func _ready() -> void:
	_load_model()
	add_to_group(ModelDetail.GROUP)
	# Restrict the light to the knight so it does not brighten nearby level geometry.
	var rim := OmniLight3D.new()
	rim.position = Vector3(0, 1.65, -1.15)
	rim.light_color = Color(0.60, 0.76, 1.0)
	rim.light_energy = 2.0
	rim.omni_range = 4.0
	rim.light_cull_mask = RIM_LAYER
	add_child(rim)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 1.65, 1.15)
	fill.light_color = Color(0.9, 0.92, 1.0)
	fill.light_energy = 0.85
	fill.omni_range = 4.0
	fill.light_cull_mask = RIM_LAYER
	add_child(fill)
	_sweep = MeshInstance3D.new()
	_sweep.mesh = _sweep_mesh()
	_sweep.position = Vector3(0, 0.9, 0.55)
	_sweep.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sweep.visible = false
	add_child(_sweep)
	_play(&"idle", 1, 0.0)


func _load_model() -> void:
	model_path = ModelDetail.path(KNIGHT)
	_model = (load(model_path) as PackedScene).instantiate()
	add_child(_model)
	_animation = _model.get_node("AnimationPlayer")
	_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mesh.layers |= RIM_LAYER


## Swaps to the other model set, keeping the pose (the game may be paused behind the menu).
func reload_model() -> void:
	if ModelDetail.path(KNIGHT) == model_path:
		return
	var old := _model
	remove_child(old)
	old.queue_free()
	_load_model()
	_model.basis = old.basis
	_model.visible = old.visible
	_animation.play(_clip)
	_animation.advance(0.0)
	_animation.seek(_time, true)


func update_pose(hero: Player, delta: float, blink: bool) -> void:
	_model.visible = not blink
	var motor := hero.motor
	var sword := hero.sword
	_update_sweep(sword, blink)
	var direction := motor.facing
	if motor.is_stunned():
		_play(&"hurt", direction, delta / motor.hurt_stun)
	elif motor.is_dodging():
		_play(&"dodge", direction, delta / motor.dodge_duration)
	elif sword.is_swinging():
		# The Blender clips place the strike at frame 3 and the follow-through at frame 12.
		var phase_frames := Vector2(0, 3)
		match sword.phase:
			Sword.Phase.ACTIVE:
				phase_frames = Vector2(3, 12)
			Sword.Phase.RECOVERY:
				phase_frames = Vector2(12, 28)
		var frame := lerpf(phase_frames.x, phase_frames.y, sword.phase_progress())
		_play(STRIKES[sword.dir], sword.facing, 0.0, false, frame / 28.0)
	elif motor.is_clinging():
		_play(&"wall_cling", -hero.wall_side, delta, true)
	elif not hero.is_on_floor():
		_play(&"jump" if hero.velocity.y > 0.0 else &"fall", direction, delta / 0.18)
	elif absf(hero.velocity.x) > 0.1:
		_play(&"run", direction, delta * absf(hero.velocity.x) / 4.8, true)
	else:
		_play(&"idle", direction, delta, true)


func _play(clip: StringName, facing: int, step: float, loop := false, progress := -1.0) -> void:
	# A slight turn toward camera keeps the visor and weapon visible in profile.
	var side := -1 if facing < 0 else 1
	_model.basis = Basis.from_scale(Vector3(side, 1, 1)) * Basis(Vector3.UP, deg_to_rad(67.0))
	var length := _animation.get_animation(clip).length
	if _clip != clip:
		_clip = clip
		_time = 0.0
		_animation.play(clip)
		_animation.advance(0.0)
	elif progress < 0.0:
		_time += step if loop else step * length
	if progress >= 0.0:
		_time = progress * length
	_time = fposmod(_time, length) if loop else minf(_time, length)
	_animation.seek(_time, true)


func _update_sweep(sword: Sword, blink: bool) -> void:
	_sweep.visible = sword.is_active() and not blink
	if not _sweep.visible:
		return
	var angle := sword.strike_vector().angle()
	var reach := sword.side_reach
	var half_width := sword.side_height * 0.5
	match sword.dir:
		Sword.Dir.UP:
			reach = sword.up_reach
			half_width = sword.up_width * 0.5
		Sword.Dir.DOWN:
			reach = sword.down_reach
			half_width = sword.down_width * 0.5
	_sweep.position.y = 0.9 + (sword.side_offset_y if sword.dir == Sword.Dir.SIDE else 0.0)
	_sweep.basis = Basis(Vector3.BACK, angle).scaled_local(Vector3(reach, half_width, 1))
	_sweep_material.albedo_color.a = 0.85 - 0.60 * sword.phase_progress()


func _sweep_mesh() -> ImmediateMesh:
	_sweep_material = StandardMaterial3D.new()
	_sweep_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_sweep_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_sweep_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_sweep_material.vertex_color_use_as_albedo = true
	var sweep := ImmediateMesh.new()
	sweep.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _sweep_material)
	for i in 13:
		var t := float(i) / 12.0
		var y := 2.0 * t - 1.0
		var profile := sin(PI * t)
		var x := 0.49 + 0.51 * profile
		var color := Color(0.73, 0.86, 1.0, profile * 0.90)
		sweep.surface_set_color(color)
		sweep.surface_add_vertex(Vector3(x, y, 0))
		color.a *= 0.25
		sweep.surface_set_color(color)
		sweep.surface_add_vertex(Vector3(x - 0.16 * profile, y, 0))
	sweep.surface_end()
	return sweep
