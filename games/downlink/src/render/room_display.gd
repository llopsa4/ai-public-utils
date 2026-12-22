extends Control
## Presents the independent 3D viewport with nearest filtering on the output-resolution canvas.

const SETTINGS_PATH := "res://data/render.json"
const RoomLayout := preload("res://src/level/room_layout.gd")

var _ship: Node3D
var _camera: Camera3D
var _camera_origin: Vector3

@onready var room_image: TextureRect = $RoomImage
@onready var room_viewport: SubViewport = $RoomViewport


func _ready() -> void:
	var settings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	var resolution: Array = settings["internal_resolution"]
	set_internal_resolution(Vector2i(int(resolution[0]), int(resolution[1])))
	room_image.texture = room_viewport.get_texture()


func set_internal_resolution(resolution: Vector2i) -> void:
	room_viewport.size = resolution


func enable_large_arena(room: Node3D, ship: Node3D) -> void:
	RoomLayout.expand_arena(room)
	_ship = ship
	_camera = room.get_node("IsometricCamera")
	_camera_origin = _camera.position
	$EnemyBars.follow_ship = ship
	process_physics_priority = 10
	_update_follow_camera()


func _physics_process(_delta: float) -> void:
	if is_instance_valid(_ship):
		_update_follow_camera()


func _update_follow_camera() -> void:
	var half_height := _camera.size * 0.5
	var camera_up := _camera.basis.y
	var view_size := _camera.get_viewport().get_visible_rect().size
	var ground_view_half_size := Vector2(
		half_height * view_size.x / view_size.y,
		half_height / Vector2(camera_up.x, camera_up.z).length())
	# Leave room for the visible cliffs and riverbank, while keeping the camera on the terrain.
	var margin := Vector2(2.5, 2.5)
	var limit := (RoomLayout.ARENA_HALF_SIZE - ground_view_half_size + margin).max(Vector2.ZERO)
	var at := RoomLayout.to_screen(_ship.position).clamp(-limit, limit)
	_camera.position = _camera_origin + RoomLayout.to_world([at.x, at.y])
