extends RefCounted

const Placement = preload("res://scripts/placement.gd")
const FlowField = preload("res://scripts/flow_field.gd")
const Horde = preload("res://scripts/horde.gd")
const Combat = preload("res://scripts/combat.gd")
const Profile = preload("res://scripts/profile.gd")
const Rewards = preload("res://scripts/rewards.gd")
const WAVE_SIZE := 12
const WAVE_SIZES := [WAVE_SIZE, 18, 24, 30]
const FOCUS_WAVE := 4
const TICK_SECONDS := 1.0 / 30.0
const SPAWN_INTERVALS := [9, 24, 20, 17]
const ROUTE_REFRESH_INTERVAL := 15
const EDGE_NAMES := ["North", "East", "South", "West"]

enum Phase { PREPARATION, WAVE, SURVIVED, DEFEAT }

var phase := Phase.PREPARATION
var attack_edge := -1
var approach_cell := Placement.NO_CELL
var horde := Horde.new()
var combat := Combat.new()
var hq_center: Vector2
var spawned := 0
var wave_number := 0
var tower_earned := false
var barricade_destroyed := false
var barricade_max_hp := Combat.BARRICADE_MAX_HP
var rewards: Rewards
var profile: Profile
var _placement: Placement
var _flow: FlowField
var _barricade := Placement.NO_CELL
var _rng := RandomNumberGenerator.new()
var _entries: Array[Vector2i] = []
var _tick := 0
var _route_cost := 0
var _next_route_refresh := 0
var _reserve_barricade_hp := Combat.BARRICADE_MAX_HP


func _init(placement: Placement, player_profile: Profile = null) -> void:
	_placement = placement
	profile = player_profile if player_profile != null else Profile.new("")
	rewards = Rewards.new(profile.waves_survived)
	hq_center = Vector2(placement.headquarters.position) + Vector2(placement.headquarters.size) * 0.5
	var terrain := PackedByteArray()
	terrain.resize(placement.bounds.get_area())
	for y in placement.bounds.size.y:
		for x in placement.bounds.size.x:
			var cell := Vector2i(x, y)
			terrain[y * placement.bounds.size.x + x] = int(placement.terrain_at(cell) in "~#")
	_flow = FlowField.new(placement.bounds, terrain)


func can_prepare() -> bool:
	return phase == Phase.PREPARATION or (phase == Phase.SURVIVED and wave_number < WAVE_SIZES.size())


func barricade_hp() -> float:
	return _reserve_barricade_hp


func can_focus_fire() -> bool:
	return phase == Phase.WAVE and wave_number == FOCUS_WAVE and _placement.watchtower_cell != Placement.NO_CELL


func order_focus_fire(slot: int) -> bool:
	if not can_focus_fire():
		return false
	var origin := Vector2(_placement.watchtower_cell) + Vector2(0.5, 0.5)
	return combat.focus_fire.order(horde, slot, origin, Combat.WATCHTOWER_RANGE)


func place_reward(cell: Vector2i) -> bool:
	if not can_prepare() or rewards.reserve.is_empty():
		return false
	if not reward_blocked_reason(cell).is_empty():
		return false
	if rewards.reserve == Rewards.REINFORCEMENT:
		if _placement.barricade_cell == Placement.NO_CELL:
			_placement.barricade_cell = cell
		barricade_max_hp = Combat.BARRICADE_MAX_HP + Combat.REINFORCEMENT_HP
		_reserve_barricade_hp = barricade_max_hp if barricade_destroyed else _reserve_barricade_hp + Combat.REINFORCEMENT_HP
		barricade_destroyed = false
		combat.barricade_hp = _reserve_barricade_hp
	else:
		_placement.trap_cell = cell
		combat.trap_charges = rewards.charges(rewards.reserve)
	rewards.reserve = ""
	return true


func reward_blocked_reason(cell: Vector2i) -> String:
	var reinforcement := rewards.reserve == Rewards.REINFORCEMENT
	if reinforcement and _placement.barricade_cell != Placement.NO_CELL and cell != _placement.barricade_cell:
		return "Choose the barricade to reinforce"
	return _placement.blocked_reason(cell, "reinforcement" if reinforcement else "trap")


func start_wave(seed_value: int) -> bool:
	if not can_prepare() or not rewards.offers.is_empty():
		return false
	_rng.seed = seed_value
	_barricade = _placement.barricade_cell
	combat.barricade_hp = _reserve_barricade_hp if _barricade != Placement.NO_CELL else 0.0
	_tick = 0
	_rebuild_route()
	var first_edge := _rng.randi_range(0, 3)
	for offset in 4:
		var edge := (first_edge + offset) % 4
		_entries = _entry_cells(edge)
		if not _entries.is_empty():
			spawned = 0
			wave_number += 1
			attack_edge = edge
			approach_cell = _entries[0]
			phase = Phase.WAVE
			return true
	return false


func zombies_remaining() -> int:
	return WAVE_SIZES[maxi(0, wave_number - 1)] - spawned + horde.positions.size()


func step() -> void:
	if phase != Phase.WAVE:
		return
	var wave_index := wave_number - 1
	if spawned < WAVE_SIZES[wave_index] and _tick % SPAWN_INTERVALS[wave_index] == 0:
		var entry: Vector2i = _entries[_rng.randi_range(0, _entries.size() - 1)]
		var offset := Vector2(_rng.randf_range(-0.25, 0.25), _rng.randf_range(-0.25, 0.25))
		horde.spawn(_flow, entry, offset, _rng.randf_range(2.8, 3.7))
		spawned += 1

	var attackers := horde.advance(_flow, _placement.headquarters, _barricade, TICK_SECONDS)
	combat.step(horde, hq_center, attackers, TICK_SECONDS, _placement.watchtower_cell, _placement.trap_cell)
	_tick += 1
	if _barricade != Placement.NO_CELL:
		_reserve_barricade_hp = combat.barricade_hp
		if combat.barricade_hp <= 0.0:
			_barricade = Placement.NO_CELL
			_placement.barricade_cell = Placement.NO_CELL
			barricade_destroyed = true
			_rebuild_route()
	if combat.trap_charges == 0:
		_placement.trap_cell = Placement.NO_CELL
	if combat.hq_hp <= 0.0:
		phase = Phase.DEFEAT
		combat.focus_fire.target_id = -1
	elif zombies_remaining() == 0:
		phase = Phase.SURVIVED
		attack_edge = -1
		approach_cell = Placement.NO_CELL
		profile.record_wave(wave_number)
		match wave_number:
			1:
				tower_earned = true
			2:
				rewards.roll(_rng)
	elif _tick >= _next_route_refresh and _route_cost != combat.breach_cost():
		_rebuild_route()


func _rebuild_route() -> void:
	_route_cost = combat.breach_cost()
	_flow.rebuild(_placement.headquarters, _barricade, _route_cost)
	_next_route_refresh = _tick + ROUTE_REFRESH_INTERVAL


func _entry_cells(edge: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var horizontal := edge == 0 or edge == 2
	var size := _placement.bounds.size
	var length := size.x if horizontal else size.y
	var along := hq_center.x if horizontal else hq_center.y
	var center := clampi(floori(along) + _rng.randi_range(-8, 8), 0, length - 1)
	var fixed := 0 if edge == 0 or edge == 3 else (size.y - 1 if horizontal else size.x - 1)
	for radius in length:
		for coordinate in [center - radius, center + radius]:
			if coordinate < 0 or coordinate >= length:
				continue
			var cell := Vector2i(coordinate, fixed) if horizontal else Vector2i(fixed, coordinate)
			var distance := _flow.distance[_flow.index(cell)]
			if distance == FlowField.UNREACHABLE or distance == 0 or cell == _barricade or cell in result:
				continue
			if not result.is_empty() and absi(cell.x - result[0].x) + absi(cell.y - result[0].y) > 5:
				return result
			result.append(cell)
			if result.size() == 5:
				return result
	return result
