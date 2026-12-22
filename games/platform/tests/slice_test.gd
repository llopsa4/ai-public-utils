extends SceneTree
## P10, P46: the ruined village slice. Checks the level data against DESIGN §11 and §12 (rooms, one aid
## station, the enemy set, low cover, grenadiers that can be shot from below), the room camera, that
## nobody attacks from off the screen, and plays the whole route with scripted input: start → shelled
## houses → church square → beat the MG gunner → wall-jump up the bell tower → back west over the
## rooftops → drop through the alley to the aid station.
## Ordinary enemies are cleared first so the run tests the route, not the fights; the gunner is fought
## with scripted shots (the hero gets extra health so the run is not a balance test).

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
	await _off_screen()
	await _shot_from_below()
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
	_check(types.get("mg_gunner", 0) == 1, "one MG gunner")
	_check(types.get("grenadier", 0) == 4 and types.has("rifleman") and types.has("shield_soldier") and types.size() == 4, "the village holds German soldiers only, four of them grenadiers")
	_check(not d["wire"].is_empty() and not d["mines"].is_empty() and not d.has("spikes"), "barbed wire and mines are the hazards")
	var gun := Gun.load_data()
	for b: Dictionary in d["boxes"]:
		if str(b["name"]).ends_with("Cover"):
			_check(float(b["h"]) > 0.9 + float(gun["side_offset_y"]) and float(b["h"]) < 2.0, "%s stops a standing shot and can be jumped" % b["name"])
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
	for a: String in [Controls.MOVE_LEFT, Controls.MOVE_RIGHT, Controls.JUMP, Controls.DODGE, Controls.FIRE]:
		Input.action_release(a)
	main.queue_free()
	await process_frame


func _room_camera() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var level: Outskirts = main.room
	var cam: SideCamera = main.cam
	_check(main.room_camera.current == "Village road", "the run starts in the first room (%s)" % main.room_camera.current)
	_check(level.room_at(hero.center())["rect"].grow(0.01).encloses(cam.view_rect()), "the start view stays inside the first room")
	hero.position = Vector3(80.0, 0.95, 0.0)
	await physics_frame
	for i in 120:
		await physics_frame
	var courtyard: Rect2 = level.room_at(hero.center())["rect"]
	_check(main.room_camera.current == "Church square", "moving the hero moves the camera's room")
	_check(courtyard.grow(0.05).encloses(cam.view_rect()), "the view settles inside the Church square")
	await _end(main)


## An enemy past the edge of the camera's room leaves the hero alone; walking in wakes him.
func _off_screen() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var rifleman: Rifleman = null
	for e: Enemy in main.room.enemies:
		if e is Rifleman and absf(e.spawn.x - 72.0) < 0.1:
			rifleman = e
		else:
			e.set_down()
	# On top of nothing, in the open between the two rooms: within his range, but not in the picture.
	(main.room.get_node("SquareCover") as Node).free()
	hero.position = Vector3(62.8, 0.95, 0.0)
	hero.facing = 1
	var quiet := true
	for i in 150:
		await physics_frame
		quiet = quiet and rifleman.state == Rifleman.State.PATROL
	_check(quiet and absf(hero.center().x - rifleman.center().x) < 11.5, "a rifleman off the screen does not notice the hero")
	hero.position.x = 65.0
	var aimed := false
	for i in 120:
		await physics_frame
		aimed = aimed or rifleman.state == Rifleman.State.AIM
	_check(aimed, "and aims once he is in the picture")
	await _end(main)


## Every grenadier can be hit by an upward shot from the floor beside his ledge.
func _shot_from_below() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	hero.health = Health.new(99)
	for e: Enemy in main.room.enemies:
		if not e is Grenadier:
			e.set_down()
	for e: Enemy in main.room.enemies:
		if not e is Grenadier:
			continue
		var before := e.hits
		hero.position = Vector3(e.spawn.x + e.facing * 0.45, e.spawn.y - 1.0 - 5.0 + 0.95, 0.0)
		hero.motor.reset()
		hero.gun.refill()
		Input.action_press(Controls.AIM_UP)
		for i in 10:
			await physics_frame
		Input.action_press(Controls.FIRE)
		await physics_frame
		await physics_frame
		Input.action_release(Controls.FIRE)
		Input.action_release(Controls.AIM_UP)
		_check(e.hits > before, "the grenadier at x=%.1f can be shot from below" % e.spawn.x)
		e.set_down()
	await _end(main)


func _play_route() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var level: Outskirts = main.room
	var gunner: MgGunner = null
	for e: Enemy in level.enemies:
		if e is MgGunner:
			gunner = e
		else:
			e.defeat()
	var deaths := [0]
	hero.died.connect(func() -> void: deaths[0] += 1)
	hero.health = Health.new(99)
	for i in 10:
		await physics_frame

	# 1. East along the ground to the roadblock: over the low cover, the mines and the wire, across both
	#    pits by the broken pillar, and over the fallen wall.
	var reached := await _drive(hero, 1, [19.3, 28.5, 39.0, 44.0, 52.3, 64.5, 81.4, 87.6], func() -> bool: return hero.position.x > 108.0, 1200)
	_check(reached, "the hero reaches the roadblock (x=%.1f)" % hero.position.x)
	_check(hero.health.points == 99, "no wire or mine touches a hero who jumps them on the way (%d)" % hero.health.points)
	_check(main.room_camera.current == "Roadblock", "the camera is at the Roadblock")
	_check(not Abilities.has(Abilities.WALL_JUMP), "wall jump is still locked before the gunner")

	# 2. The gunner: keep facing him and shoot; an empty magazine reloads on the next press.
	var frames := 0
	while not gunner.defeated and frames < 60 * 90:
		var dx := gunner.position.x - hero.position.x
		_hold(signi(int(signf(dx))) if absf(dx) > 8.0 else 0)
		hero.facing = 1 if dx > 0.0 else -1
		if frames % 16 == 0:
			Input.action_press(Controls.FIRE)
		else:
			Input.action_release(Controls.FIRE)
		await physics_frame
		frames += 1
	Input.action_release(Controls.FIRE)
	_check(gunner.defeated, "scripted shots beat the MG gunner (%.0f s)" % (frames * DT))
	hero.health.refill()
	_check(Abilities.has(Abilities.WALL_JUMP), "beating him unlocks wall jump")

	# 3. Into the bell tower and up it, wall to wall.
	reached = await _drive(hero, 1, [], func() -> bool: return hero.position.x > 131.0 and hero.is_on_floor(), 600)
	_check(reached, "the hero enters the bell tower")
	var climbed := await _climb(hero, 18.5)
	_check(climbed, "wall jumps climb the bell tower to the rooftops (top y=%.1f)" % hero.position.y)
	_check(main.room_camera.current == "Rooftops" or main.room_camera.current == "Bell tower", "the camera follows up the tower")

	# 4. West over the rooftops: wire, crenel, mine, cover and the alley's mine, then down the drop.
	reached = await _drive(hero, -1, [104.2, 82.8, 66.3, 59.0, 27.0], func() -> bool: return hero.position.x < 7.5, 1800)
	_check(reached, "the hero runs the rooftops back west (x=%.1f)" % hero.position.x)
	_check(hero.health.points == 99, "nor on the way back (%d)" % hero.health.points)
	_hold(0)
	var landed := false
	for i in 180:
		await physics_frame
		if hero.is_on_floor() and hero.position.y < 2.0:
			landed = true
			break
	_check(landed, "the alley drop lands the hero back on the road")
	_check(main.room_camera.current == "Village road", "the camera is back in the first room")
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
