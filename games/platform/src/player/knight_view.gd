extends Node3D
## Presentation of the live Player state. The rig never moves the collision body.

const SOLDIER := "res://art/models/soldier.glb"
const STRIKES := [&"attack_side", &"attack_up", &"attack_down"]
const AIM := [&"aim_side", &"aim_up", &"aim_down"]
const RECOIL := [&"fire", &"fire_up", &"fire_down"]
const WEAPON_POSES := [&"carry", &"aim_side", &"aim_up", &"aim_down",
	&"fire", &"fire_up", &"fire_down", &"reload"]
const RECOIL_TIME := 0.125
const RIM_LAYER := 1 << 1

var model_path := SOLDIER

var _model: Node3D
var _sweep: MeshInstance3D
var _sweep_material: StandardMaterial3D
var _animation: AnimationPlayer
var _skeleton: Skeleton3D
var _spine: int
var _spine_parent: int
var _spine_parent_rest: Transform3D
var _reload_clip_mesh: MeshInstance3D
var _muzzle_distances := PackedFloat32Array()
var _weapon_tracks := {}
var _weapon_clip: StringName
var _recoil := RECOIL_TIME
var _side_aim_time := 0.0
var _clip: StringName
var _time := 0.0


func _ready() -> void:
	_load_model()
	# Restrict the lights to the soldier so they leave the surrounding level alone.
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
	_cache_muzzle_distances()
	_pose_weapon(&"carry", 0.0)


func _load_model() -> void:
	_model = (load(model_path) as PackedScene).instantiate()
	add_child(_model)
	_animation = _model.get_node("AnimationPlayer")
	_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	_spine = _skeleton.find_bone("Abdomen")
	_spine_parent = _skeleton.get_bone_parent(_spine)
	_spine_parent_rest = _skeleton.get_bone_global_rest(_spine_parent)
	_reload_clip_mesh = _model.find_child("ReloadClip", true, false)
	_cache_weapon_tracks()
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mesh.layers |= RIM_LAYER


## Import only the tracks for the spine branch into the overlay's lookup table.
func _cache_weapon_tracks() -> void:
	var upper_bones := {}
	var pending: Array[int] = [_spine]
	while not pending.is_empty():
		var bone: int = pending.pop_back()
		upper_bones[_skeleton.get_bone_name(bone)] = bone
		for child in _skeleton.get_bone_children(bone):
			pending.append(child)
	for clip in WEAPON_POSES:
		var pose := _animation.get_animation(clip)
		var tracks := {}
		for index in pose.get_track_count():
			var path := pose.track_get_path(index)
			if path.get_subname_count() != 1:
				continue
			var name := path.get_subname(0)
			if not upper_bones.has(name):
				continue
			var bone: int = upper_bones[name]
			var channels: Vector3i = tracks.get(bone, Vector3i(-1, -1, -1))
			match pose.track_get_type(index):
				Animation.TYPE_POSITION_3D:
					channels.x = index
				Animation.TYPE_ROTATION_3D:
					channels.y = index
				Animation.TYPE_SCALE_3D:
					channels.z = index
			tracks[bone] = channels
		_weapon_tracks[clip] = tracks


func _cache_muzzle_distances() -> void:
	var muzzle: Node3D = _model.find_child("Muzzle", true, false)
	var palm := _skeleton.find_bone("Palm.R")
	for dir in RECOIL.size():
		_pose_weapon(RECOIL[dir], 0.0)
		var gun := _skeleton.get_bone_global_pose(palm)
		var tip := to_local(_skeleton.to_global(gun * muzzle.position))
		var from := Vector2(0, 1.15 if dir == Melee.Dir.SIDE else 0.9)
		_muzzle_distances.append((Vector2(tip.x, tip.y) - from).dot(Melee.vector(dir, 1)))


func shot_muzzle(gun: Gun, origin: Vector2) -> Vector2:
	return origin + gun.vector() * _muzzle_distances[gun.dir]


func update_pose(hero: Player, delta: float, blink: bool) -> void:
	_model.visible = not blink
	var motor := hero.motor
	var melee := hero.melee
	_update_sweep(melee, blink)
	_weapon_clip = &""
	_reload_clip_mesh.hide()
	_recoil = minf(_recoil + delta, RECOIL_TIME)
	_side_aim_time = move_toward(_side_aim_time, 0.0, delta)
	if hero.gun.just_fired() and delta > 0.0:
		_recoil = 0.0
		_side_aim_time = 0.36
	var direction := motor.facing
	if motor.is_stunned():
		_play(&"hurt", direction, delta / motor.hurt_stun)
	elif motor.is_dodging():
		_play(&"dodge", direction, delta / motor.dodge_duration)
	elif melee.is_swinging():
		# The Blender clips place the strike at frame 3 and the follow-through at frame 12.
		var phase_frames := Vector2(0, 3)
		match melee.phase:
			Melee.Phase.ACTIVE:
				phase_frames = Vector2(3, 12)
			Melee.Phase.RECOVERY:
				phase_frames = Vector2(12, 28)
		var frame := lerpf(phase_frames.x, phase_frames.y, melee.phase_progress())
		_play(STRIKES[melee.dir], melee.facing, 0.0, false, frame / 28.0)
		return
	elif motor.is_clinging() and not hero.gun.just_fired():
		_play(&"wall_cling", -hero.wall_side, delta, true)
		return
	elif not hero.is_on_floor():
		_play(&"jump" if hero.velocity.y > 0.0 else &"fall", direction, delta / 0.18)
	elif absf(hero.velocity.x) > 0.1:
		_play(&"run", direction, delta * absf(hero.velocity.x) / 4.8, true)
	else:
		_play(&"idle", direction, delta, true)
	if not (motor.is_stunned() or motor.is_dodging()):
		_update_weapon(hero.gun)


func _play(clip: StringName, facing: int, step: float, loop := false, progress := -1.0) -> void:
	# Match the facing used to author the shoulders and barrel axis in Blender.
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


func _update_weapon(gun: Gun) -> void:
	if gun.is_reloading():
		_pose_weapon(&"reload", gun.reload_progress())
	elif _recoil < RECOIL_TIME:
		_pose_weapon(RECOIL[gun.dir], _recoil / RECOIL_TIME)
	elif gun.dir != Melee.Dir.SIDE or _side_aim_time > 0.0 or Input.is_action_pressed(Controls.FIRE):
		_pose_weapon(AIM[gun.dir], 0.0)
	else:
		_pose_weapon(&"carry", 0.0)


func _pose_weapon(clip: StringName, progress: float) -> void:
	_weapon_clip = clip
	_reload_clip_mesh.visible = clip == &"reload" and progress >= 0.42 and progress < 0.62
	var animation := _animation.get_animation(clip)
	var time := animation.length * progress
	var tracks: Dictionary = _weapon_tracks[clip]
	for bone: int in tracks:
		var channels: Vector3i = tracks[bone]
		var rest := _skeleton.get_bone_rest(bone)
		var position := rest.origin if channels.x == -1 else animation.position_track_interpolate(channels.x, time)
		var rotation := rest.basis.get_rotation_quaternion() if channels.y == -1 else animation.rotation_track_interpolate(channels.y, time)
		var scale := rest.basis.get_scale() if channels.z == -1 else animation.scale_track_interpolate(channels.z, time)
		var pose := Transform3D(Basis(rotation).scaled_local(scale), position)
		if bone == _spine:
			# Retain the lower-body clip and place the upper body on the authored aim
			# line even when the running or jumping hips tilt beneath it.
			var hip_pose := _skeleton.get_bone_global_pose(_spine_parent)
			pose = hip_pose.affine_inverse() * _spine_parent_rest * pose
		_skeleton.set_bone_pose(bone, pose)


func _update_sweep(melee: Melee, blink: bool) -> void:
	_sweep.visible = melee.is_active() and not blink
	if not _sweep.visible:
		return
	var angle := melee.strike_vector().angle()
	var reach := melee.side_reach
	var half_width := melee.side_height * 0.5
	match melee.dir:
		Melee.Dir.UP:
			reach = melee.up_reach
			half_width = melee.up_width * 0.5
		Melee.Dir.DOWN:
			reach = melee.down_reach
			half_width = melee.down_width * 0.5
	_sweep.position.y = 0.9 + (melee.side_offset_y if melee.dir == Melee.Dir.SIDE else 0.0)
	_sweep.basis = Basis(Vector3.BACK, angle).scaled_local(Vector3(reach, half_width, 1))
	_sweep_material.albedo_color.a = 0.85 - 0.60 * melee.phase_progress()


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
