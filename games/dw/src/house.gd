extends Node3D

const Sim = preload("res://src/house_sim.gd")
const World = preload("res://src/house_world.gd")
const Hud = preload("res://src/house_hud.gd")
const CAPTURE_SIZE := Vector2i(1280, 720)

var sim: Sim
var world: World
var hud: Hud
var selected: Array[String] = ["fighter"]
var pending := ""
var paused := false
var accumulator := 0.0
var clock := 0.0
var dialog_index := -1
var dialogue: Array
var args := OS.get_cmdline_user_args()
var _capture := args.has("--capture")
var _smoke := args.has("--smoke")
var _benchmark := args.has("--benchmark")
var _elapsed := 0.0
var _times := PackedFloat64Array()
var _mouse_origin := Vector2.ZERO
var _dragging := false


func _ready() -> void:
	Engine.max_fps = 0 if _benchmark else 60
	if args.has("--reduced"):
		get_viewport().scaling_3d_scale = 0.75
	if _benchmark:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	dialogue = Sim.data("story").dialogue.m01Start
	hud = Hud.new()
	add_child(hud)
	hud.command.connect(_command)
	_reset()


func _reset() -> void:
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()
	sim = Sim.new()
	world = World.new(sim)
	add_child(world)
	if args.has("--crowd"):
		world.add_crowd()
	selected = ["fighter"]
	pending = ""
	paused = false
	accumulator = 0.0
	dialog_index = 0
	hud.close_retry()
	hud.show_result("")
	_show_dialogue()
	if _capture or _benchmark:
		dialog_index = -1
		hud.show_dialogue({})
	hud.update_state(sim, selected, pending, paused)


func _show_dialogue() -> void:
	hud.show_dialogue(dialogue[dialog_index] if dialog_index >= 0 else {})


func _advance_dialogue() -> void:
	if hud.finish_typing():
		return
	dialog_index += 1
	if dialog_index >= dialogue.size():
		dialog_index = -1
	_show_dialogue()


func _process(delta: float) -> void:
	_elapsed += delta
	clock += delta
	if _smoke and _elapsed > 1.0:
		print("HOUSE_SMOKE_OK actors=%d crates=%d dialogue=%d" % [sim.actors.size(), sim.crates.size(), dialogue.size()])
		get_tree().quit()
		return
	if _capture:
		_capture_frames()
	if _benchmark:
		_record_frames(delta)
	if _dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_dragging = false
		hud.show_drag(Rect2())
	if dialog_index < 0 and not paused and sim.status == "playing" and not hud.confirming:
		accumulator += minf(delta, 0.25)
		while accumulator >= Sim.STEP:
			accumulator -= Sim.STEP
			sim.step()
		_pan(delta)
	if sim.status != "playing":
		hud.show_result(sim.status)
	var alpha := clampf(accumulator / Sim.STEP, 0.0, 1.0)
	var visual_dt := 0.0 if paused or hud.confirming or dialog_index >= 0 else delta
	world.draw_state(alpha, delta, selected, clock, visual_dt)
	hud.update_state(sim, selected, pending, paused)


func _pan(delta: float) -> void:
	var input := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))
		- float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
		- float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	)
	if input != Vector2.ZERO:
		world.camera_focus += input.normalized().rotated(-0.63) * delta * world.camera.size * 0.65
		world.update_camera()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_on_key(event)
	elif event is InputEventMouseButton:
		_on_mouse_button(event)
	elif event is InputEventMouseMotion and _dragging:
		hud.show_drag(Rect2(_mouse_origin, event.position - _mouse_origin).abs())


func _on_key(event: InputEventKey) -> void:
	var key := event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if dialog_index >= 0:
		if key == KEY_ENTER:
			_advance_dialogue()
		elif key == KEY_ESCAPE:
			dialog_index = -1
			_show_dialogue()
		return
	if hud.confirming:
		if key in [KEY_ENTER, KEY_Y]:
			_reset()
		elif key in [KEY_ESCAPE, KEY_N]:
			hud.close_retry()
		return
	match key:
		KEY_F1: _select("fighter", event.shift_pressed)
		KEY_F2: _select("scout", event.shift_pressed)
		KEY_TAB: _select("scout" if selected.has("fighter") else "fighter", false)
		KEY_F: _command("takedown")
		KEY_L: _command("lure")
		KEY_C: _command("stance")
		KEY_1: _command("pistol")
		KEY_2: _command("club")
		KEY_SPACE: _command("pause")
		KEY_F9:
			var viewport := get_viewport()
			viewport.scaling_3d_scale = 0.75 if viewport.scaling_3d_scale > 0.8 else 1.0
			hud.message("3D render scale  %d%%" % roundi(viewport.scaling_3d_scale * 100.0))
		KEY_ESCAPE:
			pending = ""
		KEY_R: _command("retry")


func _on_mouse_button(event: InputEventMouseButton) -> void:
	if dialog_index >= 0:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_advance_dialogue()
		return
	if hud.confirming or sim.status != "playing":
		return
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		pending = ""
		return
	if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var change := 1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1
		world.zoom_index = clampi(world.zoom_index + change, 0, world.zoom_steps.size() - 1)
		world.update_camera()
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_mouse_origin = event.position
		_dragging = pending == "" and not event.double_click
		if not _dragging:
			_click(event.position, event.shift_pressed, event.ctrl_pressed or event.double_click)
	elif _dragging:
		_dragging = false
		hud.show_drag(Rect2())
		var area := Rect2(_mouse_origin, event.position - _mouse_origin).abs()
		if area.size.length() < 9:
			_click(event.position, event.shift_pressed, event.ctrl_pressed)
		else:
			var boxed: Array[String] = []
			for actor in sim.survivors:
				if area.has_point(world.camera.unproject_position(World.world_point(actor.p, 0.85))):
					boxed.append(actor.id)
			if not boxed.is_empty():
				if not event.shift_pressed:
					selected.clear()
				for id in boxed:
					if not selected.has(id):
						selected.append(id)


func _select(id: String, additive: bool) -> void:
	if not additive:
		selected = [id]
	elif not selected.has(id):
		selected.append(id)
	pending = ""


func _click(screen: Vector2, additive: bool, run: bool) -> void:
	var at := world.point_at(screen).round()
	var zombie := _pick_actor(sim.zombies, screen)
	if pending == "takedown":
		if zombie != "":
			sim.order_target("fighter", "takedown", zombie, run)
			pending = ""
		return
	if pending == "lure":
		if Sim.AREA.has_point(Vector2i(at)) and sim.throw_lure("scout", at):
			pending = ""
		else:
			hud.message("Out of throwing range")
		return
	var survivor := _pick_actor(sim.survivors, screen)
	if survivor != "":
		_select(survivor, additive)
		return
	if selected.is_empty():
		return
	if zombie != "":
		for id in selected:
			sim.order_target(id, "attack", zombie, run)
		return
	for id: String in sim.crates:
		var crate: Dictionary = sim.crates[id]
		var crate_screen := world.camera.unproject_position(World.world_point(crate.p, 0.32))
		var crate_radius := 17.0 * get_viewport().get_visible_rect().size.y / CAPTURE_SIZE.y * 16.0 / world.camera.size
		if not crate.open and sim.visible_in_world(crate.p) and crate_screen.distance_to(screen) <= crate_radius:
			var closest := selected[0]
			for unit in selected:
				if sim.actors[unit].p.distance_to(crate.p) < sim.actors[closest].p.distance_to(crate.p):
					closest = unit
			sim.order_target(closest, "open", id, run)
			return
	for id in selected:
		sim.order_move(id, at, run)


func _pick_actor(group: Array[Dictionary], screen: Vector2) -> String:
	var chosen := ""
	var threshold := 26.0 * float(get_viewport().get_visible_rect().size.y) / CAPTURE_SIZE.y * 16.0 / world.camera.size
	for actor: Dictionary in group:
		if actor.hp <= 0 or not sim.visible_in_world(actor.p):
			continue
		var point := world.camera.unproject_position(World.world_point(actor.p, 0.75))
		var distance := point.distance_to(screen)
		if distance < threshold:
			threshold = distance
			chosen = actor.id
	return chosen


func _command(action: String) -> void:
	if action == "advance":
		_advance_dialogue()
		return
	if action == "confirm":
		_reset()
		return
	if action == "cancel":
		hud.close_retry()
		return
	if dialog_index >= 0:
		return
	match action:
		"retry": hud.open_retry()
		"fighter", "scout": _select(action, Input.is_physical_key_pressed(KEY_SHIFT))
		"stance":
			for id in selected:
				sim.cycle_stance(id)
			pending = ""
		"pause": paused = not paused
		"takedown":
			if selected.has("fighter"):
				pending = "takedown" if pending != "takedown" else ""
		"lure":
			if selected.has("scout"):
				pending = "lure" if pending != "lure" else ""
		"pistol", "club":
			if selected.has("scout"):
				sim.actors.scout.weapon = action


func _capture_frames() -> void:
	if _elapsed > 1.0 and _elapsed - get_process_delta_time() <= 1.0:
		_save_frame("approach")
		sim.actors.fighter.p = Vector2(28, 33)
		sim.actors.fighter.prev = sim.actors.fighter.p
		world.camera_focus = Vector2(32, 32)
		world.update_camera()
	if _elapsed > 2.4:
		_save_frame("interior")
		get_tree().quit()


func _save_frame(name: String) -> void:
	var out_dir := ProjectSettings.globalize_path("res://out")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var image := get_viewport().get_texture().get_image()
	var file := "%s-%dp.png" % [name, image.get_height()]
	var result := image.save_png(out_dir.path_join(file))
	print("CAPTURE %s %dx%d result=%d" % [name, image.get_width(), image.get_height(), result])


func _record_frames(delta: float) -> void:
	if _elapsed > 5.0:
		_times.append(delta * 1000.0)
	if _elapsed > 35.0:
		_times.sort()
		var size := DisplayServer.window_get_size()
		print("BENCH %s resolution=%dx%d scale=%.2f frames=%d p95_ms=%.2f p99_ms=%.2f" % [
			"crowd" if args.has("--crowd") else "encounter", size.x, size.y, get_viewport().scaling_3d_scale, _times.size(),
			_times[floori((_times.size() - 1) * 0.95)], _times[floori((_times.size() - 1) * 0.99)],
		])
		get_tree().quit()
