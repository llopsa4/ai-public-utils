class_name GateWarden
extends Enemy
## Gate Warden (DESIGN §12): an armored knight, the miniboss of the castle outskirts. It wakes when
## the hero comes near and then fights until one of them falls, cycling a fixed three-attack pattern
## (data "pattern") so it can be learned:
##   cleave — a low, wide sweep in front: jump over it or dodge back out of reach;
##   lunge  — a long forward thrust at chest height: jump over or dodge through;
##   slam   — leaps to where the hero is and lands with a shockwave along the floor on both sides:
##            be in the air when it lands, or far away.
## Every attack glows orange during its windup; each ends in a recovery that is the opening to
## strike. Armored: it never flinches. Defeat unlocks wall cling and wall jump (data "unlocks") for
## good and it stays down: resting or dying no longer brings it back, and the save remembers both.

enum State { DORMANT, APPROACH, WINDUP, LEAP, ACTIVE, RECOVER }
enum Attack { CLEAVE, LUNGE, SLAM }

const ATTACK_NAMES := ["cleave", "lunge", "slam"]

var state := State.DORMANT
## The attack being made, or next in the pattern while approaching.
var attack := Attack.CLEAVE
var engaged := false

var _pattern: Array[int] = []
var _next := 0
var _time := 0.0
var _pause := 0.0
var _leap := Vector2.ZERO
var _leap_gravity := 0.0
var _blade_pivot: Node3D
var _wave: MeshInstance3D


func _init(base: Vector2 = Vector2.ZERO, extra: Dictionary = {}) -> void:
	super("gate_warden", base, extra)
	for key: String in data["pattern"]:
		_pattern.append(ATTACK_NAMES.find(key))


## Numbers for the current attack.
func spec() -> Dictionary:
	return data[ATTACK_NAMES[attack]]


## One decision step; returns the velocity on the play plane (y is non-zero only while leaping).
func think(dt: float, hero: Vector2, blocked: bool) -> Vector2:
	match state:
		State.DORMANT:
			if _aware_of(hero):
				engaged = true
				_approach()
			return Vector2.ZERO
		State.APPROACH:
			attack = _pattern[_next] as Attack
			var dx := hero.x - center().x
			if dx != 0.0:
				facing = 1 if dx > 0.0 else -1
			_pause = maxf(_pause - dt, 0.0)
			if absf(dx) <= float(spec()["range"]):
				if _pause <= 0.0:
					_enter(State.WINDUP, spec()["windup"])
				return Vector2.ZERO
			return Vector2(0.0 if blocked else facing * float(data["walk_speed"]), 0.0)
		State.WINDUP:
			_time -= dt
			if _time <= 0.0:
				if attack == Attack.SLAM:
					_start_leap(hero.x)
				else:
					_strike()
			return Vector2.ZERO
		State.LEAP:
			_time -= dt
			_leap.y -= _leap_gravity * dt
			var v := _leap
			if _time <= 0.0:
				_strike()
			return v
		State.ACTIVE:
			_time -= dt
			var vx := 0.0
			if attack == Attack.LUNGE and not blocked:
				vx = facing * float(spec()["speed"])
			if _time <= 0.0:
				_enter(State.RECOVER, spec()["recovery"])
				vx = 0.0
			return Vector2(vx, 0.0)
		State.RECOVER:
			_time -= dt
			if _time <= 0.0:
				_next = (_next + 1) % _pattern.size()
				_approach()
	return Vector2.ZERO


func is_telegraphing() -> bool:
	return state == State.WINDUP


func attack_rect() -> Rect2:
	if state != State.ACTIVE:
		return Rect2()
	var s := spec()
	var c := center()
	var feet := c.y - size.y * 0.5
	match attack:
		Attack.CLEAVE:
			var reach: float = s["reach"]
			return Rect2(c.x if facing > 0 else c.x - reach, feet, reach, s["height"])
		Attack.LUNGE:
			var reach: float = s["reach"]
			var front := c.x + facing * size.x * 0.5
			return Rect2(front if facing > 0 else front - reach, c.y - float(s["height"]) * 0.5, reach, s["height"])
		Attack.SLAM:
			var wave: float = s["wave_reach"]
			return Rect2(c.x - size.x * 0.5 - wave, feet, size.x + 2.0 * wave, s["wave_height"])
	return Rect2()


func defeat() -> void:
	super()
	if data.has("unlocks"):
		Abilities.grant(data["unlocks"])


func is_boss() -> bool:
	return true


## Once beaten it stays down (also across saves, SaveKeeper); before that, a reset puts it back to sleep at full health.
func reset() -> void:
	if defeated:
		return
	super()


func _approach() -> void:
	state = State.APPROACH
	_pause = data["pause"]


func _enter(next: State, time: float) -> void:
	state = next
	_time = time


func _strike() -> void:
	attack_damage = int(spec()["damage"])
	_enter(State.ACTIVE, spec()["active"])


## A ballistic hop that lands on target_x after leap_time, peaking leap_height above the take-off.
func _start_leap(target_x: float) -> void:
	var s := spec()
	var t: float = s["leap_time"]
	var h: float = s["leap_height"]
	_leap_gravity = 8.0 * h / (t * t)
	_leap = Vector2((target_x - center().x) / t, 4.0 * h / t)
	if target_x != center().x:
		facing = 1 if target_x > center().x else -1
	_enter(State.LEAP, t)


func _act(delta: float, hero: Vector2) -> void:
	var v := think(delta, hero, _blocked_ahead())
	if state == State.LEAP:
		velocity = Vector3(v.x, v.y, 0.0)
		move_and_slide()
	else:
		_walk(v.x, delta)


func _on_struck(_direction: Vector2) -> void:
	if state == State.DORMANT:
		engaged = true
		_approach()


func _on_reset() -> void:
	state = State.DORMANT
	attack = _pattern[0] as Attack
	engaged = false
	_next = 0
	_time = 0.0
	_pause = 0.0


func _base_color() -> Color:
	return Color(0.32, 0.33, 0.38)


func _build_look() -> void:
	var h := size.y
	_part(Vector3(size.x * 0.8, h * 0.42, 0.7), Vector3(0.0, h * 0.1, 0.0))
	_part(Vector3(size.x * 0.6, h * 0.42, 0.6), Vector3(0.0, -h * 0.29, 0.0))
	_part(Vector3(0.5, 0.5, 0.5), Vector3(0.05, h * 0.38, 0.0))
	_part(Vector3(size.x * 1.0, 0.25, 0.8), Vector3(0.0, h * 0.3, 0.0))
	_blade_pivot = Node3D.new()
	_blade_pivot.position = Vector3(0.25, h * 0.12, 0.45)
	_look.add_child(_blade_pivot)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.72, 0.72, 0.75)
	steel.metallic = 0.6
	_part(Vector3(0.16, 2.0, 0.1), Vector3(0.0, 1.0, 0.0), _blade_pivot, steel)
	var dust := StandardMaterial3D.new()
	dust.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust.albedo_color = Color(1.0, 0.6, 0.3, 0.5)
	_wave = MeshInstance3D.new()
	var b := BoxMesh.new()
	b.material = dust
	_wave.mesh = b
	_wave.top_level = true
	_wave.visible = false
	add_child(_wave)


func _update_look() -> void:
	super()
	var angle := -0.4
	match state:
		State.WINDUP:
			angle = {Attack.CLEAVE: 1.2, Attack.LUNGE: -1.2, Attack.SLAM: 2.6}[attack]
		State.LEAP:
			angle = 2.6
		State.ACTIVE:
			angle = {Attack.CLEAVE: -2.3, Attack.LUNGE: -1.57, Attack.SLAM: -2.9}[attack]
		State.RECOVER:
			angle = -2.6 if attack != Attack.LUNGE else -1.57
	_blade_pivot.rotation.z = angle
	var box := attack_rect()
	_wave.visible = state == State.ACTIVE and attack != Attack.LUNGE
	if _wave.visible:
		(_wave.mesh as BoxMesh).size = Vector3(box.size.x, box.size.y, 0.1)
		_wave.global_position = Vector3(box.get_center().x, box.get_center().y, 0.7)
