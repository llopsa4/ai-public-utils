class_name MgGunner
extends Enemy
## The MG 42 gunner (DESIGN §12), the miniboss of the ruined village. He wakes when the hero comes near
## or hits him, then fights until one of them falls, cycling a fixed pattern (data "pattern"):
##   burst  — a low train of rounds along the floor in front, on a line shown beforehand: jump over it;
##   charge — a long rush behind the gun: jump over it or dodge through; a wall ends it early;
##   bundle — throws a grenade bundle whose blast is low and very wide (LandingMark shows it): be in
##            the air when it goes off, or set it off harmlessly with a shot like any Grenade.
## Every attack glows orange during its windup and ends in a recovery, the opening. He never flinches.
## Defeat unlocks the climbing hook (data "unlocks") for good and he stays down, also across saves.
## His rounds and his bundle go with him. Numbers: data/enemies.json "mg_gunner".

enum State { DORMANT, APPROACH, WINDUP, ACTIVE, RECOVER }
enum Attack { BURST, CHARGE, BUNDLE }

const ATTACK_NAMES := ["burst", "charge", "bundle"]
## Stand-in MG, until the P49 model: its length and how far its middle sits from his centre.
const GUN_LENGTH := 1.4
const GUN_HOLD := 0.45

var state := State.DORMANT
## The attack being made, or next in the pattern while approaching.
var attack := Attack.BURST
var engaged := false
## A round left the barrel, or the bundle left his hand, on the last `think`; `_act` makes them real.
var shot_due := false
var throw_due := false
## The floor point the bundle will land on; follows the hero until the windup locks.
var target := Vector2.ZERO

var _pattern: Array[int] = []
var _next := 0
var _time := 0.0
var _pause := 0.0
var _rounds := 0
var _next_round := 0.0
## His rounds and bundles still in the world.
var _shots: Array = []
var _bundles: Array = []
var _line: AimLine
var _mark: LandingMark
var _gun: MeshInstance3D


func _init(base: Vector2 = Vector2.ZERO, extra: Dictionary = {}) -> void:
	super("mg_gunner", base, extra)
	for key: String in data["pattern"]:
		_pattern.append(ATTACK_NAMES.find(key))
	attack = _pattern[0] as Attack


func _ready() -> void:
	super()
	_line = AimLine.new()
	add_child(_line)
	var bundle: Dictionary = data["bundle"]
	_mark = LandingMark.new(float(bundle["blast_width"]), float(bundle["blast_height"]))
	add_child(_mark)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.2, 0.21, 0.23)
	var barrel := BoxMesh.new()
	barrel.size = Vector3(GUN_LENGTH, 0.16, 0.14)
	barrel.material = steel
	_gun = MeshInstance3D.new()
	_gun.mesh = barrel
	_gun.layers |= EnemyView.RIM_LAYER
	add_child(_gun)
	_update_gun()


## Numbers for the current attack.
func spec() -> Dictionary:
	return data[ATTACK_NAMES[attack]]


## One decision step; returns the walking speed along x. `ground` is the floor point under the hero
## (tests may leave it out: then the hero's own spot).
func think(dt: float, hero: Vector2, blocked: bool, ground := Vector2.INF) -> float:
	shot_due = false
	throw_due = false
	match state:
		State.DORMANT:
			if _aware_of(hero):
				_wake()
		State.APPROACH:
			attack = _pattern[_next] as Attack
			var dx := hero.x - center().x
			if dx != 0.0:
				facing = 1 if dx > 0.0 else -1
			_pause = maxf(_pause - dt, 0.0)
			if absf(dx) > float(spec()["range"]):
				return 0.0 if blocked else facing * float(data["walk_speed"])
			if _pause <= 0.0:
				_enter(State.WINDUP, Difficulty.windup(spec()["windup"]))
				_track(hero, ground)
		State.WINDUP:
			if not is_locked():
				_track(hero, ground)
			_time -= dt
			if _time <= 0.0:
				_strike()
		State.ACTIVE:
			_time -= dt
			if attack == Attack.BURST:
				_next_round -= dt
				if _rounds > 0 and _next_round <= 0.0:
					_rounds -= 1
					_next_round += float(spec()["interval"])
					shot_due = true
			var stopped := attack == Attack.CHARGE and blocked
			if _time <= 0.0 or stopped:
				_enter(State.RECOVER, spec()["recovery"])
			elif attack == Attack.CHARGE:
				return facing * float(spec()["speed"])
		State.RECOVER:
			_time -= dt
			if _time <= 0.0:
				_next = (_next + 1) % _pattern.size()
				_approach()
	return 0.0


func is_telegraphing() -> bool:
	return state == State.WINDUP


## The last moment of a windup: the bundle's landing spot no longer moves, the burst is about to come.
func is_locked() -> bool:
	return state == State.WINDUP and _time <= Difficulty.windup(data["lock"])


## Only the charge hurts by itself; the burst and the bundle hurt through EnemyShot and Grenade.
func attack_rect() -> Rect2:
	if state != State.ACTIVE or attack != Attack.CHARGE:
		return Rect2()
	var width := size.x + float(spec()["reach"])
	var back := center().x - facing * size.x * 0.5
	return Rect2(back if facing > 0 else back - width, center().y - size.y * 0.5, width, spec()["height"])


## Where the burst's rounds start: low, within his body so that no wall can be behind the muzzle.
func burst_origin() -> Vector2:
	return center() + Vector2(facing * size.x * 0.5, float(data["burst"]["muzzle_height"]) - size.y * 0.5)


## Where the bundle leaves his hand.
func hand() -> Vector2:
	var h: Array = data["bundle"]["hand"]
	return center() + Vector2(float(h[0]) * facing, float(h[1]))


func defeat() -> void:
	super()
	_clear_fire()
	if data.has("unlocks"):
		Abilities.grant(data["unlocks"])


func is_boss() -> bool:
	return true


func fighting() -> bool:
	return engaged and not defeated


## Once beaten he stays down; before that, a reset puts him back to sleep at full health.
func reset() -> void:
	if defeated:
		return
	super()


func _wake() -> void:
	engaged = true
	_approach()


func _approach() -> void:
	state = State.APPROACH
	_pause = data["pause"]


func _enter(next: State, time: float) -> void:
	state = next
	_time = time


func _strike() -> void:
	match attack:
		Attack.BURST:
			_rounds = int(spec()["rounds"])
			_next_round = 0.0
			_enter(State.ACTIVE, _rounds * float(spec()["interval"]))
		Attack.CHARGE:
			attack_damage = int(spec()["damage"])
			_enter(State.ACTIVE, spec()["active"])
		Attack.BUNDLE:
			throw_due = true
			_enter(State.ACTIVE, spec()["throw"])


## The bundle goes for the floor under the hero, within its range.
func _track(hero: Vector2, ground: Vector2) -> void:
	if attack != Attack.BUNDLE:
		return
	var at := ground if ground != Vector2.INF else hero
	var reach := float(spec()["range"])
	target = Vector2(clampf(at.x, center().x - reach, center().x + reach), at.y)


func _act(delta: float, hero: Vector2) -> void:
	var ground := Vector2.INF
	if hero != FAR and (state == State.APPROACH or state == State.WINDUP):
		ground = _floor_below(hero)
	var vx := think(delta, hero, _blocked_ahead(), ground)
	if shot_due:
		_shoot()
	if throw_due:
		_throw()
	_walk(vx, delta)
	_update_warnings()
	_update_gun()


func _shoot() -> void:
	var along := Vector2(facing, 0.0)
	var shot := EnemyShot.new(burst_origin(), along, spec())
	get_parent().add_child(shot)
	_shots = _shots.filter(func(s: Variant) -> bool: return is_instance_valid(s))
	_shots.append(shot)
	Sfx.emit(self, "shot", center())
	var fx := Fx.of(get_tree().get_first_node_in_group(Player.GROUP))
	if fx != null:
		fx.burst("muzzle", Vector2(center().x + facing * (GUN_HOLD + GUN_LENGTH * 0.5), burst_origin().y), along)


func _throw() -> void:
	var bundle := Grenade.new(hand(), target, spec())
	get_parent().add_child(bundle)
	_bundles = _bundles.filter(func(b: Variant) -> bool: return is_instance_valid(b))
	_bundles.append(bundle)


func _clear_fire() -> void:
	for shot: Variant in _shots:
		if is_instance_valid(shot):
			shot.spend()
	for bundle: Variant in _bundles:
		if is_instance_valid(bundle):
			bundle.dismiss()
	_shots.clear()
	_bundles.clear()


func _on_struck(_direction: Vector2) -> void:
	if state == State.DORMANT:
		_wake()


func _on_reset() -> void:
	state = State.DORMANT
	attack = _pattern[0] as Attack
	engaged = false
	shot_due = false
	throw_due = false
	_next = 0
	_time = 0.0
	_pause = 0.0
	_rounds = 0
	_clear_fire()
	if _line != null:
		_line.visible = false
		_mark.hide_mark()


func _flinches() -> bool:
	return false


# --- Looks -----------------------------------------------------------------------------------

## Clips of the borrowed soldier model; the burst is shown by the gun and the line until P49.
func view_pose() -> Array:
	if state == State.APPROACH:
		return _walk_pose(float(data["walk_speed"]))
	if state == State.DORMANT or attack == Attack.BURST:
		return [&"idle", -1.0]
	match state:
		State.WINDUP:
			return [&"telegraph", _ran(_time, Difficulty.windup(spec()["windup"]))]
		State.ACTIVE:
			return [&"move", -3.0] if attack == Attack.CHARGE else [&"attack", 0.5 * _ran(_time, spec()["throw"])]
	return [&"idle", -1.0] if attack == Attack.CHARGE else [&"attack", 0.5 + 0.5 * _ran(_time, spec()["recovery"])]


## The burst's line along the floor, and the bundle's landing mark.
func _update_warnings() -> void:
	if state == State.WINDUP and attack == Attack.BURST:
		var from := burst_origin()
		var along := Vector2(facing, 0.0)
		var length := _open_distance(from, from + along * float(spec()["shot_range"]))
		_line.show_along(from - center(), along, length, is_locked())
	else:
		_line.visible = false
	if state == State.WINDUP and attack == Attack.BUNDLE:
		_mark.show_at(target, is_locked())
	else:
		_mark.hide_mark()


## The stand-in MG: down at the burst's height, drawn back and then thrust out for the charge,
## lowered while he throws and in every recovery.
func _update_gun() -> void:
	var middle := Vector2(GUN_HOLD, 0.05)
	var tilt := 0.0
	var lowered := state == State.RECOVER
	if state == State.WINDUP or state == State.ACTIVE:
		match attack:
			Attack.BURST:
				middle.y = burst_origin().y - center().y
			Attack.CHARGE:
				middle.x += 0.5 if state == State.ACTIVE else -0.35
			Attack.BUNDLE:
				lowered = true
	if lowered:
		middle.y = -0.2
		tilt = -0.6
	_gun.position = Vector3(middle.x * facing, middle.y, 0.45)
	_gun.rotation.z = tilt * facing
