class_name CarrionBat
extends Enemy
## Carrion bat (DESIGN §12): hovers out of sword reach; when the hero comes near it shrieks (the
## telegraph: orange glow and a shiver), then swoops down in an arc through where the hero stood and
## up the other side, rests, and comes again. Teaches upward strikes and the pogo. Flies through the
## world; the leash keeps it near its spawn.

enum State { HOVER, TELEGRAPH, SWOOP, REST }

var state := State.HOVER
var home: Vector2

var _time := 0.0
var _clock := 0.0
var _t := 0.0
var _p0 := Vector2.ZERO
var _p1 := Vector2.ZERO
var _p2 := Vector2.ZERO
var _target := Vector2.ZERO
var _wings: Array[MeshInstance3D] = []


func _init(base: Vector2 = Vector2.ZERO, extra: Dictionary = {}) -> void:
	super("carrion_bat", base, extra)
	home = spawn


## One decision step; returns the bat's new centre.
func think(dt: float, hero: Vector2) -> Vector2:
	_clock += dt
	var bob := Vector2(0.0, sin(_clock * 3.0) * float(data["bob"]))
	match state:
		State.HOVER:
			if hero.distance_to(center()) < float(data["aggro_range"]):
				_target = hero
				state = State.TELEGRAPH
				_time = data["telegraph"]
				return center()
			return home + bob
		State.TELEGRAPH:
			_time -= dt
			if _time <= 0.0:
				_plan_swoop()
				state = State.SWOOP
				_t = 0.0
			return center()
		State.SWOOP:
			_t = minf(_t + dt / float(data["swoop_time"]), 1.0)
			if _t >= 1.0:
				home = _p2
				state = State.REST
				_time = data["rest"]
			return _bezier(_t)
		State.REST:
			_time -= dt
			if _time <= 0.0:
				state = State.HOVER
			return home + bob
	return center()


func is_telegraphing() -> bool:
	return state == State.TELEGRAPH


## The swoop's lowest point is where the hero stood when the bat shrieked.
func swoop_target() -> Vector2:
	return _target


func _plan_swoop() -> void:
	_p0 = center()
	var leash: float = data["leash"]
	var far_x := clampf(_target.x + (_target.x - _p0.x), spawn.x - leash, spawn.x + leash)
	_p2 = Vector2(far_x, _p0.y)
	_p1 = 2.0 * _target - (_p0 + _p2) * 0.5


func _bezier(t: float) -> Vector2:
	var u := 1.0 - t
	return u * u * _p0 + 2.0 * u * t * _p1 + t * t * _p2


func _act(delta: float, hero: Vector2) -> void:
	var p := think(delta, hero)
	position = Vector3(p.x, p.y, 0.0)
	if (state == State.SWOOP or state == State.TELEGRAPH) and _target.x != center().x:
		facing = 1 if _target.x > center().x else -1


func _on_struck(direction: Vector2) -> void:
	var push := direction.normalized() * float(data["knockback"])
	position += Vector3(push.x, push.y, 0.0)
	home = center()
	if state != State.HOVER:
		state = State.REST
		_time = data["rest"]


func _on_reset() -> void:
	state = State.HOVER
	home = spawn


func _base_color() -> Color:
	return Color(0.32, 0.28, 0.3)


func _build_look() -> void:
	_part(Vector3(0.4, 0.4, 0.35), Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		_wings.append(_part(Vector3(0.55, 0.08, 0.4), Vector3(side * 0.42, 0.05, 0.0)))


func _update_look() -> void:
	super()
	var flap := sin(_clock * (30.0 if state == State.TELEGRAPH else 14.0)) * 0.6
	for i in _wings.size():
		_wings[i].rotation.z = flap * (1.0 if i == 0 else -1.0)
	_look.position.x = sin(_clock * 70.0) * 0.05 if state == State.TELEGRAPH else 0.0
