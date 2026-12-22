extends SceneTree

const BaseScene = preload("res://scenes/base.tscn")
const Combat = preload("res://scripts/combat.gd")
const FlowField = preload("res://scripts/flow_field.gd")
const Horde = preload("res://scripts/horde.gd")
const Placement = preload("res://scripts/placement.gd")
const RunState = preload("res://scripts/run_state.gd")

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_target_identity_and_range()
	await _test_four_waves()
	await _test_defeat_and_replay()
	if _failures == 0:
		print("LP3D5 focus fire, four-wave checkpoint, defeat, and replay checks passed.")
	quit(0 if _failures == 0 else 1)


func _test_target_identity_and_range() -> void:
	var terrain := PackedByteArray()
	terrain.resize(16)
	var flow := FlowField.new(Rect2i(0, 0, 16, 1), terrain)
	var horde := Horde.new()
	for x in [1, 2, 6, 12]:
		horde.spawn(flow, Vector2i(x, 0), Vector2.ZERO, 0.0)
	var combat := Combat.new()
	var tower := Vector2i.ZERO
	var center := Vector2(0.5, 0.5)
	var remote_hq := Vector2(100, 0)
	var radius := Combat.WATCHTOWER_RANGE
	var focus := combat.focus_fire
	_expect(not focus.order(horde, -1, center, radius), "Reject a missing zombie.")
	_expect(not focus.order(horde, 3, center, radius), "Reject a zombie outside Watchtower range.")
	_expect(focus.order(horde, 2, center, radius), "Accept a living zombie in range.")
	combat.step(horde, remote_hq, Vector2i.ZERO, Combat.TOWER_INTERVAL, tower)
	_expect(combat.tower_shot_target == Vector2(6.5, 0.5), "Focus overrides the closest zombie.")
	horde.hurt(0)
	horde.hurt(0)
	horde.hurt(0)
	horde.hurt(0)
	_expect(horde.positions[0] == Vector2(6.5, 0.5), "The focused zombie moved to a different dense slot.")
	combat.step(horde, remote_hq, Vector2i.ZERO, Combat.TOWER_INTERVAL, tower)
	_expect(combat.tower_shot_target == Vector2(6.5, 0.5) and focus.target_id == -1,
		"Focus follows the same zombie through compaction and clears after its death.")
	combat.step(horde, remote_hq, Vector2i.ZERO, Combat.TOWER_INTERVAL, tower)
	_expect(combat.tower_shot_target == Vector2(2.5, 0.5), "The next shot falls back to automatic fire.")
	horde.spawn(flow, Vector2i(7, 0), Vector2.ZERO, 0.0)
	_expect(focus.order(horde, 1, center, radius), "A second live target can be ordered.")
	horde.positions[1] = Vector2(9.5, 0.5)
	combat.step(horde, remote_hq, Vector2i.ZERO, Combat.TOWER_INTERVAL, tower)
	_expect(focus.target_id == -1 and combat.tower_shot_target == Vector2(2.5, 0.5),
		"Moving out of range clears focus and falls back on the same shot.")


func _test_four_waves() -> void:
	var base = BaseScene.instantiate()
	root.add_child(base)
	base.set_physics_process(false)
	var run := RunState.new(base.placement)
	base.run = run
	var tower_cell := Vector2i(49, 48)
	for number in range(1, 5):
		_expect(run.can_prepare() and not run.can_focus_fire(), "Focus fire is unavailable during preparation.")
		_expect(run.start_wave(71), "Start Wave %d." % number)
		_expect(run.can_focus_fire() == (number == 4), "Focus fire is exclusive to Wave 4 with a Watchtower.")
		if number == 4:
			base.placement.watchtower_cell = Placement.NO_CELL
			_expect(not run.can_focus_fire() and not run.order_focus_fire(0), "Wave 4 with a tower in reserve cannot focus.")
			base.placement.watchtower_cell = tower_cell
			base._draw_combat()
			_expect(base.focus_button.visible, "The HUD exposes the Wave 4 order.")
			var hotkey := InputEventKey.new()
			hotkey.physical_keycode = KEY_Q
			hotkey.pressed = true
			root.push_input(hotkey, true)
			_expect(base._focus_range.visible, "Q shows the tower's range.")
			_click_target(base, run, tower_cell)
		_finish(run)
		_expect(run.phase == RunState.Phase.SURVIVED, "Fixed-seed Wave %d resolves in survival." % number)
		base._draw_combat()
		base._finish_wave()
		if number == 1:
			base.tower_button.pressed.emit()
			_expect(base._place_piece(tower_cell), "Place the earned Watchtower for subsequent waves.")
			base._cancel_placement()
		if number == 2:
			base.offer_buttons[0].pressed.emit()
			_expect(run.rewards.offers.is_empty(), "Claim a reward before Wave 3.")
	_expect(run.wave_number == 4 and not run.can_prepare() and not run.start_wave(71), "Wave 4 ends at the checkpoint.")
	_expect(base.phase_label.text == "Wave 4 survived" and base.wave_button.text == "New run"
		and not base.focus_button.visible, "The checkpoint offers replay and closes focus fire.")
	base.queue_free()
	await process_frame


func _click_target(base: Node, run: RunState, tower: Vector2i) -> void:
	var center := Vector2(tower) + Vector2(0.5, 0.5)
	for i in 2000:
		if run.phase != RunState.Phase.WAVE:
			break
		run.step()
		for point in run.horde.positions:
			if center.distance_to(point) > Combat.WATCHTOWER_RANGE:
				continue
			var click := InputEventMouseButton.new()
			click.pressed = true
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = base.camera.unproject_position(Vector3(point.x, 0.48, point.y))
			root.push_input(click, true)
			_expect(not base._aiming and base._focus_marker.visible,
				"A projected zombie click locks focus and marks the target.")
			return
	_expect(false, "Wave 4 supplies an in-range target to click.")


func _test_defeat_and_replay() -> void:
	change_scene_to_packed(BaseScene)
	await scene_changed
	var base = current_scene
	var run := RunState.new(base.placement)
	base.run = run
	run.start_wave(71)
	run.combat.hq_hp = 0.01
	_finish(run)
	base._draw_combat()
	base._finish_wave()
	_expect(run.phase == RunState.Phase.DEFEAT and base.phase_label.text == "Headquarters lost",
		"HQ destruction shows defeat.")
	base.wave_button.pressed.emit()
	await scene_changed
	_expect(current_scene.run.wave_number == 0 and current_scene.run.combat.hq_hp == Combat.HQ_MAX_HP,
		"Replay returns to Wave 1 with a fresh HQ.")


func _finish(run: RunState) -> void:
	for i in 2700:
		if run.phase != RunState.Phase.WAVE:
			return
		run.step()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
