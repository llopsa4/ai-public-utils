class_name Rifleman
extends Enemy
## German rifleman (DESIGN §12). Patrols until the hero is in range, then stands and aims: an orange
## line follows the hero, locks (brighter and thicker) for the last moment, and a round flies along
## it (EnemyShot). He then works the bolt, which is the opening. Up close he draws back and stabs with
## the bayonet instead. A wall between them stops him aiming; he walks closer. He starts nothing while he
## is off the screen. Struck while not
## attacking he is pushed back. Numbers: data/enemies.json; looks: AimLine.

enum State { PATROL, ENGAGE, AIM, BOLT, STAB_WINDUP, STAB, STAB_RECOVER }

## Stand-in rifle, until the P49 model: its length and how far its middle sits from the shoulder.
const RIFLE_LENGTH := 1.3
const RIFLE_HOLD := 0.45

var state := State.PATROL
## Where the rifle points; it follows the hero until the aim locks.
var aim_dir := Vector2.LEFT
## A round left the barrel on the last `think`; `_act` turns it into an EnemyShot.
var shot_due := false

var _time := 0.0
var _knock := 0.0
## Rounds of his still in the air; a reset clears them.
var _shots: Array = []
var _line: AimLine
var _rifle: MeshInstance3D


func _init(base: Vector2 = Vector2.ZERO, extra: Dictionary = {}) -> void:
	super("rifleman", base, extra)
	aim_dir = Vector2(facing, 0.0)


func _ready() -> void:
	super()
	_line = AimLine.new()
	add_child(_line)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.32, 0.27, 0.22)
	var barrel := BoxMesh.new()
	barrel.size = Vector3(RIFLE_LENGTH, 0.09, 0.09)
	barrel.material = steel
	_rifle = MeshInstance3D.new()
	_rifle.mesh = barrel
	_rifle.layers |= EnemyView.RIM_LAYER
	add_child(_rifle)
	_update_rifle()


## One decision step; returns the walking speed along x. `clear` is false when a wall stands between
## him and the hero.
func think(dt: float, hero: Vector2, blocked: bool, clear := true) -> float:
	shot_due = false
	match state:
		State.PATROL:
			if _aware_of(hero):
				state = State.ENGAGE
				return 0.0
			if blocked or _beyond_range():
				facing = -facing
				return 0.0
			return facing * float(data["walk_speed"])
		State.ENGAGE:
			if not _aware_of(hero):
				state = State.PATROL
				return 0.0
			var to := hero - center()
			_face(to.x)
			if absf(to.x) <= float(data["stab_range"]) and absf(to.y) <= float(data["stab_height"]):
				_enter(State.STAB_WINDUP, Difficulty.windup(data["stab_windup"]))
				return 0.0
			if clear and absf(to.x) <= float(data["fire_range"]):
				_enter(State.AIM, Difficulty.windup(data["aim"]))
				_track(hero)
				return 0.0
			return 0.0 if blocked else facing * float(data["advance_speed"])
		State.AIM:
			if clear and not is_locked():
				_track(hero)
			_time -= dt
			if _time <= 0.0:
				shot_due = true
				_enter(State.BOLT, data["bolt"])
		State.BOLT:
			_tick(dt, State.ENGAGE, 0.0)
		State.STAB_WINDUP:
			_tick(dt, State.STAB, data["stab"])
		State.STAB:
			_tick(dt, State.STAB_RECOVER, data["stab_recovery"])
		State.STAB_RECOVER:
			_tick(dt, State.ENGAGE, 0.0)
	return 0.0


func is_telegraphing() -> bool:
	return state == State.AIM or state == State.STAB_WINDUP


## The aim no longer follows the hero: the round will go where the line shows.
func is_locked() -> bool:
	return state == State.AIM and _time <= Difficulty.windup(data["lock"])


## The bayonet's thrust.
func attack_rect() -> Rect2:
	if state != State.STAB:
		return Rect2()
	var reach: float = data["stab_reach"]
	var x := center().x if facing > 0 else center().x - reach
	return Rect2(x, center().y - size.y * 0.5, reach, data["stab_box_height"])


## His shoulder: rounds and the aim line start here.
func aim_origin() -> Vector2:
	return center() + Vector2(0.0, float(data["shoulder"]))


func _enter(next: State, time: float) -> void:
	state = next
	_time = time


func _tick(dt: float, next: State, next_time: float) -> void:
	_time -= dt
	if _time <= 0.0:
		_enter(next, next_time)


func _face(dx: float) -> void:
	if dx != 0.0:
		facing = 1 if dx > 0.0 else -1


## Points the rifle at the hero, no steeper than "max_pitch" degrees.
func _track(hero: Vector2) -> void:
	var to := hero - aim_origin()
	_face(to.x)
	var limit := deg_to_rad(float(data["max_pitch"]))
	var pitch := clampf(atan2(to.y, absf(to.x)), -limit, limit)
	aim_dir = Vector2(cos(pitch) * facing, sin(pitch))


func _act(delta: float, hero: Vector2) -> void:
	if (state == State.PATROL or state == State.ENGAGE) and not _in_view():
		hero = FAR
	var clear := true
	if state == State.ENGAGE or state == State.AIM:
		var from := aim_origin()
		clear = _aware_of(hero) and is_equal_approx(_open_distance(from, hero), from.distance_to(hero))
	var vx := think(delta, hero, _blocked_ahead(), clear)
	if shot_due:
		_shoot()
	_walk(vx + _knock, delta)
	_knock = move_toward(_knock, 0.0, 30.0 * delta)
	_update_line()
	_update_rifle()


func _shoot() -> void:
	var shot := EnemyShot.new(aim_origin(), aim_dir, data)
	get_parent().add_child(shot)
	_shots = _shots.filter(func(s: Variant) -> bool: return is_instance_valid(s))
	_shots.append(shot)
	Sfx.emit(self, "shot", center())
	var fx := Fx.of(get_tree().get_first_node_in_group(Player.GROUP))
	if fx != null:
		fx.burst("muzzle", aim_origin() + aim_dir * (RIFLE_HOLD + RIFLE_LENGTH * 0.5), aim_dir)


func _on_struck(direction: Vector2) -> void:
	if state == State.PATROL:
		state = State.ENGAGE
	if _flinches() and direction.x != 0.0:
		_knock = signf(direction.x) * float(data["knockback"])


func _on_reset() -> void:
	state = State.PATROL
	_time = 0.0
	_knock = 0.0
	shot_due = false
	aim_dir = Vector2(facing, 0.0)
	for shot: Variant in _shots:
		if is_instance_valid(shot):
			shot.spend()
	_shots.clear()
	if _line != null:
		_line.visible = false


func _flinches() -> bool:
	return state == State.ENGAGE or state == State.BOLT


# --- Looks -----------------------------------------------------------------------------------

func view_pose() -> Array:
	match state:
		State.AIM, State.BOLT:
			return [&"idle", -1.0]
		State.STAB_WINDUP:
			return [&"telegraph", _ran(_time, Difficulty.windup(data["stab_windup"]))]
		State.STAB:
			return [&"attack", 0.5 * _ran(_time, data["stab"])]
		State.STAB_RECOVER:
			return [&"attack", 0.5 + 0.5 * _ran(_time, data["stab_recovery"])]
	return _walk_pose(float(data["advance_speed"] if state == State.ENGAGE else data["walk_speed"]))


## The aim line, from the muzzle to the first wall or the end of the round's range.
func _update_line() -> void:
	if state != State.AIM:
		_line.visible = false
		return
	var from := aim_origin()
	var muzzle := RIFLE_HOLD + RIFLE_LENGTH * 0.5
	var length := _open_distance(from, from + aim_dir * float(data["shot_range"])) - muzzle
	_line.show_along(from - center() + aim_dir * muzzle, aim_dir, length, is_locked())


## The stand-in rifle: along the aim, tipped up while he works the bolt, level for the bayonet.
func _update_rifle() -> void:
	var along := Vector2(facing, 0.0)
	var hold := RIFLE_HOLD
	match state:
		State.AIM:
			along = aim_dir
		State.BOLT:
			along = Vector2(facing, 0.6).normalized()
		State.STAB_WINDUP:
			hold -= 0.35
		State.STAB:
			hold += 0.6
	var middle := Vector2(0.0, float(data["shoulder"])) + along * hold
	_rifle.position = Vector3(middle.x, middle.y, 0.45)
	_rifle.rotation.z = along.angle()
