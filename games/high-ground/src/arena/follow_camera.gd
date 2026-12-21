extends Camera3D

@onready var _squad: Squad = $"../Squad"
@onready var _offset := position


func _process(_delta: float) -> void:
	var robot := _squad.get_active_robot()
	if robot != null:
		global_position = robot.global_position + _offset
