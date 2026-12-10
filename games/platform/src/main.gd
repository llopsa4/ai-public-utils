extends Node3D
## Wires the test room, the hero, the side camera and the death loop together.

@onready var room: TestRoom = $TestRoom
@onready var hero: Player = $Hero
@onready var cam: SideCamera = $SideCamera

var loop: ShrineLoop


func _ready() -> void:
	hero.position = spawn_point()
	loop = ShrineLoop.new()
	add_child(loop)
	loop.setup(hero, room, spawn_point())
	cam.target = hero
	cam.bounds = room.bounds
	cam.snap()


func spawn_point() -> Vector3:
	return Vector3(room.spawn.x, room.spawn.y + 1.0, 0.0)
