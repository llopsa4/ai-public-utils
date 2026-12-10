class_name GameClock
extends RefCounted
## The in-game day clock. Time only moves through advance(), which the caller feeds with fixed
## steps, so a headless test can replay it exactly. Pause and the speeds 1x/2x/4x come from
## data/calendar.json. Orders and building stay possible while paused (DESIGN §1).
##
## Order of signals when a day starts: day_started, then for each beat on that day
## beat_pending (the moment to autosave "before the beat") and beat_reached.
## calendar_ended fires once, when the last day of the scenario is over; the clock then pauses.

signal day_started(day: int, date: String)
signal beat_pending(beat: Dictionary)
signal beat_reached(beat: Dictionary)
signal speed_changed(speed: int)
signal calendar_ended()

const DATA_PATH := "res://data/calendar.json"

var cfg: Dictionary = {}
var start_day: int = 0
var end_day: int = 0
var seconds_per_day: float = 60.0
var speeds: Array = [0, 1, 2, 4]
var speed: int = 1
var day: int = 0            ## current day number (days since 1970-01-01)
var day_time: float = 0.0   ## game seconds elapsed in the current day
var ended: bool = false
var _beats_by_day: Dictionary = {}   ## day number -> Array of beat dictionaries


static func load_cfg() -> Dictionary:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		push_error("GameClock: cannot open " + DATA_PATH)
		return {}
	return JSON.parse_string(f.get_as_text())


## Sets the clock to the first day. Does not emit the first day's signals; call begin() for that.
func setup(config: Dictionary) -> void:
	cfg = config
	start_day = GameDate.parse(cfg.start_date)
	end_day = GameDate.parse(cfg.end_date)
	seconds_per_day = float(cfg.seconds_per_day)
	speeds = []
	for v in cfg.speeds:
		speeds.append(int(v))   # JSON numbers are floats
	speed = int(cfg.default_speed)
	day = start_day
	day_time = 0.0
	ended = false
	_beats_by_day.clear()
	for b in cfg.beats:
		var bd := GameDate.parse(b.date)
		if not _beats_by_day.has(bd):
			_beats_by_day[bd] = []
		_beats_by_day[bd].append(b)


## Announces the first day (and any beat on it). Call once after setup() on a new game.
func begin() -> void:
	_announce_day()


func date() -> String:
	return GameDate.format(day)


func is_paused() -> bool:
	return speed == 0


## Sets the speed to one of the configured speeds. Returns false for anything else.
func set_speed(s: int) -> bool:
	if not speeds.has(s) or s == speed:
		return speeds.has(s)
	speed = s
	speed_changed.emit(speed)
	return true


## Toggles between paused and the speed it had before (1x if it was never set).
var _speed_before_pause: int = 1
func toggle_pause() -> void:
	if speed == 0:
		set_speed(_speed_before_pause if _speed_before_pause != 0 else 1)
	else:
		_speed_before_pause = speed
		set_speed(0)


## Advances the clock by delta real seconds at the current speed.
func advance(delta: float) -> void:
	if speed == 0 or ended or delta <= 0.0:
		return
	day_time += delta * speed
	while day_time >= seconds_per_day and not ended:
		day_time -= seconds_per_day
		if day >= end_day:
			day_time = 0.0
			ended = true
			speed = 0
			speed_changed.emit(speed)
			calendar_ended.emit()
			return
		day += 1
		_announce_day()


func _announce_day() -> void:
	day_started.emit(day, date())
	for b in _beats_by_day.get(day, []):
		beat_pending.emit(b)
		beat_reached.emit(b)


## Fraction of the current day that has passed, 0..1.
func day_progress() -> float:
	return clampf(day_time / seconds_per_day, 0.0, 1.0)


## Whole days since the start, 0-based.
func day_index() -> int:
	return day - start_day


func to_dict() -> Dictionary:
	return {
		"day": day,
		"date": date(),
		"day_time": day_time,
		"speed": speed,
		"ended": ended,
	}


## Restores a state from to_dict(). Emits no signals. Returns false if the data is not usable.
func from_dict(d: Dictionary) -> bool:
	if not (d.has("day") and d.has("day_time") and d.has("speed") and d.has("ended")):
		return false
	var dd := int(d.day)
	if dd < start_day or dd > end_day or not speeds.has(int(d.speed)):
		return false
	day = dd
	day_time = clampf(float(d.day_time), 0.0, seconds_per_day)
	speed = int(d.speed)
	ended = bool(d.ended)
	if speed != 0:
		_speed_before_pause = speed
	return true
