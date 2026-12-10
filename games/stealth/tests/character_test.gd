extends SceneTree
## Khai's and the guerrilla's models (S4): every clip exists, loops loop, and each S3 state
## plays the right clip at a rate that keeps the feet planted.

const MAIN_SCENE := preload("res://src/main.tscn")
const KhaiView := preload("res://src/player/khai_view.gd")
const CharacterView := preload("res://src/player/character_view.gd")
const CLIPS := [
	"idle", "walk", "quiet_walk", "run", "crouch_idle", "crouch", "crawl", "crawl_idle",
	"wall_press", "aim", "takedown", "knocked_out", "wake_up", "death",
]

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_mapping()
	await _test_guerrilla()
	await _test_khai_in_scene()
	if _failures.is_empty():
		print("Red Earth character test passed.")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _test_mapping() -> void:
	var cases := [
		["stand", false, false, false, &"idle"],
		["stand", true, false, false, &"run"],
		["stand", true, true, false, &"quiet_walk"],
		["stand", false, true, false, &"idle"],
		["crouch", false, false, false, &"crouch_idle"],
		["crouch", true, false, false, &"crouch"],
		["crouch", true, true, false, &"crouch"],
		["crawl", false, false, false, &"crawl_idle"],
		["crawl", true, true, false, &"crawl"],
		["stand", false, false, true, &"wall_press"],
		["stand", true, false, true, &"wall_press"],
	]
	for c: Array in cases:
		var clip: StringName = KhaiView.clip_for(c[0], c[1], c[2], c[3])
		_check(clip == c[4], "State %s gives %s, expected %s." % [c, clip, c[4]])


func _test_guerrilla() -> void:
	var view: Node3D = CharacterView.new()
	view.model = load("res://art/models/guerrilla.glb")
	root.add_child(view)
	await process_frame
	_check_clips(view, "Guerrilla")
	view.play(&"walk", view.speed_scale_for(&"walk", 1.2))
	await process_frame
	_check(view.animation_player.current_animation == "walk", "The guerrilla does not walk.")
	view.queue_free()


func _test_khai_in_scene() -> void:
	var main := MAIN_SCENE.instantiate()
	root.add_child(main)
	await process_frame
	var khai: CharacterBody3D = main.get_node("PixelDisplay/World/Greybox/Khai")
	var view: Node3D = khai.get_node("Model/Visual")
	await process_frame
	_check_clips(view, "Khai")
	_check(not khai.has_node("Model/Body"), "The capsule stand-in is still in the player scene.")
	var player: AnimationPlayer = view.animation_player

	khai.velocity = Vector3.ZERO
	view.update_from_player()
	_check(player.current_animation == "idle", "Khai standing still does not idle.")

	khai.velocity = Vector3(0, 0, -3.4)
	view.update_from_player()
	_check(player.current_animation == "run", "Khai moving does not run.")
	var rate := 3.4 / (3.147 * 0.92)
	_check(is_equal_approx(player.speed_scale, rate), "Run plays at %f, not %f." % [player.speed_scale, rate])

	khai.quiet = true
	khai.velocity = Vector3(0, 0, -1.7)
	view.update_from_player()
	_check(player.current_animation == "quiet_walk", "Quiet walking does not play quiet_walk.")
	khai.quiet = false

	khai.stance = "crawl"
	khai.velocity = Vector3(0, 0, -0.9)
	view.update_from_player()
	_check(player.current_animation == "crawl", "Crawling does not play crawl.")
	khai.stance = "stand"

	khai.wall_pressed = true
	khai.velocity = Vector3.ZERO
	view.update_from_player()
	_check(player.current_animation == "wall_press", "Pressing a wall does not play wall_press.")
	_check(view.position.z > 0.05, "The model does not move back against the wall.")
	khai.wall_pressed = false
	view.update_from_player()
	_check(is_zero_approx(view.position.z), "The wall offset stays after leaving the wall.")

	view.action_clip = &"death"
	view.update_from_player()
	_check(player.current_animation == "death", "An action clip does not override the state.")
	view.action_clip = &""
	main.queue_free()


func _check_clips(view: Node3D, who: String) -> void:
	var player: AnimationPlayer = view.animation_player
	_check(player != null, "%s has no AnimationPlayer." % who)
	if player == null:
		return
	var loops: Array = view.config["loops"]
	for clip: String in CLIPS:
		_check(player.has_animation(clip), "%s has no %s clip." % [who, clip])
		if player.has_animation(clip):
			var looping := player.get_animation(clip).loop_mode == Animation.LOOP_LINEAR
			_check(looping == loops.has(clip), "%s's %s loop mode is wrong." % [who, clip])


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
