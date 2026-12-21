extends Control
## Presents the independent 3D viewport with nearest filtering on the output-resolution canvas.

const SETTINGS_PATH := "res://data/render.json"

@onready var room_image: TextureRect = $RoomImage
@onready var room_viewport: SubViewport = $RoomViewport


func _ready() -> void:
	var settings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	var resolution: Array = settings["internal_resolution"]
	set_internal_resolution(Vector2i(int(resolution[0]), int(resolution[1])))
	room_image.texture = room_viewport.get_texture()


func set_internal_resolution(resolution: Vector2i) -> void:
	room_viewport.size = resolution
