extends Node3D

const Placement = preload("res://scripts/placement.gd")
const RunState = preload("res://scripts/run_state.gd")
const Combat = preload("res://scripts/combat.gd")
const Profile = preload("res://scripts/profile.gd")
const HEADQUARTERS := Rect2i(45, 47, 3, 3)
const MAP_PLANE := Plane(Vector3.UP, 0.0)
const TERRAIN_COLORS := {
	".": Color("#435641"),
	"f": Color("#70674b"),
	"=": Color("#595b59"),
	"T": Color("#344b36"),
	"#": Color("#5e5147"),
	"~": Color("#355d68"),
}

@export_multiline var map_rows: String

@onready var camera: Camera3D = $Camera
@onready var place_button: Button = %Place
@onready var undo_button: Button = %Undo
@onready var status: Label = %Status
@onready var wave_button: Button = %WaveAction
@onready var approach_button: Button = %Approach
@onready var focus_button: Button = %FocusFire
@onready var focus_hint: Label = %FocusHint
@onready var phase_label: Label = %Phase
@onready var wave_info: Label = %WaveInfo
@onready var controls_hint: Label = $HUD/Controls/Label
@onready var tower_button: Button = %Watchtower
@onready var reward_button: Button = %RewardPiece
@onready var reward_choice: PanelContainer = %RewardChoice
@onready var offer_buttons: Array[Button] = [%OfferOne, %OfferTwo]

var placement: Placement
var run: RunState
var _focus: Vector3
var _placing := false
var _piece := "barricade"
var _grid: MeshInstance3D
var _preview: MeshInstance3D
var _valid := StandardMaterial3D.new()
var _invalid := StandardMaterial3D.new()
var _barricade := Node3D.new()
var _watchtower := Node3D.new()
var _trap := Node3D.new()
var _zombie_bodies: MultiMesh
var _zombie_heads: MultiMesh
var _tracer: MeshInstance3D
var _tracer_time := 0.0
var _visible_shot := 0
var _tower_tracer: MeshInstance3D
var _tower_tracer_time := 0.0
var _visible_tower_shot := 0
var _wave_time := 0.0
var _aiming := false
var _focus_range: MeshInstance3D
var _focus_marker: MeshInstance3D


func _ready() -> void:
	placement = Placement.new(map_rows.strip_edges().split("\n"), HEADQUARTERS)
	run = RunState.new(placement, Profile.new())
	_draw_map()
	_draw_headquarters()
	_create_placement_view()
	_create_combat_view()
	place_button.pressed.connect(_toggle_placement)
	undo_button.pressed.connect(_undo)
	wave_button.pressed.connect(_wave_action)
	approach_button.pressed.connect(_view_approach)
	focus_button.pressed.connect(_toggle_focus_fire)
	tower_button.pressed.connect(_toggle_placement.bind("watchtower"))
	reward_button.pressed.connect(_toggle_placement.bind("reward"))
	for i in offer_buttons.size():
		offer_buttons[i].pressed.connect(_claim_reward.bind(i))
	_recenter()
	_refresh_placement()


func _process(delta: float) -> void:
	var pan := Vector3.ZERO
	pan.x = float(_key_down(KEY_D, KEY_RIGHT)) - float(_key_down(KEY_A, KEY_LEFT))
	pan.z = float(_key_down(KEY_S, KEY_DOWN)) - float(_key_down(KEY_W, KEY_UP))
	if pan != Vector3.ZERO:
		_pan(pan.normalized() * camera.size * delta)
	if _placing:
		_update_preview()
	if _tracer_time > 0.0:
		_tracer_time -= delta
		if _tracer_time <= 0.0:
			_tracer.hide()
	if _tower_tracer_time > 0.0:
		_tower_tracer_time -= delta
		if _tower_tracer_time <= 0.0:
			_tower_tracer.hide()


func _physics_process(delta: float) -> void:
	if run.phase != RunState.Phase.WAVE:
		return
	_wave_time += delta
	while _wave_time >= RunState.TICK_SECONDS and run.phase == RunState.Phase.WAVE:
		run.step()
		_wave_time -= RunState.TICK_SECONDS
		_draw_combat()
		if run.phase != RunState.Phase.WAVE:
			_finish_wave()


func _wave_action() -> void:
	if not run.can_prepare():
		if run.phase != RunState.Phase.WAVE:
			get_tree().reload_current_scene()
		return
	if not run.start_wave(randi()):
		return
	_wave_time = 0.0
	_placing = false
	_grid.hide()
	_preview.hide()
	place_button.hide()
	undo_button.hide()
	tower_button.hide()
	reward_button.hide()
	approach_button.show()
	wave_button.hide()
	wave_info.show()
	phase_label.text = "Wave %d" % run.wave_number
	controls_hint.text = "Pan  WASD / middle drag     Zoom  wheel\nCenter HQ  F"
	_draw_combat()


func _finish_wave() -> void:
	approach_button.hide()
	wave_button.show()
	if not run.can_prepare():
		phase_label.text = "Headquarters lost" if run.phase == RunState.Phase.DEFEAT else "Wave 4 survived"
		wave_button.text = "New run"
		return
	phase_label.text = "Prepare for Wave %d" % (run.wave_number + 1)
	wave_info.text = "HQ  %d / %d" % [ceili(run.combat.hq_hp), int(Combat.HQ_MAX_HP)]
	if run.wave_number == 1:
		wave_info.text += "\nWatchtower earned"
	controls_hint.text = "Pan  WASD / middle drag     Zoom  wheel\nCenter HQ  F     Cancel  Esc / right click"
	_refresh_placement()
	_refresh_rewards()


func _refresh_rewards() -> void:
	reward_choice.visible = not run.rewards.offers.is_empty()
	wave_button.disabled = reward_choice.visible
	wave_button.text = "Start Wave %d" % (run.wave_number + 1)
	for i in run.rewards.offers.size():
		var id := run.rewards.offers[i]
		offer_buttons[i].text = "%s\n%s" % [run.rewards.piece_name(id), run.rewards.description(id)]


func _claim_reward(index: int) -> void:
	if run.can_prepare() and index < run.rewards.offers.size():
		if run.rewards.claim(run.rewards.offers[index]):
			_refresh_rewards()
			_refresh_placement()


func _view_approach() -> void:
	var entry := _cell_center(run.approach_cell)
	var inward := [Vector3.BACK, Vector3.LEFT, Vector3.FORWARD, Vector3.RIGHT]
	_focus = entry + inward[run.attack_edge] * 7.0
	_pan(Vector3.ZERO)


func _key_down(letter: Key, arrow: Key) -> bool:
	return Input.is_physical_key_pressed(letter) or Input.is_physical_key_pressed(arrow)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_B:
				_toggle_placement()
			KEY_ESCAPE:
				if _aiming:
					_toggle_focus_fire()
				else:
					_cancel_placement()
			KEY_Z:
				_undo()
			KEY_F:
				_recenter()
			KEY_Q:
				_toggle_focus_fire()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		var before: Vector3 = _ground_at(event.position - event.relative)
		var after: Vector3 = _ground_at(event.position)
		_pan(before - after)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_zoom(0.87)
			MOUSE_BUTTON_WHEEL_DOWN:
				_zoom(1.0 / 0.87)
			MOUSE_BUTTON_RIGHT:
				if _aiming:
					_toggle_focus_fire()
				else:
					_cancel_placement()
			MOUSE_BUTTON_LEFT:
				if _aiming:
					_pick_focus_target(event.position)
				elif _placing and _place_piece(_cell_at(event.position)):
					_cancel_placement()


func _toggle_focus_fire() -> void:
	if not run.can_focus_fire():
		return
	_aiming = not _aiming
	_refresh_focus_fire()


func _pick_focus_target(cursor: Vector2) -> void:
	var best := -1
	var best_distance := maxf(8.0, get_viewport().get_visible_rect().size.y * 0.38 / camera.size)
	for slot in run.horde.positions.size():
		var point := run.horde.positions[slot]
		var world := Vector3(point.x, 0.48, point.y)
		var distance := camera.unproject_position(world).distance_to(cursor)
		if distance <= best_distance:
			best = slot
			best_distance = distance
	if run.order_focus_fire(best):
		_aiming = false
		_refresh_focus_fire()
	else:
		focus_hint.text = "Outside Watchtower range" if best >= 0 else "Click a zombie in the ring"


func _refresh_focus_fire() -> void:
	var available := run.can_focus_fire()
	focus_button.visible = available
	if not available:
		_aiming = false
	focus_button.text = "Cancel aim" if _aiming else "Focus fire"
	_focus_range.visible = _aiming
	if _aiming:
		_focus_range.position = _cell_center(placement.watchtower_cell) + Vector3.UP * 0.07
	var slot := run.horde.slot_for(run.combat.focus_fire.target_id) if available else -1
	_focus_marker.visible = slot >= 0
	if _focus_marker.visible:
		var point := run.horde.positions[slot]
		_focus_marker.position = Vector3(point.x, 0.88, point.y)
	var show_hint := _aiming or _focus_marker.visible
	if show_hint and not focus_hint.visible:
		focus_hint.text = "Click a zombie in the ring"
	if _aiming and focus_hint.text == "Focused on a zombie":
		focus_hint.text = "Click a zombie in the ring"
	elif not _aiming and _focus_marker.visible:
		focus_hint.text = "Focused on a zombie"
	focus_hint.visible = show_hint


func _zoom(factor: float) -> void:
	camera.size = clampf(camera.size * factor, 12.0, 82.0)


func _recenter() -> void:
	_focus = _cell_center(HEADQUARTERS.get_center())
	camera.size = 23.0
	_pan(Vector3.ZERO)


func _pan(offset: Vector3) -> void:
	_focus += offset
	_focus.x = clampf(_focus.x, 0.0, placement.bounds.size.x)
	_focus.z = clampf(_focus.z, 0.0, placement.bounds.size.y)
	camera.position = _focus + camera.basis.z * 112.0


func _ground_at(screen: Vector2) -> Vector3:
	return MAP_PLANE.intersects_ray(camera.project_ray_origin(screen), camera.project_ray_normal(screen))


func _cell_at(screen: Vector2) -> Vector2i:
	var point := _ground_at(screen)
	return Vector2i(floori(point.x), floori(point.z))


func _cell_center(cell: Vector2i) -> Vector3:
	return Vector3(cell.x + 0.5, 0.0, cell.y + 0.5)


func _place_piece(cell: Vector2i) -> bool:
	if not run.can_prepare() or not _blocked_reason(cell).is_empty():
		return false
	match _piece:
		"watchtower":
			placement.watchtower_cell = cell
		"reward":
			return run.place_reward(cell)
		_:
			return placement.place_or_move(cell)
	return true


func _blocked_reason(cell: Vector2i) -> String:
	if _piece == "reward":
		return run.reward_blocked_reason(cell)
	return placement.blocked_reason(cell, _piece)


func _toggle_placement(piece := "barricade") -> void:
	if not run.can_prepare():
		return
	if piece == "barricade" and run.barricade_destroyed:
		return
	if piece == "watchtower" and not run.tower_earned:
		return
	if piece == "reward" and run.rewards.reserve.is_empty():
		return
	_placing = not _placing or _piece != piece
	_piece = piece
	_refresh_placement()


func _cancel_placement() -> void:
	if not run.can_prepare():
		return
	_placing = false
	_refresh_placement()


func _undo() -> void:
	if not run.can_prepare() or placement.barricade_cell == Placement.NO_CELL:
		return
	placement.undo()
	_cancel_placement()


func _refresh_placement() -> void:
	var placed := placement.barricade_cell != Placement.NO_CELL
	var tower_placed := placement.watchtower_cell != Placement.NO_CELL
	_refresh_structures()
	_grid.visible = _placing
	_preview.hide()
	place_button.visible = not run.barricade_destroyed
	undo_button.visible = place_button.visible
	tower_button.visible = run.tower_earned
	undo_button.disabled = not placed
	place_button.text = "Cancel" if _placing and _piece == "barricade" else ("Move barricade" if placed else "Place barricade")
	tower_button.text = "Cancel" if _placing and _piece == "watchtower" else ("Move Watchtower" if tower_placed else "Place Watchtower")
	reward_button.visible = not run.rewards.reserve.is_empty()
	if reward_button.visible:
		reward_button.text = "Cancel" if _placing and _piece == "reward" else "Place %s" % run.rewards.piece_name(run.rewards.reserve)
	status.text = _barricade_status()
	if _placing:
		_update_preview()


func _refresh_structures() -> void:
	_barricade.visible = placement.barricade_cell != Placement.NO_CELL
	_watchtower.visible = placement.watchtower_cell != Placement.NO_CELL
	_trap.visible = placement.trap_cell != Placement.NO_CELL
	if _barricade.visible:
		_barricade.position = _cell_center(placement.barricade_cell)
		_barricade.scale.y = run.barricade_max_hp / Combat.BARRICADE_MAX_HP
	if _watchtower.visible:
		_watchtower.position = _cell_center(placement.watchtower_cell)
	if _trap.visible:
		_trap.position = _cell_center(placement.trap_cell)


func _barricade_status() -> String:
	if run.barricade_destroyed:
		return "Barricade destroyed"
	if placement.barricade_cell == Placement.NO_CELL:
		return "1 barricade in reserve"
	if run.wave_number == 0:
		return "Barricade placed"
	return "Barricade  %d / %d" % [ceili(run.barricade_hp()), int(run.barricade_max_hp)]


func _update_preview() -> void:
	var cursor := get_viewport().get_mouse_position()
	var cell := _cell_at(cursor)
	_preview.visible = (
		get_viewport().get_visible_rect().has_point(cursor)
		and get_viewport().gui_get_hovered_control() == null
		and placement.bounds.has_point(cell)
	)
	if not _preview.visible:
		status.text = "Choose a cell"
		return
	var reason := _blocked_reason(cell)
	_preview.position = _cell_center(cell) + Vector3.UP * 0.035
	_preview.material_override = _valid if reason.is_empty() else _invalid
	status.text = "Click to place" if reason.is_empty() else reason


func _create_combat_view() -> void:
	_zombie_bodies = _zombie_mesh(Vector3(0.35, 0.52, 0.29), Color("#704353"))
	_zombie_heads = _zombie_mesh(Vector3(0.24, 0.24, 0.23), Color("#b5bf81"))
	var beam := BoxMesh.new()
	beam.size = Vector3(0.055, 0.055, 1)
	_tracer = _mesh_instance(beam, _material(Color("#ffe6a0"), true))
	_tracer.hide()
	_tower_tracer = _mesh_instance(beam, _material(Color("#a9eaff"), true))
	_tower_tracer.hide()
	_focus_range = _make_ring(Combat.WATCHTOWER_RANGE)
	_focus_marker = _make_ring(0.39)


func _make_ring(radius: float) -> MeshInstance3D:
	var ring := ImmediateMesh.new()
	ring.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in range(65):
		var angle := TAU * float(i) / 64.0
		ring.surface_add_vertex(Vector3(cos(angle) * radius, 0.0, sin(angle) * radius))
	ring.surface_end()
	var view := _mesh_instance(ring, _material(Color("#93ecff"), true))
	view.hide()
	return view


func _zombie_mesh(dimensions: Vector3, color: Color) -> MultiMesh:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh.material = _material(color)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = RunState.WAVE_SIZES.max()
	batch.visible_instance_count = 0
	batch.custom_aabb = AABB(Vector3.ZERO, Vector3(placement.bounds.size.x, 2.0, placement.bounds.size.y))
	var view := MultiMeshInstance3D.new()
	view.multimesh = batch
	add_child(view)
	return batch


func _draw_combat() -> void:
	var zombies := run.horde.positions
	for i in zombies.size():
		var point := zombies[i]
		_zombie_bodies.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(point.x, 0.28, point.y)))
		_zombie_heads.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(point.x, 0.64, point.y)))
	_zombie_bodies.visible_instance_count = zombies.size()
	_zombie_heads.visible_instance_count = zombies.size()

	if run.combat.shot_count != _visible_shot:
		_visible_shot = run.combat.shot_count
		var from := Vector3(run.hq_center.x, 2.26, run.hq_center.y)
		_show_tracer(_tracer, from, run.combat.shot_target)
		_tracer_time = 0.12
	if run.combat.tower_shot_count != _visible_tower_shot:
		_visible_tower_shot = run.combat.tower_shot_count
		var from := _cell_center(placement.watchtower_cell) + Vector3.UP * 1.86
		_show_tracer(_tower_tracer, from, run.combat.tower_shot_target)
		_tower_tracer_time = 0.12

	wave_info.text = "HQ  %d / %d     Zombies  %d" % [
		ceili(run.combat.hq_hp), int(Combat.HQ_MAX_HP), run.zombies_remaining()]
	if run.attack_edge >= 0:
		wave_info.text = "Attack from %s\n" % RunState.EDGE_NAMES[run.attack_edge] + wave_info.text
	_refresh_structures()
	status.text = _barricade_status()
	if placement.trap_cell != Placement.NO_CELL:
		status.text += "\nTrap hits left  %d" % run.combat.trap_charges
	_refresh_focus_fire()


func _show_tracer(tracer: MeshInstance3D, from: Vector3, target: Vector2) -> void:
	var to := Vector3(target.x, 0.55, target.y)
	tracer.show()
	tracer.look_at_from_position(from.lerp(to, 0.5), to, Vector3.RIGHT if is_equal_approx(from.x, to.x) else Vector3.UP)
	tracer.scale = Vector3(1.0, 1.0, from.distance_to(to))


func _draw_map() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trees: Array[Transform3D] = []
	var trunks: Array[Transform3D] = []
	var rubble: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 132
	for y in placement.bounds.size.y:
		for x in placement.bounds.size.x:
			var cell := Vector2i(x, y)
			var terrain := placement.terrain_at(cell)
			var color: Color = TERRAIN_COLORS[terrain]
			var shade := rng.randf_range(0.965, 1.035)
			surface.set_color(Color(color.r * shade, color.g * shade, color.b * shade))
			var corner := Vector3(x, 0, y)
			for offset in [Vector3.ZERO, Vector3.RIGHT, Vector3.BACK,
					Vector3.RIGHT, Vector3.RIGHT + Vector3.BACK, Vector3.BACK]:
				surface.add_vertex(corner + offset)
			var center := _cell_center(cell)
			if terrain == "T":
				center += Vector3(rng.randf_range(-0.2, 0.2), 0.0, rng.randf_range(-0.2, 0.2))
				var scale := rng.randf_range(0.75, 1.25)
				trees.append(Transform3D(Basis.from_scale(Vector3.ONE * scale), center + Vector3.UP * scale))
				trunks.append(Transform3D(Basis.from_scale(Vector3.ONE * scale), center + Vector3.UP * 0.27 * scale))
			elif terrain == "#":
				var height := rng.randf_range(0.25, 0.85)
				var shape := Basis(Vector3.UP, rng.randf_range(-0.24, 0.24))
				shape = shape.scaled(Vector3(0.76, height, 0.66))
				rubble.append(Transform3D(shape, center + Vector3.UP * height * 0.5))
	var ground_material := _material(Color.WHITE, true)
	ground_material.vertex_color_use_as_albedo = true
	ground_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh_instance(surface.commit(), ground_material)

	var canopy := CylinderMesh.new()
	canopy.top_radius = 0.08
	canopy.bottom_radius = 0.45
	canopy.height = 1.25
	canopy.radial_segments = 5
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.08
	trunk.bottom_radius = 0.11
	trunk.height = 0.54
	trunk.radial_segments = 5
	_batch_mesh(canopy, trees, Color("#385740"))
	_batch_mesh(trunk, trunks, Color("#563f31"))
	_batch_mesh(BoxMesh.new(), rubble, Color("#837875"))


func _draw_headquarters() -> void:
	var center := _cell_center(HEADQUARTERS.get_center())
	_box(self, center + Vector3.UP * 0.08, Vector3(2.94, 0.16, 2.94), Color("#626360"))
	_box(self, center + Vector3.UP * 0.81, Vector3(2.54, 1.3, 2.32), Color("#92938a"))
	_box(self, center + Vector3.UP * 1.52, Vector3(2.68, 0.14, 2.48), Color("#c2bfb0"))
	_box(self, center + Vector3(0.62, 1.7, -0.5), Vector3(0.88, 0.25, 0.72), Color("#555e5d"))
	_box(self, center + Vector3(-0.68, 1.87, -0.55), Vector3(0.09, 0.58, 0.09), Color("#3d403b"))
	_box(self, center + Vector3(-0.64, 2.08, -0.55), Vector3(0.58, 0.08, 0.08), Color("#93826b"))
	_box(self, center + Vector3(0, 0.6, 1.17), Vector3(0.67, 0.89, 0.035), Color("#464b45"))
	for x in [-0.87, 0.87]:
		_box(self, center + Vector3(x, 0.96, 1.18), Vector3(0.44, 0.2, 0.04), Color("#3f494a"))
	var sign := Label3D.new()
	sign.text = "HQ"
	sign.font_size = 70
	sign.pixel_size = 0.01
	sign.outline_size = 0
	sign.modulate = Color("#404943")
	sign.rotation_degrees.x = -90.0
	sign.position = center + Vector3(0, 1.60, 0.45)
	add_child(sign)


func _create_placement_view() -> void:
	var lines := ImmediateMesh.new()
	var width := placement.bounds.size.x
	var height := placement.bounds.size.y
	lines.surface_begin(Mesh.PRIMITIVE_LINES)
	for x in range(width + 1):
		lines.surface_add_vertex(Vector3(x, 0.02, 0))
		lines.surface_add_vertex(Vector3(x, 0.02, height))
	for y in range(height + 1):
		lines.surface_add_vertex(Vector3(0, 0.02, y))
		lines.surface_add_vertex(Vector3(width, 0.02, y))
	lines.surface_end()
	_grid = _mesh_instance(lines, _material(Color(0.77, 0.86, 0.78, 0.32), true))

	var tile := PlaneMesh.new()
	tile.size = Vector2(0.94, 0.94)
	_valid = _material(Color(0.52, 0.91, 0.61, 0.66), true)
	_invalid = _material(Color(0.98, 0.36, 0.26, 0.75), true)
	# Show a rejected cell even when the structure occludes its footprint.
	_invalid.no_depth_test = true
	_preview = _mesh_instance(tile, _valid)

	add_child(_barricade)
	_box(_barricade, Vector3(0, 0.08, 0), Vector3(0.92, 0.16, 0.48), Color("#6a4e36"))
	_box(_barricade, Vector3(0, 0.35, 0), Vector3(0.91, 0.49, 0.25), Color("#aa7850"))
	_box(_barricade, Vector3(0, 0.57, 0), Vector3(0.87, 0.1, 0.31), Color("#d0a570"))
	for x in [-0.32, 0.32]:
		_box(_barricade, Vector3(x, 0.32, 0), Vector3(0.1, 0.63, 0.38), Color("#634d3d"))

	add_child(_watchtower)
	for x in [-0.36, 0.36]:
		for z in [-0.36, 0.36]:
			_box(_watchtower, Vector3(x, 0.78, z), Vector3(0.1, 1.56, 0.1), Color("#777d72"))
	_box(_watchtower, Vector3(0, 1.53, 0), Vector3(0.94, 0.18, 0.94), Color("#999f91"))
	_box(_watchtower, Vector3(0, 1.76, 0), Vector3(0.54, 0.29, 0.54), Color("#586961"))
	_box(_watchtower, Vector3(0, 1.91, -0.15), Vector3(0.13, 0.12, 0.74), Color("#adb8ac"))

	add_child(_trap)
	_box(_trap, Vector3(0, 0.04, 0), Vector3(0.87, 0.08, 0.87), Color("#6a5046"))
	for x in [-0.26, 0.0, 0.26]:
		for z in [-0.26, 0.0, 0.26]:
			_box(_trap, Vector3(x, 0.13, z), Vector3(0.07, 0.22, 0.07), Color("#abb0a8"))


func _box(parent: Node3D, at: Vector3, dimensions: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _material(color)
	instance.position = at
	parent.add_child(instance)


func _mesh_instance(mesh: Mesh, material: StandardMaterial3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	add_child(instance)
	return instance


func _batch_mesh(mesh: PrimitiveMesh, transforms: Array[Transform3D], color: Color) -> void:
	mesh.material = _material(color)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = transforms.size()
	for i in transforms.size():
		batch.set_instance_transform(i, transforms[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = batch
	add_child(instance)


func _material(color: Color, unlit := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if unlit:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material
