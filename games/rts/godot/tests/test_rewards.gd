extends SceneTree

const BaseScene = preload("res://scenes/base.tscn")
const Combat = preload("res://scripts/combat.gd")
const Placement = preload("res://scripts/placement.gd")
const Profile = preload("res://scripts/profile.gd")
const RunState = preload("res://scripts/run_state.gd")
const Rewards = preload("res://scripts/rewards.gd")

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var profile_path := "user://reward-test-%d.cfg" % OS.get_process_id()
	var base = BaseScene.instantiate()
	root.add_child(base)
	base.set_physics_process(false)
	var profile := Profile.new(profile_path)
	var run := RunState.new(base.placement, profile)
	base.run = run
	_expect(run.rewards.pool == ["spike_trap", "reinforcement"], "A new profile starts with the base pool.")
	_expect(not run.tower_earned, "Wave 1 starts with only a barricade.")
	_expect(run.start_wave(71), "Start Wave 1 with the barricade in reserve.")
	_finish(run)
	base._finish_wave()
	_expect(run.tower_earned and base.tower_button.visible, "Surviving Wave 1 grants a Watchtower.")
	_expect(base.placement.barricade_cell == Placement.NO_CELL and base.place_button.visible,
		"The unused barricade remains available.")
	_expect(run.start_wave(71), "Start Wave 2 with both pieces in reserve.")
	_finish(run)
	base._finish_wave()
	_expect(run.tower_earned and base.placement.watchtower_cell == Placement.NO_CELL and base.tower_button.visible,
		"The unused Watchtower remains available.")
	var offers := run.rewards.offers.duplicate()
	_expect(offers.size() == 2 and offers[0] != offers[1], "Wave 2 offers two distinct pieces.")
	_expect(base.reward_choice.visible and base.wave_button.disabled and not run.start_wave(71),
		"Wave 3 waits for a claim in both the HUD and simulation.")
	if offers.size() == 2:
		base.offer_buttons[offers.find("spike_trap")].pressed.emit()
		_expect(run.rewards.reserve == "spike_trap" and not run.rewards.claim("reinforcement"),
			"Only one offer can be claimed.")
		_expect(not base.reward_choice.visible and not base.wave_button.disabled,
			"Claiming re-enables Start Wave and closes the offers.")
		base.reward_button.pressed.emit()
		_expect(base._place_piece(Vector2i(44, 49)), "The claimed trap snaps to a valid cell.")
		base._cancel_placement()
		_expect(base.placement.trap_cell == Vector2i(44, 49) and run.combat.trap_charges == 5,
			"Placing the trap consumes the reward and arms it.")
	base.tower_button.pressed.emit()
	_expect(not base._place_piece(Vector2i(44, 49)), "The Watchtower cannot overlap a trap.")
	_expect(base._place_piece(Vector2i(49, 48)), "The Watchtower snaps to a valid cell.")
	base._cancel_placement()
	_expect(run.start_wave(71), "The chosen reward unlocks Wave 3.")
	_finish(run)
	_expect(run.phase == RunState.Phase.SURVIVED and run.combat.tower_shot_count > 0,
		"The placed Watchtower fires automatically during a cleared Wave 3.")
	_expect(run.can_prepare() and run.wave_number == 3, "The reward path reaches preparation for Wave 4.")

	var fresh_board := Placement.new(base.map_rows.strip_edges().split("\n"), base.HEADQUARTERS)
	var restarted := RunState.new(fresh_board, Profile.new(profile_path))
	_expect("heavy_trap" in restarted.rewards.pool and "heavy_trap" not in run.rewards.pool,
		"Wave 2 expands the pool only for later runs, including after loading from disk.")
	_expect(not restarted.tower_earned and fresh_board.barricade_cell == Placement.NO_CELL,
		"The unlocked reward keeps the initial barricade and Watchtower sequence.")
	_expect(restarted.start_wave(71), "Start the new run.")
	_finish(restarted)
	_expect(restarted.tower_earned and restarted.rewards.offers.is_empty(),
		"Even after unlocking the heavy trap, Wave 1 grants the fixed Watchtower.")

	var reinforce := RunState.new(fresh_board)
	fresh_board.place_or_move(Vector2i(49, 48))
	reinforce.rewards.reserve = Rewards.REINFORCEMENT
	_expect(not reinforce.place_reward(Vector2i(44, 49)), "A standing barricade is the target of an upgrade.")
	_expect(reinforce.place_reward(Vector2i(49, 48)), "Reinforcement applies on the barricade cell.")
	_expect(reinforce.start_wave(71) and reinforce.combat.barricade_hp == Combat.BARRICADE_MAX_HP + Combat.REINFORCEMENT_HP,
		"The upgrade enters combat with the increased HP.")
	reinforce.combat.barricade_hp -= 5.0
	_finish(reinforce)
	var hp := reinforce.combat.barricade_hp
	_expect(reinforce.start_wave(71) and reinforce.combat.barricade_hp == hp and hp < reinforce.barricade_max_hp,
		"Surviving barricades carry damage into the next wave.")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile_path))
	if _failures == 0:
		print("LP3D4 Watchtower, rewards, persistence, and three-wave checks passed.")
	quit(0 if _failures == 0 else 1)


func _finish(run: RunState) -> void:
	for i in 2700:
		if run.phase != RunState.Phase.WAVE:
			return
		run.step()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
