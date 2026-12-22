class_name Gun
extends RefCounted
## Firearm rules (DESIGN §6, §8), free of the scene tree so tests can step them frame by frame.
## Each press fires one round: up when aiming up, down when aiming down in the air, otherwise the way
## the hero faces. The reserve is unlimited, so the magazine and the reload are the only limits. A
## press on an empty magazine clicks and starts the reload. A melee swing or a hit interrupts a
## reload, which then starts over. Combat.shoot resolves the round. Numbers: data/weapons.json.

signal fired
signal clicked
signal reload_started
signal reloaded

const DATA_PATH := "res://data/weapons.json"

var damage: int
var magazine: int
var fire_interval: float
var press_buffer: float
var reload_time: float
var side_range: float
var side_width: float
var side_offset_y: float
var up_range: float
var up_width: float
var down_range: float
var down_width: float
var bounce_reach: float
var pogo_height: float
var hitstop: float

## Where the gun points now.
var dir := Melee.Dir.SIDE
var facing := 1
var rounds: int

var _cooldown := 0.0
var _reload_left := 0.0
var _fire_buffer := 0.0
var _reload_buffer := 0.0


static func load_data(weapon := "garand") -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))[weapon]


func _init(data: Dictionary = {}) -> void:
	var d := data if not data.is_empty() else load_data()
	damage = int(d["damage"])
	magazine = int(d["magazine"])
	fire_interval = d["fire_interval"]
	press_buffer = d["press_buffer"]
	reload_time = d["reload_time"]
	side_range = d["side_range"]
	side_width = d["side_width"]
	side_offset_y = d["side_offset_y"]
	up_range = d["up_range"]
	up_width = d["up_width"]
	down_range = d["down_range"]
	down_width = d["down_width"]
	bounce_reach = d["bounce_reach"]
	pogo_height = d["pogo_height"]
	hitstop = d["hitstop"]
	rounds = magazine


## Fire pressed this frame; it goes off now or as soon as the gun is ready, within the buffer.
func press() -> void:
	_fire_buffer = press_buffer


## Reload pressed this frame; ignored while the magazine is full.
func press_reload() -> void:
	_reload_buffer = press_buffer


func is_reloading() -> bool:
	return _reload_left > 0.0


## A round went off on the last step.
func just_fired() -> bool:
	return _cooldown == fire_interval


## How far the reload has run, 0..1; 0 when not reloading.
func reload_progress() -> float:
	return clampf(1.0 - _reload_left / reload_time, 0.0, 1.0) if is_reloading() else 0.0


## Stops a reload; the magazine keeps what it had. `drop_buffers` also forgets queued presses.
func interrupt(drop_buffers := false) -> void:
	_reload_left = 0.0
	if drop_buffers:
		_fire_buffer = 0.0
		_reload_buffer = 0.0


## Full magazine and ready (rest, respawn).
func refill() -> void:
	interrupt(true)
	_cooldown = 0.0
	rounds = magazine


## One fixed step; true when a round goes off now. `can_act` is false during a dodge or a swing:
## presses wait, but a running reload goes on. `aim_y` is -1 (down) .. 1 (up).
func step(dt: float, aim_y: float, on_floor: bool, facing_now: int, can_act := true) -> bool:
	dir = Melee.aimed(aim_y, on_floor)
	facing = facing_now
	_cooldown = maxf(_cooldown - dt, 0.0)
	if is_reloading():
		_reload_left -= dt
		if _reload_left <= 0.0:
			_reload_left = 0.0
			rounds = magazine
			reloaded.emit()
	var shot := false
	if can_act and not is_reloading():
		if _fire_buffer > 0.0 and _cooldown <= 0.0:
			_fire_buffer = 0.0
			shot = _pull()
		elif _reload_buffer > 0.0:
			_start_reload()
	_fire_buffer = maxf(_fire_buffer - dt, 0.0)
	_reload_buffer = maxf(_reload_buffer - dt, 0.0)
	return shot


## The direction a round travels.
func vector() -> Vector2:
	return Melee.vector(dir, facing)


## How far a round travels when nothing stops it.
func reach() -> float:
	match dir:
		Melee.Dir.UP:
			return up_range
		Melee.Dir.DOWN:
			return down_range
	return side_range


## Where a round starts, for a hero centred on `center`.
func origin(center: Vector2) -> Vector2:
	return center + Vector2(0.0, side_offset_y) if dir == Melee.Dir.SIDE else center


## The strip of the play plane a round covers up to `length` metres.
func lane(center: Vector2, length: float) -> Rect2:
	var from := origin(center)
	match dir:
		Melee.Dir.UP:
			return Rect2(from.x - up_width * 0.5, from.y, up_width, length)
		Melee.Dir.DOWN:
			return Rect2(from.x - down_width * 0.5, from.y - length, down_width, length)
	var x := from.x if facing > 0 else from.x - length
	return Rect2(x, from.y - side_width * 0.5, length, side_width)


func _pull() -> bool:
	if rounds <= 0:
		clicked.emit()
		_start_reload()
		return false
	rounds -= 1
	_cooldown = fire_interval
	fired.emit()
	return true


func _start_reload() -> void:
	_reload_buffer = 0.0
	if rounds >= magazine:
		return
	_reload_left = reload_time
	reload_started.emit()
