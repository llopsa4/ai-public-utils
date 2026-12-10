extends SceneTree
## P3: the room is framed, the camera leads, the hero cannot leave the play plane.

var failures: PackedStringArray = []
var main: Node3D
var hero: Player
var cam: SideCamera
var room: TestRoom


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	hero = main.get_node("Hero")
	cam = main.get_node("SideCamera")
	room = main.get_node("TestRoom")
	cam.auto_step = false
	_room_is_built()
	_room_is_framed()
	_camera_leads()
	_camera_stays_inside_room()
	await _hero_stays_in_plane()
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Camera tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


func _room_is_built() -> void:
	_check(room.bounds.size == Vector2(56, 18), "room bounds loaded from data")
	for box in ["Floor", "Ceiling", "WallLeft", "WallRight"]:
		_check(room.get_node_or_null(box) is StaticBody3D, "room has %s" % box)


func _room_is_framed() -> void:
	hero.position = Vector3(room.spawn.x, room.spawn.y + 1.0, 0.0)
	cam.snap()
	_check(room.bounds.encloses(cam.view_rect()), "start view lies inside the room")
	_check(cam.view_rect().has_point(Vector2(hero.position.x, hero.position.y)), "hero is in view at start")
	_check(is_equal_approx(cam.position.z, 12.0) and cam.rotation == Vector3.ZERO, "camera looks straight at the plane")


func _camera_leads() -> void:
	hero.position = Vector3(0, 3.0, 0)
	hero.facing = 1
	_settle()
	var right_lead := cam.position.x - hero.position.x
	_check(right_lead > 2.5, "camera leads right when facing right (%.2f)" % right_lead)
	hero.facing = -1
	_settle()
	var left_lead := cam.position.x - hero.position.x
	_check(left_lead < -2.5, "camera leads left when facing left (%.2f)" % left_lead)
	hero.facing = 1
	var before := cam.position.x
	cam.step(1.0 / 60.0)
	_check(cam.position.x > before and cam.position.x < before + 3.0, "lead eases in, not a snap")


func _camera_stays_inside_room() -> void:
	for x in [-100.0, 100.0]:
		hero.position = Vector3(x, 3.0, 0)
		hero.facing = signi(int(x))
		_settle()
		_check(room.bounds.grow(0.001).encloses(cam.view_rect()), "view inside room with hero at x=%d" % x)
	hero.position = Vector3(0, 50.0, 0)
	_settle()
	_check(room.bounds.grow(0.001).encloses(cam.view_rect()), "view inside room with hero high above")


func _hero_stays_in_plane() -> void:
	hero.position = Vector3(room.spawn.x, room.spawn.y + 1.0, 0.0)
	hero.velocity = Vector3(3.0, 0.0, 8.0)
	for i in 30:
		hero.velocity.z = 8.0
		await physics_frame
	_check(absf(hero.position.z) < 0.0001, "z velocity cannot move the hero off the plane (z=%f)" % hero.position.z)
	hero.position.z = 2.0
	await physics_frame
	_check(absf(hero.position.z) < 0.0001, "an off-plane hero is pulled back to the plane")
	hero.position = Vector3(room.spawn.x, room.spawn.y + 1.0, 0.0)
	Input.action_press("move_right")
	for i in 60:
		await physics_frame
	Input.action_release("move_right")
	_check(hero.position.x > room.spawn.x + 2.0, "hero runs right when input is pressed")
	_check(absf(hero.position.z) < 0.0001 and hero.is_on_floor(), "hero ran along the floor in the plane")


func _settle() -> void:
	for i in 600:
		cam.step(1.0 / 60.0)


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures.append(description)
