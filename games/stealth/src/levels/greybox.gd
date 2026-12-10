extends Node3D
## Greybox room. Applies the fog preset of whichever camera zone Khai stands in.

@onready var _fog: WorldEnvironment = $Fog
@onready var _camera: Camera3D = $Khai/FollowCamera


func _ready() -> void:
	_camera.zone_changed.connect(_on_zone_changed)
	_on_zone_changed(_camera.zone_name, _camera.fog_preset)


func _on_zone_changed(_zone_name: String, fog_preset: String) -> void:
	if not fog_preset.is_empty():
		_fog.apply_preset(fog_preset)
