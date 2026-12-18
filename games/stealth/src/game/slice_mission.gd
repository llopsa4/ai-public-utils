extends Node
## Objective, checkpoint and failure rules for one run of the slice.

signal failed
signal completed(record: Dictionary)

const Checkpoint := preload("res://src/save/slice_checkpoint.gd")
const RadioCall := preload("res://src/comms/radio_call.gd")
const Controls := preload("res://src/player/controls.gd")
const ORDER := ["CP0", "CP1", "CP2"]

var save_path := Checkpoint.PATH
var checkpoint: Dictionary = {}
var planted := false
var collected: Array = []
var _plant_left := 0.0
var _ending := false
var _error := ""

@onready var level = get_parent()
@onready var player = level.get_node("Khai")
@onready var vitals = player.get_node("Vitals")
@onready var equipment = player.get_node("Equipment")
@onready var record = level.get_node("KillRecord")
@onready var _locations := level.get_node("Locations") as Node3D
@onready var _settings: Dictionary = level.layout["mission"]


func _ready() -> void:
	level.mission = self
	level.exit_reached.connect(_finish)
	vitals.died.connect(_fail)
	for guard: Node in level.get_node("Stealth").get_children():
		guard.fired.connect(_on_guard_fired)


func start(saved: Dictionary) -> void:
	if saved.is_empty():
		_save("CP0")
		return
	checkpoint = saved.duplicate(true)
	var id: String = checkpoint["id"]
	var data: Dictionary = level.layout["checkpoints"][id]
	var at: Array = data["respawns"][checkpoint["entry"]] if id == "CP1" else data["position"]
	level.place_player(Vector3(at[0], at[1], at[2]))
	planted = bool(saved.get("planted", false))
	collected = saved.get("collected", []).duplicate()
	for ration: String in collected:
		var marker := _locations.get_node_or_null(ration) as Node3D
		if marker != null:
			marker.hide()
	var guards: Dictionary = saved.get("guards", {})
	for guard: Node in level.get_node("Stealth").get_children():
		guard.restore_checkpoint(guards.get(str(guard.name), {}))
	record.restore(saved.get("record", {}))
	var ammunition: Dictionary = saved.get("ammo", {})
	for item: String in equipment.order:
		if ammunition.has(item):
			equipment.ammo[item] = int(ammunition[item])
	equipment.select(str(saved.get("item", equipment.item())))
	var played: Array = saved.get("played_calls", [])
	if not played.is_empty():
		RadioCall.ensure(get_tree()).restore_played(played)


func _physics_process(delta: float) -> void:
	if checkpoint.is_empty() or _ending or vitals.health <= 0.0:
		return
	if _plant_left > 0.0:
		if player.stance == "crawl" or not _near_plant_point():
			_stop_planting()
			return
		_plant_left = maxf(0.0, _plant_left - delta)
		if _plant_left == 0.0:
			planted = true
			_stop_planting()
		return

	_collect_ration()
	var at: Vector3 = player.global_position
	for id: String in ["CP1", "CP2"]:
		if ORDER.find(id) <= ORDER.find(checkpoint["id"]):
			continue
		var bounds: Dictionary = level.layout["checkpoints"][id]
		if AABB(_vector(bounds["min"]), _vector(bounds["max"]) - _vector(bounds["min"])).has_point(at):
			var entry := "west" if at.y < -0.5 else ("east" if at.x > 20.0 else "gate")
			_save(id, entry)


func interact() -> bool:
	if planted or not _near_plant_point():
		return false
	_plant_left = float(level.layout["objective"]["plant_seconds"])
	player.velocity = Vector3.ZERO
	player.locked = true
	equipment.set_physics_process(false)
	return true


func _stop_planting() -> void:
	_plant_left = 0.0
	player.locked = false
	equipment.remember_held_actions()
	equipment.set_physics_process(true)


func hint() -> String:
	if _plant_left > 0.0:
		return "Planting charge   %0.1f s" % _plant_left
	if _error != "":
		return _error
	if planted:
		return "Reach the far shaft"
	if _near_plant_point():
		if player.stance == "crawl":
			return "Crouch or stand to plant the charge"
		return "%s   Plant charge" % Controls.interact_label()
	return ""


func _near_plant_point() -> bool:
	var point := _locations.get_node("PlantPoint") as Marker3D
	return player.global_position.distance_to(point.global_position) <= float(_settings["interact_radius"])


func _collect_ration() -> void:
	if vitals.health >= vitals.max_health:
		return
	for ration: String in level.layout["rations"]:
		var marker := _locations.get_node(ration) as Marker3D
		var distance: float = player.global_position.distance_to(marker.global_position)
		if not collected.has(ration) and distance <= float(_settings["ration_radius"]):
			collected.append(ration)
			marker.hide()
			vitals.heal(float(_settings["ration_heal"]))
			return


func _save(id: String, entry := "") -> void:
	var guards := {}
	for guard: Node in level.get_node("Stealth").get_children():
		guards[str(guard.name)] = guard.checkpoint_state()
	var radio := get_tree().get_first_node_in_group("radio_call")
	checkpoint = {
		"id": id, "entry": entry, "planted": planted, "collected": collected.duplicate(),
		"record": record.snapshot(), "guards": guards, "ammo": equipment.ammo.duplicate(),
		"item": equipment.item(), "played_calls": radio.played_calls() if radio != null else [],
	}
	if Checkpoint.write(save_path, checkpoint) == OK:
		_error = ""
	else:
		_error = "Checkpoint available until you quit"


func _on_guard_fired(_guard: Node, _at: Vector3) -> void:
	if not _ending:
		vitals.damage(float(_settings["guard_damage"]))


func _fail() -> void:
	player.locked = true
	equipment.set_physics_process(false)
	failed.emit()


func _finish() -> void:
	_ending = true
	player.locked = true
	equipment.set_physics_process(false)
	var overlay := CanvasLayer.new()
	add_child(overlay)
	var flash := ColorRect.new()
	flash.color = Color(1.0, 0.78, 0.38, 0.8)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(flash)
	var effect := create_tween()
	effect.tween_property(flash, "modulate:a", 0.0, 0.36)
	await effect.finished
	overlay.queue_free()
	completed.emit(record.snapshot())


func _vector(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])
