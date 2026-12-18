extends Node
## Reads the player's named actions and the mouse, and hands them to the parent ship each physics
## frame. Runs before the ship (lower priority). Disable this node to drive the ship from code.

const Controls := preload("res://src/input/controls.gd")
const Cursor := preload("res://src/input/cursor.gd")

@onready var ship: Node3D = get_parent()


func _ready() -> void:
	Controls.install()
	process_physics_priority = -1


func _physics_process(_delta: float) -> void:
	ship.move_input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if Input.is_action_just_pressed("dash"):
		ship.request_dash()
	var point = null
	var camera := ship.get_viewport().get_camera_3d()
	if camera != null and DisplayServer.get_name() != "headless":
		point = Cursor.ground_point(camera, ship.global_position.y)
	# Weapons fire toward the cursor, or straight ahead without one (DESIGN §7).
	var abilities := ship.get_node_or_null("Abilities")
	if abilities != null:
		if Input.is_action_just_pressed("fire_primary"):
			abilities.request("primary", point)
		if Input.is_action_just_pressed("role_ability"):
			abilities.request("ability", point)
