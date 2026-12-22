extends SceneTree

const BaseScene = preload("res://scenes/base.tscn")
const Placement = preload("res://scripts/placement.gd")
const RunState = preload("res://scripts/run_state.gd")
const FlowField = preload("res://scripts/flow_field.gd")
const Horde = preload("res://scripts/horde.gd")
const Combat = preload("res://scripts/combat.gd")

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_route_choices()
	_test_breach()
	await _test_map_and_controls()
	_test_defeat()
	if _failures == 0:
		print("LP3D2 route, breach, wave, and outcome checks passed.")
	quit(0 if _failures == 0 else 1)


func _test_route_choices() -> void:
	var terrain := PackedByteArray()
	terrain.resize(35)
	var flow := FlowField.new(Rect2i(0, 0, 7, 5), terrain)
	var headquarters := Rect2i(6, 2, 1, 1)
	var barricade := Vector2i(3, 2)
	var source := Vector2i(2, 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 110
	var combat := Combat.new()
	combat.barricade_hp = Combat.BARRICADE_MAX_HP
	flow.rebuild(headquarters, barricade, combat.breach_cost())
	var open_horde := Horde.new()
	var offset := Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2))
	open_horde.spawn(flow, source, offset, 3.0)
	var touched_hq := false
	var attacked_barricade := false
	for tick in 90:
		var attackers := open_horde.advance(flow, headquarters, barricade, RunState.TICK_SECONDS)
		touched_hq = touched_hq or attackers.x > 0
		attacked_barricade = attacked_barricade or attackers.y > 0
	_expect(touched_hq and not attacked_barricade, "A short detour beats the intact barricade.")

	combat.barricade_hp = 1.0
	flow.rebuild(headquarters, barricade, combat.breach_cost())
	_expect(flow.next[flow.index(source)] == flow.index(barricade), "The shortest route crosses the weakened barricade.")
	var breaching_horde := Horde.new()
	breaching_horde.spawn(flow, source, offset, 3.0)
	var damage := breaching_horde.advance(flow, headquarters, barricade, 0.2)
	_expect(damage == Vector2i(0, 1), "The zombie stops at the barricade and attacks it.")
	_expect(breaching_horde.positions[0].x < 3.0, "The zombie cannot walk inside the barricade.")


func _test_breach() -> void:
	var board := Placement.new(PackedStringArray(["########", "........", "########"]), Rect2i(7, 1, 1, 1))
	board.place_or_move(Vector2i(2, 1))
	var breach_run := RunState.new(board)
	_expect(breach_run.start_wave(310), "A barricaded corridor still connects the attack edge to HQ.")
	_expect(breach_run.attack_edge == 3, "The wave enters from the only usable edge.")
	breach_run.combat.barricade_hp = 1.0
	for tick in 70:
		breach_run.step()
	_expect(breach_run.combat.barricade_hp == 0.0, "The horde breaks the barricade during the wave.")
	_expect(breach_run._barricade == Placement.NO_CELL, "Destruction removes the cell from routing.")
	_expect(breach_run._flow.next[breach_run._flow.index(Vector2i(1, 1))] == breach_run._flow.index(Vector2i(2, 1)),
		"The old barricade cell is open after the breach.")
	_expect(breach_run.horde.positions.size() > 0 and breach_run.horde.positions[0].x > 2.0,
		"Zombies advance through the cleared cell.")


func _test_map_and_controls() -> void:
	var base = BaseScene.instantiate()
	root.add_child(base)
	current_scene = base
	await process_frame
	_expect(not base.wave_info.visible and base.run.attack_edge == -1, "The map hides the attack direction in preparation.")
	_expect(base.wave_button.visible, "The player can start Wave 1 from preparation.")
	for tick in 120:
		base.run.step()
	_expect(base.run.phase == RunState.Phase.PREPARATION and base.run.spawned == 0, "Waiting never starts the wave.")

	var clean_run := RunState.new(base.placement)
	var replay := RunState.new(base.placement)
	_expect(clean_run.start_wave(71) and replay.start_wave(71), "The full map can start Wave 1 without a barricade.")
	clean_run.step()
	replay.step()
	_expect(clean_run.attack_edge == replay.attack_edge and clean_run.horde.positions == replay.horde.positions,
		"Identical seeds repeat the attack direction and spawns.")
	_expect(not clean_run.start_wave(72), "A running wave cannot be restarted by the start action.")
	_step_until_resolved(clean_run)
	_expect(clean_run.phase == RunState.Phase.SURVIVED and clean_run.zombies_remaining() == 0,
		"HQ survives the fixed-seed full-map attack after clearing the wave.")
	_expect(clean_run.combat.shot_count >= RunState.WAVE_SIZE * 2, "Headquarters fires automatically to clear the zombies.")
	var shots := clean_run.combat.shot_count
	clean_run.step()
	_expect(clean_run.phase == RunState.Phase.SURVIVED and clean_run.combat.shot_count == shots,
		"Survival is terminal and does not keep firing.")

	var placed := Vector2i(49, 48)
	base.placement.place_or_move(placed)
	base.place_button.pressed.emit()
	base.wave_button.pressed.emit()
	_expect(base.run.phase == RunState.Phase.WAVE and base.wave_info.visible and not base._grid.visible,
		"Starting a placed-barricade wave reveals the approach and closes the grid.")
	_expect(base.run.combat.barricade_hp == Combat.BARRICADE_MAX_HP, "The placed barricade enters the wave intact.")
	base._toggle_placement()
	base._undo()
	_expect(not base._placing and base.placement.barricade_cell == placed, "Combat locks building and undo.")
	base.queue_free()


func _test_defeat() -> void:
	var board := Placement.new(PackedStringArray(["#####", ".....", "#####"]), Rect2i(2, 1, 1, 1))
	var pressured_run := RunState.new(board)
	_expect(pressured_run.start_wave(88), "The defeat fixture starts from a reachable edge.")
	pressured_run.combat.hq_hp = 1.0
	_step_until_resolved(pressured_run)
	_expect(pressured_run.phase == RunState.Phase.DEFEAT and pressured_run.combat.hq_hp == 0.0,
		"A zombie reaching the damaged HQ can end the wave in defeat.")
	var positions := pressured_run.horde.positions.duplicate()
	var spawned := pressured_run.spawned
	pressured_run.step()
	_expect(pressured_run.phase == RunState.Phase.DEFEAT and pressured_run.spawned == spawned
		and pressured_run.horde.positions == positions, "Defeat stops spawns, movement, and combat.")


func _step_until_resolved(run: RunState) -> void:
	for tick in 2700:
		if run.phase != RunState.Phase.WAVE:
			return
		run.step()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
