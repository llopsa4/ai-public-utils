extends RefCounted
## Takedowns (DESIGN §8, §12): Khai close behind a guard who is not on alert can take him down,
## with a knockout from the prompted interaction or a lethal knife strike with the knife. Pure
## rules plus the outcome, so headless tests can call them directly.

const WeaponsConfig := preload("res://src/weapons/weapons_config.gd")


## True when khai stands within reach behind an active guard who is not on alert.
static func can_take_down(khai: Node3D, guard: Node) -> bool:
	if not is_instance_valid(guard) or not guard.call("is_active"):
		return false
	if str(guard.call("state")) == "alert":
		return false
	var settings := WeaponsConfig.section("takedown")
	var to_khai := khai.global_position - (guard as Node3D).global_position
	if to_khai.length() > float(settings["reach"]):
		return false
	to_khai.y = 0.0
	var distance := to_khai.length()
	if distance < 0.01:
		return false
	var back := -(guard.call("forward") as Vector3)
	return back.angle_to(to_khai / distance) <= deg_to_rad(float(settings["behind_degrees"]))


## The nearest guard khai can take down, or null.
static func target(khai: Node3D, guards: Array) -> Node:
	var best: Node = null
	var best_distance := INF
	for guard: Node in guards:
		if not can_take_down(khai, guard):
			continue
		var distance := khai.global_position.distance_to((guard as Node3D).global_position)
		if distance < best_distance:
			best = guard
			best_distance = distance
	return best


## Takes the guard down: lethal kills him, otherwise he is knocked out. A soft noise carries.
static func perform(guard: Node, lethal: bool, director: Node) -> void:
	if lethal:
		guard.call("kill")
	else:
		guard.call("knock_out")
	if director != null:
		director.call("make_noise", (guard as Node3D).global_position, float(WeaponsConfig.section("takedown")["noise"]))
