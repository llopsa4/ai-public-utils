extends SceneTree

const Placement = preload("res://scripts/placement.gd")
const BaseScene = preload("res://scenes/base.tscn")

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var board := Placement.new(PackedStringArray([".f=~", ".T#.", "...."]), Rect2i(0, 0, 1, 1))
	_expect(board.barricade_cell == Placement.NO_CELL, "The single barricade starts in reserve.")
	for cell in [Vector2i(-1, 0), Vector2i(4, 0), Vector2i(0, 3), Vector2i(0, 0),
			Vector2i(3, 0), Vector2i(1, 1), Vector2i(2, 1)]:
		_expect(not board.place_or_move(cell), "Reject blocked cell %s." % cell)
	_expect(board.place_or_move(Vector2i(0, 2)), "Grass accepts placement.")
	_expect(board.place_or_move(Vector2i(1, 0)), "The single barricade can move to a field.")
	_expect(board.place_or_move(Vector2i(2, 0)), "The single barricade can move to a road.")
	_expect(not board.place_or_move(Vector2i(3, 0)), "Reject an invalid move.")
	_expect(board.barricade_cell == Vector2i(2, 0), "An invalid move preserves the old cell.")
	board.undo()
	_expect(board.barricade_cell == Placement.NO_CELL, "Undo returns the barricade to reserve.")
	_expect(board.place_or_move(Vector2i(0, 2)), "The same piece can be placed again.")

	var base = BaseScene.instantiate()
	root.add_child(base)
	current_scene = base
	await process_frame
	var camera: Camera3D = base.get_node("Camera")
	var initial_basis := camera.basis
	var center_cell := Vector2i(46, 48)
	var center_screen := root.get_visible_rect().get_center()
	_expect(base.placement.bounds.size == Vector2i(96, 96), "The complete map loads.")
	_expect(base._cell_at(center_screen) == center_cell, "The opening camera centers on HQ.")
	_expect(not base._grid.visible, "The grid starts hidden.")
	await create_timer(0.25).timeout
	_expect(base.placement.barricade_cell == Placement.NO_CELL, "Idle preparation preserves the starting piece.")

	base.place_button.pressed.emit()
	_expect(base._grid.visible, "The place button opens the grid.")
	_mouse(base, MOUSE_BUTTON_LEFT, center_screen)
	_expect(base._grid.visible and base.placement.barricade_cell == Placement.NO_CELL, "Clicking HQ keeps placement open.")
	var first := Vector2i(49, 48)
	var second := Vector2i(44, 49)
	_mouse(base, MOUSE_BUTTON_LEFT, camera.unproject_position(base._cell_center(first)))
	_expect(base.placement.barricade_cell == first, "A world click snaps to the projected cell.")
	_expect(base._barricade.visible and not base._grid.visible, "Confirming shows the piece and hides the grid.")
	base.place_button.pressed.emit()
	_mouse(base, MOUSE_BUTTON_RIGHT, center_screen)
	_expect(base.placement.barricade_cell == first and not base._grid.visible, "Canceling a move preserves the old cell.")
	base.place_button.pressed.emit()
	_mouse(base, MOUSE_BUTTON_LEFT, camera.unproject_position(base._cell_center(second)))
	_expect(base.placement.barricade_cell == second, "The move button relocates the placed piece.")
	base.undo_button.pressed.emit()
	_expect(base.placement.barricade_cell == Placement.NO_CELL and not base._barricade.visible, "Undo restores reserve and removes the model.")

	var initial_size := camera.size
	_mouse(base, MOUSE_BUTTON_WHEEL_UP, center_screen)
	_expect(camera.size < initial_size, "Scroll zooms the orthographic camera.")
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	drag.position = center_screen
	drag.relative = Vector2(70, 50)
	base._unhandled_input(drag)
	_expect(base._cell_at(center_screen) != center_cell, "Middle drag pans across the map.")
	_expect(camera.basis.is_equal_approx(initial_basis), "Pan and zoom preserve camera orientation.")
	base._recenter()
	_expect(base._cell_at(center_screen) == center_cell, "Recenter returns to HQ.")

	if _failures == 0:
		print("LP3D1 placement and camera checks passed.")
	quit(0 if _failures == 0 else 1)


func _mouse(base: Node, button: MouseButton, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.position = at
	base._unhandled_input(event)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
