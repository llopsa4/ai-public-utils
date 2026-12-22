extends RefCounted

const Horde = preload("res://scripts/horde.gd")
const FocusFire = preload("res://scripts/focus_fire.gd")
const HQ_MAX_HP := 100.0
const BARRICADE_MAX_HP := 24.0
const HQ_RANGE := 6.0
const WATCHTOWER_RANGE := 8.0
const SHOT_INTERVAL := 0.4
const TOWER_INTERVAL := 0.5
const TRAP_INTERVAL := 0.3
const REINFORCEMENT_HP := 16.0
const ATTACK_DAMAGE_PER_SECOND := 3.0

var hq_hp := HQ_MAX_HP
var barricade_hp := 0.0
var shot_target := Vector2.ZERO
var shot_count := 0
var tower_shot_target := Vector2.ZERO
var tower_shot_count := 0
var focus_fire := FocusFire.new()
var trap_charges := 0
var _reload := 0.0
var _tower_reload := 0.0
var _trap_reload := 0.0


func breach_cost() -> int:
	return 2 + 5 * ceili(barricade_hp / 5.0) if barricade_hp > 0.0 else 0


func step(horde: Horde, headquarters_center: Vector2, attackers: Vector2i, delta: float,
		tower := Vector2i(-1, -1), trap := Vector2i(-1, -1)) -> void:
	hq_hp = maxf(0.0, hq_hp - attackers.x * ATTACK_DAMAGE_PER_SECOND * delta)
	barricade_hp = maxf(0.0, barricade_hp - attackers.y * ATTACK_DAMAGE_PER_SECOND * delta)
	_reload = maxf(0.0, _reload - delta)
	if hq_hp <= 0.0:
		return

	if _reload == 0.0:
		var target := _nearest(horde, headquarters_center, HQ_RANGE)
		if target >= 0:
			shot_target = horde.positions[target]
			shot_count += 1
			_reload = SHOT_INTERVAL
			horde.hurt(target)

	_tower_reload = maxf(0.0, _tower_reload - delta)
	var tower_center := Vector2(tower) + Vector2(0.5, 0.5)
	if tower.x >= 0 and _tower_reload == 0.0:
		var target := focus_fire.resolve(horde, tower_center, WATCHTOWER_RANGE)
		if target == FocusFire.NO_TARGET:
			target = _nearest(horde, tower_center, WATCHTOWER_RANGE)
		if target >= 0:
			tower_shot_target = horde.positions[target]
			tower_shot_count += 1
			_tower_reload = TOWER_INTERVAL
			horde.hurt(target)

	_trap_reload = maxf(0.0, _trap_reload - delta)
	if trap_charges > 0 and _trap_reload == 0.0:
		for i in horde.positions.size():
			if Vector2i(horde.positions[i].floor()) == trap:
				horde.hurt(i)
				trap_charges -= 1
				_trap_reload = TRAP_INTERVAL
				break
	focus_fire.resolve(horde, tower_center, WATCHTOWER_RANGE)


func _nearest(horde: Horde, origin: Vector2, radius: float) -> int:
	var nearest := -1
	var best := radius * radius
	for i in horde.positions.size():
		var distance := origin.distance_squared_to(horde.positions[i])
		if distance <= best:
			nearest = i
			best = distance
	return nearest
