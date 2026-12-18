class_name Health
extends RefCounted
## Health in whole units (the hero counts half points, see Difficulty). Invulnerability lives on
## the motor (dodge and hurt share it).

var max_points: int
var points: int


func _init(max_value: int) -> void:
	max_points = max_value
	points = max_value


func is_dead() -> bool:
	return points <= 0


## Removes `amount` points; returns true if this blow emptied the health.
func damage(amount: int) -> bool:
	var was_alive := points > 0
	points = maxi(points - amount, 0)
	return was_alive and points == 0


func refill() -> void:
	points = max_points
