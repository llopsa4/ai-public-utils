class_name HollowSoldier
extends Enemy
## Hollow soldier (DESIGN §12): a shambling undead footman. Patrols, shuffles toward the hero, then
## raises its blade overhead (the telegraph, glowing orange) before a slow swing in front of it.
## Struck while walking it is pushed back; while attacking it does not flinch.

enum State { PATROL, CHASE, WINDUP, SWING, RECOVER }

var state := State.PATROL

var _time := 0.0
var _knock := 0.0
var _blade_pivot: Node3D


func _init(base: Vector2 = Vector2.ZERO, extra: Dictionary = {}) -> void:
	super("hollow_soldier", base, extra)


## One decision step; returns the walking speed along x.
func think(dt: float, hero: Vector2, blocked: bool) -> float:
	match state:
		State.PATROL:
			if _aware_of(hero):
				state = State.CHASE
				return 0.0
			if blocked or _beyond_range():
				facing = -facing
				return 0.0
			return facing * float(data["walk_speed"])
		State.CHASE:
			if not _aware_of(hero):
				state = State.PATROL
				return 0.0
			var dx := hero.x - center().x
			if dx != 0.0:
				facing = 1 if dx > 0.0 else -1
			if absf(dx) <= float(data["attack_range"]):
				_enter(State.WINDUP, data["windup"])
				return 0.0
			return 0.0 if blocked else facing * float(data["chase_speed"])
		State.WINDUP:
			_tick(dt, State.SWING, data["swing"])
		State.SWING:
			_tick(dt, State.RECOVER, data["recovery"])
		State.RECOVER:
			_tick(dt, State.CHASE, 0.0)
	return 0.0


func is_telegraphing() -> bool:
	return state == State.WINDUP


func attack_rect() -> Rect2:
	if state != State.SWING:
		return Rect2()
	var reach: float = data["swing_reach"]
	var x := center().x if facing > 0 else center().x - reach
	return Rect2(x, center().y - size.y * 0.5, reach, data["swing_height"])


func _enter(next: State, time: float) -> void:
	state = next
	_time = time


func _tick(dt: float, next: State, next_time: float) -> void:
	_time -= dt
	if _time <= 0.0:
		_enter(next, next_time)


func _act(delta: float, hero: Vector2) -> void:
	var vx := think(delta, hero, _blocked_ahead())
	_walk(vx + _knock, delta)
	_knock = move_toward(_knock, 0.0, 30.0 * delta)


func _on_struck(direction: Vector2) -> void:
	if state == State.PATROL:
		state = State.CHASE
	if state == State.CHASE and direction.x != 0.0:
		_knock = signf(direction.x) * float(data["knockback"])


func _on_reset() -> void:
	state = State.PATROL
	_knock = 0.0


func _base_color() -> Color:
	return Color(0.45, 0.47, 0.42)


func _build_look() -> void:
	var h := size.y
	_part(Vector3(size.x * 0.7, h * 0.4, 0.5), Vector3(0.0, h * 0.08, 0.0))
	_part(Vector3(size.x * 0.55, h * 0.45, 0.45), Vector3(0.0, -h * 0.27, 0.0))
	_part(Vector3(0.4, 0.4, 0.4), Vector3(0.08, h * 0.33, 0.0))
	_blade_pivot = Node3D.new()
	_blade_pivot.position = Vector3(0.15, h * 0.15, 0.3)
	_look.add_child(_blade_pivot)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.7, 0.7, 0.72)
	_part(Vector3(0.12, 1.3, 0.08), Vector3(0.0, 0.65, 0.0), _blade_pivot, steel)


func _update_look() -> void:
	super()
	match state:
		State.WINDUP:
			_blade_pivot.rotation.z = 0.5
		State.SWING:
			_blade_pivot.rotation.z = -1.9
		State.RECOVER:
			_blade_pivot.rotation.z = -1.6
		_:
			_blade_pivot.rotation.z = -0.5
