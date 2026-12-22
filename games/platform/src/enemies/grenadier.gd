class_name Grenadier
extends Enemy
## German grenadier (DESIGN §12). He stands where he is placed (a ledge, window or roof above the
## lane), and when the hero is in range and he is on the screen he draws back to throw: a landing mark (LandingMark) shows
## the floor point and the blast's reach and follows the hero until the last moment of the windup,
## then locks. The grenade (Grenade) flies to that point; the hero can leave, shoot it, or take the
## blast. After the throw he is open for a recovery before he throws again. Light on health: a shot up
## at him ends it. Numbers: data/enemies.json "grenadier".

enum State { IDLE, WINDUP, THROW, RECOVER }

var state := State.IDLE
## The floor point the grenade will land on; follows the hero until the windup locks.
var target := Vector2.ZERO
## The grenade left his hand on the last `think`; `_act` turns it into a Grenade.
var throw_due := false

var _time := 0.0
var _knock := 0.0
## Grenades of his still in the world; a reset removes them.
var _grenades: Array = []
var _mark: LandingMark


func _init(base: Vector2 = Vector2.ZERO, extra: Dictionary = {}) -> void:
	super("grenadier", base, extra)


func _ready() -> void:
	super()
	_mark = LandingMark.new(float(data["blast_width"]), float(data["blast_height"]))
	add_child(_mark)


## One decision step. `ground` is the floor point under the hero (tests pass the hero's own spot).
func think(dt: float, hero: Vector2, ground := Vector2.INF) -> void:
	throw_due = false
	if ground == Vector2.INF:
		ground = hero
	match state:
		State.IDLE:
			if _aware_of(hero):
				_face(hero.x - center().x)
				target = _clamp_target(ground)
				state = State.WINDUP
				_time = Difficulty.windup(data["windup"])
		State.WINDUP:
			if not is_locked():
				_face(hero.x - center().x)
				target = _clamp_target(ground)
			_time -= dt
			if _time <= 0.0:
				throw_due = true
				state = State.THROW
				_time = data["throw"]
		State.THROW:
			_tick(dt, State.RECOVER, data["recovery"])
		State.RECOVER:
			_tick(dt, State.IDLE, 0.0)


func is_telegraphing() -> bool:
	return state == State.WINDUP


## The landing spot no longer follows the hero: the grenade will go where the mark shows.
func is_locked() -> bool:
	return state == State.WINDUP and _time <= Difficulty.windup(data["lock"])


## Where the grenade leaves his hand.
func hand() -> Vector2:
	var h: Array = data["hand"]
	return center() + Vector2(float(h[0]) * facing, float(h[1]))


func _tick(dt: float, next: State, next_time: float) -> void:
	_time -= dt
	if _time <= 0.0:
		state = next
		_time = next_time


func _face(dx: float) -> void:
	if dx != 0.0:
		facing = 1 if dx > 0.0 else -1


## Within his throwing range of him along x.
func _clamp_target(ground: Vector2) -> Vector2:
	var reach := float(data["throw_range"])
	return Vector2(clampf(ground.x, center().x - reach, center().x + reach), ground.y)


func _act(delta: float, hero: Vector2) -> void:
	if state == State.IDLE and not _in_view():
		hero = FAR
	var ground := Vector2.INF
	if state == State.IDLE or (state == State.WINDUP and not is_locked()):
		ground = _floor_under(hero)
	think(delta, hero, ground)
	if throw_due:
		_throw()
	_walk(_knock, delta)
	_knock = move_toward(_knock, 0.0, 20.0 * delta)
	if state == State.WINDUP:
		_mark.show_at(target, is_locked())
	else:
		_mark.hide_mark()


## The floor under `at`, within his throwing range.
func _floor_under(at: Vector2) -> Vector2:
	if at == FAR:
		return at
	return _floor_below(_clamp_target(at))


func _throw() -> void:
	var grenade := Grenade.new(hand(), target, data)
	get_parent().add_child(grenade)
	_grenades = _grenades.filter(func(g: Variant) -> bool: return is_instance_valid(g) and not g.spent)
	_grenades.append(grenade)


func _on_struck(direction: Vector2) -> void:
	if _flinches() and direction.x != 0.0:
		_knock = signf(direction.x) * float(data["knockback"])


## He never breaks off a throw once he has drawn back.
func _flinches() -> bool:
	return state == State.IDLE or state == State.RECOVER


func _on_reset() -> void:
	state = State.IDLE
	_time = 0.0
	_knock = 0.0
	throw_due = false
	for grenade: Variant in _grenades:
		if is_instance_valid(grenade):
			grenade.dismiss()
	_grenades.clear()
	if _mark != null:
		_mark.hide_mark()


func view_pose() -> Array:
	match state:
		State.WINDUP:
			return [&"telegraph", _ran(_time, Difficulty.windup(data["windup"]))]
		State.THROW:
			return [&"attack", 0.5 * _ran(_time, data["throw"])]
		State.RECOVER:
			return [&"attack", 0.5 + 0.5 * _ran(_time, data["recovery"])]
	return [&"idle", -1.0]
