extends SceneTree
## P9 integration check. Run with -- --capture for screenshots and frame timing.

const MAIN := preload("res://src/main.tscn")
const SAVE_DIR := "user://test_saves_front_art"
var failures: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := MAIN.instantiate()
	var game := world.get_node("Game") as Game
	var camera := world.get_node("Camera3D") as IsoCamera
	var art := world.get_node("FrontArt") as FrontArt
	game.autostart = false
	root.add_child(world)
	game.campaign.saves.dir = SAVE_DIR
	game.scenario.start()
	game.hud.refresh()
	art.refresh()
	var capture := "--capture" in OS.get_cmdline_user_args()
	_check(not world.get_node("FrontMap/Rampart").visible, "main uses the imported ramparts")
	_check(art._intact["curtain"].visible and not art._breached["curtain"].visible, "intact curtain")
	_check(art._markers["artillery"].multimesh.instance_count == 4, "four guns shown on the overview")
	_check(not world.get_node("Sun").shadow_enabled, "overview hides expensive directional shadows")
	if capture:
		await _capture("overview")

	camera.pan_ground(Vector2(-190, 53) - camera.focus)
	camera.set_size_clamped(48)
	art.refresh()
	_check(art._batches["artillery"].multimesh.instance_count == 4, "four close-up gun models")
	_check(art._batches["coronela"].multimesh.instance_count == 24, "three figures per starting Coronela squad")
	_check(art._batches["regular"].multimesh.instance_count == 9, "regular figures loaded")
	if capture:
		await _capture("garrison")

	var campaign := game.campaign
	var targets := ["curtain", "santa_clara", "llevant", "portal_nou"]
	var columns := []
	for id: String in targets:
		campaign.forts.damage(id, campaign.forts.max_hp(id))
		columns.append({"target": id, "men": 600, "breached": true})
	var assault := {"id": "assault_12_aug", "date": "1714-08-12", "night": false, "columns": columns}
	campaign.army.start_battle(assault)
	campaign.army.advance_battle_to(campaign.army.battle.start_minute)
	art.refresh()
	for id: String in targets:
		_check(art._breached[id].visible and not art._intact[id].visible, "breach at " + id)
		_check(art._actors.has(id), "animated attacker at " + id)
	_check(art._batches["besieger"].multimesh.instance_count == 20, "five batched besiegers per column")
	_check(art._actors.get("santa_clara", {}).get("clip") == &"walk", "approach uses walk")
	_check(art._actors.get("cor_escudellers", {}).get("clip") == &"fire", "garrison uses fire")
	_check(art._actors.size() == 8, "one animated figure per side at each attacked work")
	var curtain_guard: Node3D = art._actors.get("cor_trinitat", {}).get("node")
	_check(curtain_guard != null and curtain_guard.position.y < 3.0, "curtain garrison stands on the rubble")
	if capture:
		camera.pan_ground(Vector2(-190, 100) - camera.focus)
		camera.set_size_clamped(115)
		art.refresh()
		await _capture("assault")
		await _benchmark()

	_check(campaign.save_manual("manual_1"), "visual regression fixture saves")
	game.scenario.restart()
	art.refresh()
	_check(art._actors.is_empty() and not art._breached["santa_clara"].visible, "restart resets visuals")
	_check(campaign.load_slot("manual_1"), "visual regression fixture loads")
	art.refresh()
	_check(art._actors.has("santa_clara") and art._breached["santa_clara"].visible, "load restores visuals")
	DirAccess.remove_absolute(SAVE_DIR + "/manual_1.json")
	DirAccess.remove_absolute(SAVE_DIR + "/auto_day.json")
	DirAccess.remove_absolute(SAVE_DIR)
	world.free()
	if failures.is_empty():
		print("front_art_test: PASS")
	else:
		for failure in failures:
			printerr("FAIL: ", failure)
	quit(0 if failures.is_empty() else 1)


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)


func _capture(label: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var folder := "res://out" if OS.has_feature("editor") else OS.get_executable_path().get_base_dir().get_base_dir()
	var path := folder.path_join("p9-game-%s-%dp.png" % [label, root.size.y])
	_check(root.get_texture().get_image().save_png(path) == OK, "saved " + path)


func _benchmark() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i in 45:
		await process_frame
	var samples: Array[float] = []
	var start := Time.get_ticks_usec()
	for i in 180:
		await process_frame
		var now := Time.get_ticks_usec()
		samples.append((now - start) / 1000.0)
		start = now
	samples.sort()
	print("P9 four-column fixture at %s (3D scale %.2f): %.2f ms median, %.2f ms p95" %
		[root.size, root.scaling_3d_scale, samples[90], samples[171]])
