extends Control
## Enlarge the fixed 3D viewport while leaving room for native-resolution UI.

@onready var pixel_display: SubViewportContainer = $PixelDisplay
@onready var world: SubViewport = $PixelDisplay/World


func _ready() -> void:
	resized.connect(_fit_world_to_window)
	_fit_world_to_window()


func _fit_world_to_window() -> void:
	var world_size := Vector2(world.size)
	var fit := minf(size.x / world_size.x, size.y / world_size.y)
	pixel_display.scale = Vector2(fit, fit)
	pixel_display.position = (size - world_size * fit) * 0.5
