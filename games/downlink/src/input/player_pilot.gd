extends Node
## Reads the player's named actions and the mouse, and hands them to the parent ship each physics
## frame. Runs before the ship (lower priority). Disable this node to drive the ship from code.
## A held weapon (the autocannon) fires while left click is held; the missile fires per click. Tab and
## the scroll wheel swap weapons (DESIGN §7, §18) when the ship carries more than one.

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
		# The ship sits in a SubViewport that receives no input events, so the swap is polled too.
		# just_pressed still reports a scroll-wheel notch that pressed and released within one frame.
		if Input.is_action_just_pressed("paradigm_next"):
			abilities.shift(1)
		elif Input.is_action_just_pressed("paradigm_previous"):
			abilities.shift(-1)
		if _fires(abilities, "primary", "fire_primary"):
			abilities.request("primary", point)
		if _fires(abilities, "ability", "role_ability"):
			abilities.request("ability", point)


## A held weapon asks every frame its button is down; any other fires once per press.
func _fires(abilities: Node, slot: String, action: String) -> bool:
	var chosen: RefCounted = abilities.ability(slot)
	if chosen != null and chosen.hold:
		return Input.is_action_pressed(action)
	return Input.is_action_just_pressed(action)
