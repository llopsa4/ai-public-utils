extends RefCounted
## A ship's charge bar (DESIGN §5): a few segments that refill over time. Abilities spend whole
## segments; a partly refilled segment keeps its progress after a spend. The owner calls tick().

signal changed(charge: float)
signal spent(cost: int)

const EPSILON := 0.0001

var segments := 3
var seconds_per_segment := 1.5
## Seconds after a spend before refilling resumes.
var refill_delay := 0.0
## Segments held, fractional: 1.5 is one full segment and one half-refilled.
var charge := 0.0

var _delay_left := 0.0


func _init(settings: Dictionary = {}) -> void:
	segments = int(settings.get("segments", segments))
	seconds_per_segment = float(settings.get("seconds_per_segment", seconds_per_segment))
	refill_delay = float(settings.get("refill_delay", refill_delay))
	charge = float(segments) if settings.get("start_full", true) else 0.0


func full_segments() -> int:
	return floori(charge + EPSILON)


## How full segment `index` is, 0 to 1.
func segment_fill(index: int) -> float:
	return clampf(charge - index, 0.0, 1.0)


func can_spend(cost: int) -> bool:
	return cost <= 0 or full_segments() >= cost


func spend(cost: int) -> bool:
	if not can_spend(cost):
		return false
	if cost <= 0:
		return true
	charge = maxf(charge - cost, 0.0)
	_delay_left = refill_delay
	spent.emit(cost)
	changed.emit(charge)
	return true


## Takes `amount` of a segment (a held weapon's round) if the bar holds it. Refilling waits `pause`
## seconds afterwards (or refill_delay, if longer), so sustained fire does not refill.
func drain(amount: float, pause := 0.0) -> bool:
	if amount <= 0.0:
		return true
	if charge + EPSILON < amount:
		return false
	charge = maxf(charge - amount, 0.0)
	_delay_left = maxf(_delay_left, maxf(pause, refill_delay))
	changed.emit(charge)
	return true


func set_charge(value: float) -> void:
	charge = clampf(value, 0.0, float(segments))
	changed.emit(charge)


func tick(delta: float) -> void:
	if charge >= segments:
		return
	if _delay_left > 0.0:
		var used := minf(_delay_left, delta)
		_delay_left -= used
		delta -= used
		if delta <= 0.0:
			return
	charge = minf(charge + delta / seconds_per_segment, float(segments))
	changed.emit(charge)
