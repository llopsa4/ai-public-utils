extends RefCounted
## A guard's states and timers (DESIGN §9): patrol, suspicious (goes to check), alert (shoots
## and calls for help), evasion (searches the area), caution (stays on edge), then patrol.
## Pure logic: the guard body feeds it sightings, noises and calls, so headless tests can
## drive it with exact times.

signal state_changed(previous: String, current: String)
signal called_for_help(position: Vector3)
signal sighted(position: Vector3)

const PATROL := "patrol"
const SUSPICIOUS := "suspicious"
const ALERT := "alert"
const EVASION := "evasion"
const CAUTION := "caution"

const SIGHT_NONE := 0
## Seen beyond the instant-alert distance: suspicious first, alert if seen long enough.
const SIGHT_FAR := 1
## Seen close: alert at once.
const SIGHT_NEAR := 2

var state: String = PATROL
## Where the guard is heading or searching: the last noise, sighting or call.
var focus: Vector3 = Vector3.ZERO
## True once a suspicious guard has reached the focus and is looking around.
var arrived: bool = false
## Seconds of far sighting, which decays while Khai is out of sight.
var exposure: float = 0.0
## Time left in the state: the look timer, the alert's lose timer, the search or caution.
var state_time_left: float = 0.0
## Caution left over, so a suspicious guard in caution returns to caution afterwards.
var caution_left: float = 0.0
## True while a suspicious guard searches a spot (after waking, or with a guard he woke)
## instead of going to check one point (S8, DESIGN §9 body rules).
var searching: bool = false

var _states: Dictionary
var _profile: Dictionary


func _init(states: Dictionary, profile: Dictionary) -> void:
	_states = states
	_profile = profile


func tick(delta: float, sight: int, seen_at: Vector3) -> void:
	match state:
		ALERT:
			_tick_alert(delta, sight, seen_at)
		EVASION:
			if sight != SIGHT_NONE:
				_raise_alert(seen_at, true)
				return
			state_time_left -= delta
			if state_time_left <= 0.0:
				caution_left = _float("caution", "time")
				_enter(CAUTION, caution_left)
		_:
			_tick_calm(delta, sight, seen_at)


## A noise reached the guard.
func hear(position: Vector3) -> void:
	if state == ALERT or state == EVASION:
		focus = position
		return
	_investigate(position)


## Another guard called for help: join the alert without calling again.
func call_in(position: Vector3) -> void:
	if state == ALERT:
		focus = position
		return
	_raise_alert(position, false)


## Another guard sees Khai during an alert: keep the alert alive and head there.
func share_sighting(position: Vector3) -> void:
	if state != ALERT:
		return
	focus = position
	state_time_left = _float("alert", "lose_time")


## Go and check a position, as for a noise: used for a knocked-out guard he has spotted.
func investigate(position: Vector3) -> void:
	_investigate(position)


## A full alert from something other than Khai, such as a dead body: he calls for help.
func raise_alert(position: Vector3) -> void:
	if state == ALERT:
		focus = position
		return
	_raise_alert(position, true)


## Suspicious, searching around position for time seconds without a full alert.
func search(position: Vector3, time: float) -> void:
	focus = position
	exposure = 0.0
	_enter(SUSPICIOUS, time)
	arrived = true
	searching = true


## Back to a quiet patrol with no timers, as when the guard is knocked out.
func reset() -> void:
	exposure = 0.0
	caution_left = 0.0
	_enter(PATROL, 0.0)


## The body reached the focus while suspicious: look around for the look time.
func mark_arrived() -> void:
	if state != SUSPICIOUS or arrived:
		return
	arrived = true
	state_time_left = minf(state_time_left, _float("suspicious", "look_time"))


## Vision reach multiplier: wider while the guard is on edge after an alert.
func range_factor() -> float:
	if state == ALERT or state == EVASION or state == CAUTION or caution_left > 0.0:
		return _float("caution", "range_factor")
	return 1.0


func _tick_calm(delta: float, sight: int, seen_at: Vector3) -> void:
	if caution_left > 0.0:
		caution_left = maxf(0.0, caution_left - delta)
	if sight == SIGHT_NEAR:
		_raise_alert(seen_at, true)
		return
	if sight == SIGHT_FAR:
		exposure += delta
		if exposure >= _confirm_time():
			_raise_alert(seen_at, true)
			return
		_investigate(seen_at)
		return
	exposure = maxf(0.0, exposure - float(_profile["exposure_decay"]) * delta)
	if state == SUSPICIOUS:
		state_time_left -= delta
		if state_time_left <= 0.0:
			if caution_left > 0.0:
				_enter(CAUTION, caution_left)
			else:
				_enter(PATROL, 0.0)
	elif state == CAUTION:
		state_time_left = caution_left
		if caution_left <= 0.0:
			_enter(PATROL, 0.0)


func _tick_alert(delta: float, sight: int, seen_at: Vector3) -> void:
	if sight != SIGHT_NONE:
		focus = seen_at
		state_time_left = _float("alert", "lose_time")
		sighted.emit(seen_at)
		return
	state_time_left -= delta
	if state_time_left <= 0.0:
		_enter(EVASION, _float("evasion", "time"))


func _investigate(position: Vector3) -> void:
	searching = false
	var settle := _float("suspicious", "arrive_distance") * 2.0
	var moved := position.distance_to(focus) > settle
	focus = position
	var full := _float("suspicious", "look_time") + _float("suspicious", "max_travel_time")
	if state != SUSPICIOUS:
		_enter(SUSPICIOUS, full)
	elif moved:
		arrived = false
		state_time_left = full


func _raise_alert(position: Vector3, call: bool) -> void:
	focus = position
	exposure = 0.0
	var was_alert := state == ALERT
	_enter(ALERT, _float("alert", "lose_time"))
	if call and not was_alert:
		called_for_help.emit(position)


func _enter(next: String, time_left: float) -> void:
	var previous := state
	state = next
	state_time_left = time_left
	if next == SUSPICIOUS:
		arrived = false
	if next != SUSPICIOUS:
		searching = false
	if next == PATROL:
		caution_left = 0.0
	if previous != next:
		state_changed.emit(previous, next)


func _confirm_time() -> float:
	var confirm := float(_profile["confirm_time"])
	if caution_left > 0.0:
		confirm *= _float("caution", "confirm_factor")
	return confirm


func _float(state_name: String, key: String) -> float:
	var entry: Dictionary = _states[state_name]
	return float(entry[key])
