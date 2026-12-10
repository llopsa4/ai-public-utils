class_name ShieldSentinel
extends Enemy
## Shield sentinel (DESIGN §12): a tower shield blocks every blow from the front except a down
## strike. It turns slowly (turn_delay) after the hero gets behind it, so dodging through or jumping
## over opens its back. Attack: draws the shield back (the telegraph), then bashes forward.

enum State { PATROL, ADVANCE, WINDUP, BASH, RECOVER }

var state := State.PATROL

var _time := 0.0
var _behind := 0.0
var _knock := 0.0
var _shield: MeshInstance3D


func _init(base: Vector2 = Vector2.ZERO, extra: Dictionary = {}) -> void:
	super("shield_sentinel", base, extra)


## One decision step; returns the walking speed along x.
func think(dt: float, hero: Vector2, blocked: bool) -> float:
	match state:
		State.PATROL:
			if _aware_of(hero):
				state = State.ADVANCE
				_behind = 0.0
				return 0.0
			if blocked or _beyond_range():
				facing = -facing
				return 0.0
			return facing * float(data["walk_speed"])
		State.ADVANCE:
			if not _aware_of(hero):
				state = State.PATROL
				return 0.0
			var dx := hero.x - center().x
			if dx * facing < 0.0:
				_behind += dt
				if _behind >= float(data["turn_delay"]):
					facing = -facing
					_behind = 0.0
				return 0.0
			_behind = 0.0
			if absf(dx) <= float(data["attack_range"]):
				state = State.WINDUP
				_time = data["windup"]
				return 0.0
			return 0.0 if blocked else facing * float(data["walk_speed"])
		State.WINDUP:
			_time -= dt
			if _time <= 0.0:
				state = State.BASH
				_time = data["bash_time"]
			return 0.0
		State.BASH:
			_time -= dt
			if _time <= 0.0:
				state = State.RECOVER
				_time = data["recovery"]
				return 0.0
			return 0.0 if blocked else facing * float(data["bash_speed"])
		State.RECOVER:
			_time -= dt
			if _time <= 0.0:
				state = State.ADVANCE
			return 0.0
	return 0.0


## The shield stops anything from the front but a down strike.
func blocks(direction: Vector2, origin: Vector2) -> bool:
	if direction.y < 0.0:
		return false
	return (origin.x - center().x) * facing > 0.0


func is_telegraphing() -> bool:
	return state == State.WINDUP


func attack_rect() -> Rect2:
	if state != State.BASH:
		return Rect2()
	var reach: float = data["bash_reach"]
	var front := center().x + facing * size.x * 0.5
	var x := front if facing > 0 else front - reach
	return Rect2(x, center().y - size.y * 0.4, reach, size.y * 0.8)


func _act(delta: float, hero: Vector2) -> void:
	var vx := think(delta, hero, _blocked_ahead())
	_walk(vx + _knock, delta)
	_knock = move_toward(_knock, 0.0, 20.0 * delta)


func _on_struck(direction: Vector2) -> void:
	if state == State.PATROL:
		state = State.ADVANCE
	if direction.x != 0.0:
		_knock = signf(direction.x) * float(data["knockback"])


func _on_reset() -> void:
	state = State.PATROL
	_behind = 0.0
	_knock = 0.0


func _base_color() -> Color:
	return Color(0.4, 0.42, 0.48)


func _build_look() -> void:
	var h := size.y
	_part(Vector3(size.x * 0.7, h * 0.75, 0.6), Vector3(-0.05, -h * 0.1, 0.0))
	_part(Vector3(0.45, 0.45, 0.45), Vector3(-0.05, h * 0.38, 0.0))
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.55, 0.5, 0.42)
	iron.metallic = 0.5
	_shield = _part(Vector3(0.15, h * 0.85, 0.8), Vector3(size.x * 0.5, -h * 0.05, 0.0), null, iron)


func _update_look() -> void:
	super()
	var x := size.x * 0.5
	if state == State.WINDUP:
		x -= 0.2
	elif state == State.BASH:
		x += 0.25
	_shield.position.x = x
