class_name Melee
extends RefCounted
## Melee swing rules (rifle butt or bayonet, DESIGN §6), free of the scene tree so tests can step them frame by frame.
## A swing runs startup → active → recovery; only active frames hit. The direction is chosen when
## the swing starts: up when aiming up, down when aiming down in the air, otherwise to the side the
## hero faces. Numbers: data/weapons.json ("melee").

## A swing just began; `dir` and `facing` are already its own (the slash trail reads them).
signal swing_started

enum Dir { SIDE, UP, DOWN }
enum Phase { IDLE, STARTUP, ACTIVE, RECOVERY }

const DATA_PATH := "res://data/weapons.json"

var damage: int
var startup: float
var active: float
var recovery: float
var attack_buffer: float
var side_reach: float
var side_height: float
var side_offset_y: float
var up_width: float
var up_reach: float
var down_width: float
var down_reach: float
var recoil_speed: float
var block_recoil_speed: float
var pogo_height: float
var hitstop: float

var dir := Dir.SIDE
## Facing locked at the start of the swing.
var facing := 1
var phase := Phase.IDLE

var _time := 0.0
var _buffer := 0.0
var _hit := {}


static func load_data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))["melee"]


func _init(data: Dictionary = {}) -> void:
	var d := data if not data.is_empty() else load_data()
	damage = int(d["damage"])
	startup = d["startup"]
	active = d["active"]
	recovery = d["recovery"]
	attack_buffer = d["attack_buffer"]
	side_reach = d["side_reach"]
	side_height = d["side_height"]
	side_offset_y = d["side_offset_y"]
	up_width = d["up_width"]
	up_reach = d["up_reach"]
	down_width = d["down_width"]
	down_reach = d["down_reach"]
	recoil_speed = d["recoil_speed"]
	block_recoil_speed = d["block_recoil_speed"]
	pogo_height = d["pogo_height"]
	hitstop = d["hitstop"]


## Attack pressed this frame; it starts now or, if a swing is running, as soon as it ends.
func press() -> void:
	_buffer = attack_buffer


func is_active() -> bool:
	return phase == Phase.ACTIVE


func is_swinging() -> bool:
	return phase != Phase.IDLE


## Fraction elapsed in the current phase, for synchronizing the visible blade.
func phase_progress() -> float:
	var duration := 0.0
	match phase:
		Phase.STARTUP:
			duration = startup
		Phase.ACTIVE:
			duration = active
		Phase.RECOVERY:
			duration = recovery
	return clampf(1.0 - _time / duration, 0.0, 1.0) if duration > 0.0 else 0.0


## Stops the swing (dodge or hurt). `drop_buffer` also forgets a queued press.
func cancel(drop_buffer := false) -> void:
	phase = Phase.IDLE
	_time = 0.0
	if drop_buffer:
		_buffer = 0.0


## One fixed step. `aim_y` is -1 (down) .. 1 (up).
func step(dt: float, aim_y: float, on_floor: bool, facing_now: int) -> void:
	if phase != Phase.IDLE:
		_time -= dt
		while phase != Phase.IDLE and _time <= 0.0:
			_advance()
	if phase == Phase.IDLE and _buffer > 0.0:
		_start(aim_y, on_floor, facing_now)
	else:
		_buffer = maxf(_buffer - dt, 0.0)


func has_hit(id: int) -> bool:
	return _hit.has(id)


func mark_hit(id: int) -> void:
	_hit[id] = true


## The direction the blow travels, passed to whatever it hits.
func strike_vector() -> Vector2:
	return vector(dir, facing)


## Four-way aim, shared with the gun: down only counts in the air.
static func aimed(aim_y: float, on_floor: bool) -> Dir:
	if aim_y > 0.5:
		return Dir.UP
	if aim_y < -0.5 and not on_floor:
		return Dir.DOWN
	return Dir.SIDE


static func vector(toward: Dir, facing_side: int) -> Vector2:
	match toward:
		Dir.UP:
			return Vector2(0.0, 1.0)
		Dir.DOWN:
			return Vector2(0.0, -1.0)
	return Vector2(facing_side, 0.0)


## The area the swing covers, on the play plane (y up), around the hero's centre.
func hitbox(center: Vector2) -> Rect2:
	match dir:
		Dir.UP:
			return Rect2(center.x - up_width * 0.5, center.y, up_width, up_reach)
		Dir.DOWN:
			return Rect2(center.x - down_width * 0.5, center.y - down_reach, down_width, down_reach)
	var x := center.x if facing > 0 else center.x - side_reach
	return Rect2(x, center.y + side_offset_y - side_height * 0.5, side_reach, side_height)


func _start(aim_y: float, on_floor: bool, facing_now: int) -> void:
	_buffer = 0.0
	facing = facing_now
	dir = aimed(aim_y, on_floor)
	_hit.clear()
	phase = Phase.STARTUP
	_time = startup
	swing_started.emit()


func _advance() -> void:
	match phase:
		Phase.STARTUP:
			phase = Phase.ACTIVE
			_time += active
		Phase.ACTIVE:
			phase = Phase.RECOVERY
			_time += recovery
		_:
			phase = Phase.IDLE
			_time = 0.0
