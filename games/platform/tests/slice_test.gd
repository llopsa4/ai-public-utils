extends SceneTree
## P10: the castle outskirts slice. Checks the level data against DESIGN §11 (6–8 rooms, one shrine,
## the enemy set, the Warden), the room camera, and plays the whole route with scripted input:
## start → across the broken rampart and the courtyard → beat the Gate Warden → wall-jump up the gate
## tower → back west along the upper rampart → drop through the postern to the shrine.
## Ordinary enemies are cleared first so the run tests the route, not the fights; the Warden is fought
## with scripted strikes (the hero gets extra health so the run is not a balance test).

const DT := 1.0 / 60.0
const SCENE := "res://src/level/outskirts.tscn"

var failures: PackedStringArray = []
var _jump_frames := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Abilities.clear()
	_level_data()
	await _room_camera()
	Abilities.clear()
	await _play_route()
	Abilities.clear()
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Slice tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


func _level_data() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Outskirts.LEVEL_PATH))
	var rooms: Array = d["rooms"]
	_check(rooms.size() >= 6 and rooms.size() <= 8, "the slice has 6–8 rooms (%d)" % rooms.size())
	_check(d["shrines"].size() == 1, "one shrine")
	var types := {}
	for e: Dictionary in d["enemies"]:
		types[e["type"]] = types.get(e["type"], 0) + 1
	_check(types.get("gate_warden", 0) == 1, "one Gate Warden")
	_check(types.has("hollow_soldier") and types.has("carrion_bat") and types.has("shield_sentinel"), "the three outskirts enemies appear")
	var places: Array[Vector2] = [Vector2(d["spawn"][0], d["spawn"][1] + 0.9)]
	for e: Dictionary in d["enemies"]:
		places.append(Vector2(e["x"], e["y"] + 0.5))
	for s: Dictionary in d["shrines"]:
		places.append(Vector2(s["x"], s["y"] + 0.5))
	for p in places:
		var inside := false
		for r: Dictionary in rooms:
			inside = inside or Rect2(r["x"], r["y"], r["w"], r["h"]).has_point(p)
		_check(inside, "everything placed lies in a room (%s)" % str(p))


func _start() -> Node3D:
	var main: Node3D = (load(SCENE) as PackedScene).instantiate()
	root.add_child(main)
	return main


func _end(main: Node3D) -> void:
	for a: String in [Controls.MOVE_LEFT, Controls.MOVE_RIGHT, Controls.JUMP, Controls.DODGE, Controls.ATTACK]:
		Input.action_release(a)
	main.queue_free()
	await process_frame


func _room_camera() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var level: Outskirts = main.room
	var cam: SideCamera = main.cam
	_check(main.room_camera.current == "Road", "the run starts in the Road (%s)" % main.room_camera.current)
	_check(level.room_at(hero.center())["rect"].grow(0.01).encloses(cam.view_rect()), "the start view stays inside the Road")
	hero.position = Vector3(80.0, 0.95, 0.0)
	await physics_frame
	for i in 120:
		await physics_frame
	var courtyard: Rect2 = level.room_at(hero.center())["rect"]
	_check(main.room_camera.current == "Courtyard", "moving the hero moves the camera's room")
	_check(courtyard.grow(0.05).encloses(cam.view_rect()), "the view settles inside the Courtyard")
	await _end(main)


func _play_route() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var level: Outskirts = main.room
	var warden: GateWarden = null
	for e: Enemy in level.enemies:
		if e is GateWarden:
			warden = e
		else:
			e.defeat()
	var deaths := [0]
	hero.died.connect(func() -> void: deaths[0] += 1)
	hero.health = Health.new(99)
	for i in 10:
		await physics_frame

	# 1. East along the ground to the gatehouse: hop onto the broken pillar and over both spike pits,
	#    over the fallen wall, over the courtyard spikes.
	var reached := await _drive(hero, 1, [39.0, 44.0, 52.3, 80.6], func() -> bool: return hero.position.x > 108.0, 1200)
	_check(reached, "the hero reaches the gatehouse (x=%.1f)" % hero.position.x)
	_check(main.room_camera.current == "Gatehouse", "the camera is in the Gatehouse")
	_check(not Abilities.has(Abilities.WALL_JUMP), "wall jump is still locked before the Warden")

	# 2. The Warden: close in and strike.
	var frames := 0
	while not warden.defeated and frames < 60 * 90:
		var dx := warden.position.x - hero.position.x
		_hold(signi(int(signf(dx))) if absf(dx) > 1.6 else 0)
		if absf(dx) <= 1.6:
			hero.facing = 1 if dx > 0.0 else -1
		if frames % 12 == 0:
			Input.action_press(Controls.ATTACK)
		else:
			Input.action_release(Controls.ATTACK)
		await physics_frame
		frames += 1
	Input.action_release(Controls.ATTACK)
	_check(warden.defeated, "scripted strikes beat the Gate Warden (%.0f s)" % (frames * DT))
	_check(Abilities.has(Abilities.WALL_JUMP), "beating it unlocks wall jump")

	# 3. Into the gate tower and up it, wall to wall.
	reached = await _drive(hero, 1, [], func() -> bool: return hero.position.x > 131.0 and hero.is_on_floor(), 600)
	_check(reached, "the hero enters the gate tower")
	var climbed := await _climb(hero, 18.5)
	_check(climbed, "wall jumps climb the gate tower to the upper rampart (top y=%.1f)" % hero.position.y)
	_check(main.room_camera.current == "Upper rampart" or main.room_camera.current == "Gate tower", "the camera follows up the tower")

	# 4. West along the upper rampart, over its spikes and the crenel, and down the postern drop.
	reached = await _drive(hero, -1, [105.6, 82.8], func() -> bool: return hero.position.x < 7.5, 1800)
	_check(reached, "the hero runs the upper rampart back west (x=%.1f)" % hero.position.x)
	_hold(0)
	var landed := false
	for i in 180:
		await physics_frame
		if hero.is_on_floor() and hero.position.y < 2.0:
			landed = true
			break
	_check(landed, "the postern drop lands the hero back on the Road")
	_check(main.room_camera.current == "Road", "the camera is back in the Road")
	_check(absf(hero.position.x - level.shrines[0].position.x) < 6.0, "the path back ends by the shrine (x=%.1f)" % hero.position.x)
	_check(deaths[0] == 0, "the hero never died on the route")
	await _end(main)


## Holds `dir` and jumps (full height) on passing each x in `jumps`, until `done` or `limit` frames.
func _drive(hero: Player, dir: int, jumps: Array, done: Callable, limit: int) -> bool:
	var pending := jumps.duplicate()
	_jump_frames = 0
	for i in limit:
		if done.call():
			_hold(0)
			Input.action_release(Controls.JUMP)
			return true
		_hold(dir)
		if not pending.is_empty() and (hero.position.x - float(pending[0])) * dir >= 0.0:
			pending.pop_front()
			_jump_frames = 20
		_press_jump()
		await physics_frame
	_hold(0)
	return false


## Wall jumps from side to side until standing above `top_y`, stepping west at the top.
func _climb(hero: Player, top_y: float) -> bool:
	var hold := 1
	_jump_frames = 20
	for i in 900:
		var w := hero.wall_side
		if _jump_frames == 0 and w != 0 and not Input.is_action_pressed(Controls.JUMP):
			hold = -w
			_jump_frames = 18
		if hero.position.y > top_y + 0.5:
			hold = -1
		_hold(hold)
		_press_jump()
		await physics_frame
		if hero.is_on_floor() and hero.position.y > top_y:
			_hold(0)
			Input.action_release(Controls.JUMP)
			return true
	return false


func _press_jump() -> void:
	if _jump_frames > 0:
		Input.action_press(Controls.JUMP)
		_jump_frames -= 1
	else:
		Input.action_release(Controls.JUMP)


func _hold(direction: int) -> void:
	Input.action_release(Controls.MOVE_LEFT)
	Input.action_release(Controls.MOVE_RIGHT)
	if direction > 0:
		Input.action_press(Controls.MOVE_RIGHT)
	elif direction < 0:
		Input.action_press(Controls.MOVE_LEFT)


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures.append(description)
