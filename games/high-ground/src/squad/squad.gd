class_name Squad
extends Node3D
## The numbered roster of hover robots, the active selection, the solo or squad movement mode and the
## shared input that drives them. Later units add robots with `add_robot()`, read `get_active_robot()`
## and `get_robot()`, and listen for the signals. `step()` is the whole per-frame update, so a test can
## call it with an exact delta and switch off the live keyboard with `live_input`.

signal robot_added(robot: Robot, slot: int)
signal selection_changed(slot: int)
signal mode_changed(squad_mode: bool)
signal post_changed(robot: Robot)  ## a post was set, a perch order was confirmed, or a recall started
signal order_preview_changed(active: bool)  ## a perch order preview opened or closed
signal roster_reset  ## a restart removed the recruits and put the starter back

const SLOT_COUNT := 3
const ROBOT_SCENE := preload("res://src/squad/robot.tscn")
## Screen-up and screen-right on the ground, used when no camera is active (the arena camera looks
## along -X and -Z).
const DEFAULT_UP := Vector3(-1, 0, -1)
const DEFAULT_RIGHT := Vector3(1, 0, -1)

## The robot already placed in the arena scene, which takes slot 1.
@export var starter_path: NodePath
@export var starter_variant := "balanced"
## The node whose children are the arena's `Perch` nodes.
@export var perches_path: NodePath

var robots: Array[Robot] = []
var perches: Array[Perch] = []
var active_slot := 0
var squad_mode := false
## When false, `step()` uses `screen_input` as given instead of reading the keyboard, and the cursor
## stays at `cursor_screen`.
var live_input := true
## Movement input in screen terms: x to the right, y downward on the screen, length at most 1.
var screen_input := Vector2.ZERO
## The mouse position in viewport pixels, used to aim posts and perch previews.
var cursor_screen := Vector2.ZERO
## The open perch order preview: the robot that will go and the perch it is aimed at.
var pending_robot: Robot = null
var pending_perch: Perch = null

var _starter: Robot = null
var _starter_home := Vector3.ZERO
var _starter_heading := Vector3.ZERO


func _ready() -> void:
	robots.resize(SLOT_COUNT)
	var perch_root := get_node_or_null(perches_path)
	if perch_root != null:
		for child in perch_root.get_children():
			if child is Perch:
				perches.append(child)
	if not starter_path.is_empty():
		var starter := get_node_or_null(starter_path) as Robot
		if starter != null:
			starter.configure(starter_variant)
			_starter = starter
			_starter_home = starter.global_position
			_starter_heading = starter.heading
			_register(starter)
	_refresh_selection()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	for slot in SLOT_COUNT:
		if event.is_action_pressed("select_%d" % (slot + 1)):
			select_slot(slot)
			return
	if event.is_action_pressed("toggle_squad"):
		toggle_squad_mode()
	elif event.is_action_pressed("dash"):
		command_dash()
	elif event.is_action_pressed("post"):
		command_post()
	elif event.is_action_pressed("recall"):
		command_recall()
	elif event.is_action_pressed("perch_order"):
		begin_perch_order()
	elif event.is_action_pressed("order_confirm"):
		confirm_perch_order()
	elif event.is_action_pressed("order_cancel"):
		cancel_perch_order()


func _process(_delta: float) -> void:
	if live_input:
		cursor_screen = get_viewport().get_mouse_position()


func _physics_process(delta: float) -> void:
	tick(delta)


## One live frame: read the keyboard (unless `live_input` is off), then `step()`.
func tick(delta: float) -> void:
	if live_input:
		screen_input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	step(delta)


## Advance every robot by `delta` using the current input and mode.
func step(delta: float) -> void:
	var direction := world_direction(screen_input)
	var active := get_active_robot()
	for robot in robots:
		if robot == null:
			continue
		robot.set_move_direction(direction if squad_mode or robot == active else Vector3.ZERO)
		robot.step(delta)
	_refresh_selection()


## Add a robot of the given variant at a world position, in the next empty slot. Returns it, or null
## when the roster is full or the variant is unknown. The selection does not change.
func add_robot(variant_id: String, world_position: Vector3) -> Robot:
	var slot := robots.find(null)
	if slot < 0:
		return null
	var robot := ROBOT_SCENE.instantiate() as Robot
	if not robot.configure(variant_id):
		robot.free()
		return null
	robot.set_slot(slot)
	add_child(robot)
	robot.global_position = Vector3(world_position.x, 0.0, world_position.z)
	_register(robot)
	_refresh_selection()
	return robot


## Back to the start of a run: every recruit is removed, the starter returns to its spawn as a fresh
## balanced robot, all perches are free, slot 1 is selected in solo mode and any preview is closed.
func reset_roster() -> void:
	cancel_perch_order()
	for slot in robots.size():
		var robot := robots[slot]
		if robot != null and robot != _starter:
			robots[slot] = null
			remove_child(robot)
			robot.queue_free()
	for perch in perches:
		perch.release(perch.reserved_by)
	if _starter != null:
		robots[0] = _starter
		_starter.reset_to(starter_variant, _starter_home, _starter_heading)
		_starter.set_slot(0)
	var was_active := active_slot
	active_slot = 0
	squad_mode = false
	screen_input = Vector2.ZERO
	if was_active != 0:
		selection_changed.emit(0)
	mode_changed.emit(false)
	_refresh_selection()
	roster_reset.emit()


func get_active_robot() -> Robot:
	return robots[active_slot] if active_slot < robots.size() else null


func get_robot(slot: int) -> Robot:
	return robots[slot] if slot >= 0 and slot < robots.size() else null


func robot_count() -> int:
	return robots.size() - robots.count(null)


## Select a recruited robot by 0-based slot. Empty or unknown slots do nothing and return false.
func select_slot(slot: int) -> bool:
	if get_robot(slot) == null:
		return false
	if slot != active_slot:
		cancel_perch_order()
		active_slot = slot
		selection_changed.emit(slot)
	_refresh_selection()
	return true


func toggle_squad_mode() -> void:
	squad_mode = not squad_mode
	mode_changed.emit(squad_mode)
	_refresh_selection()


## Dash the active robot in solo mode, or every eligible robot in squad mode, along the current input
## direction or each robot's own last heading. Returns how many robots started a dash.
func command_dash() -> int:
	var direction := world_direction(screen_input)
	var started := 0
	for robot in robots:
		if robot == null or (not squad_mode and robot != get_active_robot()):
			continue
		if robot.try_dash(direction):
			started += 1
	return started


## Post the active mobile robot where it stands, aimed at the cursor projected onto the ground. Returns
## whether a post was set. Any open perch preview closes.
func command_post() -> bool:
	var robot := get_active_robot()
	if robot == null or not robot.is_mobile():
		return false
	cancel_perch_order()
	if not robot.post_here(aim_toward_cursor(robot, robot.global_position)):
		return false
	post_changed.emit(robot)
	return true


## Recall the active posted robot, in either movement mode. A ground post clears at once; a perched
## robot starts its descent. Returns whether a recall started.
func command_recall() -> bool:
	var robot := get_active_robot()
	if robot == null or not robot.recall():
		return false
	post_changed.emit(robot)
	return true


## Open a perch order preview for the active mobile robot. With no `target` it uses the empty perch under
## the cursor. Refused for an occupied or reserved perch, or for a robot that is not mobile.
func begin_perch_order(target: Perch = null) -> bool:
	var robot := get_active_robot()
	if target == null:
		target = perch_under_cursor()
	if robot == null or not robot.is_mobile() or target == null or not target.is_free():
		return false
	var was_open := pending_robot != null
	pending_robot = robot
	pending_perch = target
	if not was_open:
		order_preview_changed.emit(true)
	return true


## Confirm the open preview: reserve the perch and send the robot up, aimed where the cursor points from
## the perch slot. Returns false, closing the preview, when the order is no longer valid.
func confirm_perch_order() -> bool:
	if pending_robot == null:
		return false
	var robot := pending_robot
	var target := pending_perch
	var aim := pending_aim()
	cancel_perch_order()
	if not robot.is_mobile() or not target.reserve(robot):
		return false
	if not robot.begin_ascent(target, aim):
		target.release(robot)
		return false
	post_changed.emit(robot)
	return true


## Close the preview without ordering anything.
func cancel_perch_order() -> void:
	if pending_robot == null:
		return
	pending_robot = null
	pending_perch = null
	order_preview_changed.emit(false)


## The direction the open preview is aimed: from the perch slot toward the cursor on the slot's height.
func pending_aim() -> Vector3:
	if pending_robot == null:
		return Vector3.ZERO
	return aim_toward_cursor(pending_robot, pending_perch.slot_position())


## The empty or occupied perch whose top face lies under the cursor, or null.
func perch_under_cursor() -> Perch:
	var point: Variant = cursor_world(Perch.TOP_HEIGHT)
	if point == null:
		return null
	for perch in perches:
		if perch.contains_point(point):
			return perch
	return null


## Where the cursor ray meets the horizontal plane at `height`, or null when it never does.
func cursor_world(height: float) -> Variant:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null:
		return null
	return Plane(Vector3.UP, height).intersects_ray(
			camera.project_ray_origin(cursor_screen), camera.project_ray_normal(cursor_screen))


## The horizontal unit direction from `origin` to the cursor on that origin's height plane. When the
## cursor sits on the origin, the robot's last heading is used.
func aim_toward_cursor(robot: Robot, origin: Vector3) -> Vector3:
	var point: Variant = cursor_world(origin.y)
	if point != null:
		var direction: Vector3 = point - origin
		direction.y = 0.0
		if direction.length_squared() > 0.0001:
			return direction.normalized()
	return robot.heading


## Convert screen-relative input to a ground direction using the active camera's orientation.
func world_direction(input: Vector2) -> Vector3:
	var up := DEFAULT_UP
	var right := DEFAULT_RIGHT
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null:
		up = _flatten(-camera.global_basis.z, up)
		right = _flatten(camera.global_basis.x, right)
	return (right.normalized() * input.x - up.normalized() * input.y).limit_length(1.0)


func _flatten(vector: Vector3, fallback: Vector3) -> Vector3:
	vector.y = 0.0
	return vector if vector.length_squared() > 0.0001 else fallback


func _register(robot: Robot) -> void:
	var slot := robots.find(null)
	if slot < 0:
		return
	robots[slot] = robot
	robot.set_slot(slot)
	robot_added.emit(robot, slot)


func _refresh_selection() -> void:
	for slot in robots.size():
		var robot := robots[slot]
		if robot != null:
			robot.set_selection(slot == active_slot, squad_mode)
