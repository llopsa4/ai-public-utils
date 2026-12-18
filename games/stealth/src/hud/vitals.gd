extends Node
## Khai's health (DESIGN §13). Put one under Khai. The health bar reads it. Damage from guards,
## rations and death are S11's work: they call damage() and heal() and listen for died.

signal changed(health: float, max_health: float)
signal died

const HudConfig := preload("res://src/hud/hud_config.gd")

var max_health: float = 100.0
var health: float = 100.0


func _enter_tree() -> void:
	add_to_group("vitals")
	max_health = float(HudConfig.section("health")["max"])
	health = max_health


func damage(amount: float) -> void:
	if health <= 0.0 or amount <= 0.0:
		return
	health = maxf(0.0, health - amount)
	changed.emit(health, max_health)
	if health <= 0.0:
		died.emit()


func heal(amount: float) -> void:
	if health <= 0.0 or amount <= 0.0:
		return
	health = minf(max_health, health + amount)
	changed.emit(health, max_health)


func restore() -> void:
	health = max_health
	changed.emit(health, max_health)


func fraction() -> float:
	return health / max_health if max_health > 0.0 else 0.0
