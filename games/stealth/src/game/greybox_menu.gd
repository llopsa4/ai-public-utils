extends CanvasLayer
## Controller and desktop navigation for the greybox and playable slice.

const Controls := preload("res://src/player/controls.gd")
const Checkpoint := preload("res://src/save/slice_checkpoint.gd")
const SliceMission := preload("res://src/game/slice_mission.gd")
const HudStyle := preload("res://src/hud/hud_style.gd")
const TITLE_VIEW := "res://art/ui/title_camp.png"

enum Screen { PLAYING, TITLE, PAUSE, BRIEFING, FAILED, COMPLETE }

var screen := Screen.PLAYING
var checkpoint_path := Checkpoint.PATH
var mission: Node
var _overlay := CenterContainer.new()
var _heading := Label.new()
var _details := Label.new()
var _primary := Button.new()
var _secondary := Button.new()
var _slice := Button.new()
var _continue := Button.new()
var _confirm_down := false
var _title_art := TextureRect.new()


func _ready() -> void:
	Controls.register_defaults()
	_confirm_down = Input.is_action_pressed("ui_accept")
	var shade := ColorRect.new()
	shade.color = Color(0.050, 0.046, 0.036, 0.48)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var style := HudStyle.panel(Color("#161710"))
	style.border_width_left = 3
	style.content_margin_top = 18.0
	style.content_margin_bottom = 18.0
	style.content_margin_left = 24.0
	style.content_margin_right = 24.0
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size.x = 360.0
	_overlay.add_child(panel)
	_title_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_title_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_title_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_title_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(TITLE_VIEW):
		_title_art.texture = load(TITLE_VIEW)
	add_child(_title_art)
	add_child(shade)
	add_child(_overlay)
	_overlay.visibility_changed.connect(func() -> void: shade.visible = _overlay.visible)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	panel.add_child(rows)
	_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	HudStyle.style_label(_heading)
	var title_font := SystemFont.new()
	title_font.font_names = PackedStringArray(["Georgia", "Liberation Serif"])
	_heading.add_theme_font_override("font", title_font)
	_heading.add_theme_font_size_override("font_size", 43)
	rows.add_child(_heading)
	_details.custom_minimum_size.x = 340
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_details)
	for button: Button in [_primary, _slice, _continue, _secondary]:
		button.custom_minimum_size.y = 48.0
		button.add_theme_font_size_override("font_size", 21)
		button.add_theme_color_override("font_color", Color("#E9DFC9"))
		button.add_theme_stylebox_override("normal", HudStyle.panel(Color("#23241B")))
		button.add_theme_stylebox_override("hover", HudStyle.panel(Color("#393323")))
		button.add_theme_stylebox_override("pressed", HudStyle.panel(Color("#4D3D28")))
		var focus_style := HudStyle.panel(Color("#00000001"))
		focus_style.border_color = Color("#E8BA75")
		focus_style.set_border_width_all(2)
		focus_style.draw_center = false
		button.add_theme_stylebox_override("focus", focus_style)
		rows.add_child(button)
	_primary.pressed.connect(_play)
	_secondary.pressed.connect(_leave)
	_slice.text = "Play slice"
	_slice.pressed.connect(_play_slice)
	_continue.text = "Continue"
	_continue.pressed.connect(_continue_slice)
	_show_screen(Screen.TITLE)


func _input(event: InputEvent) -> void:
	if not event is InputEventJoypadButton or not event.is_action("ui_accept"):
		return
	var fresh := event.is_pressed() and not _confirm_down
	_confirm_down = event.is_pressed()
	if screen == Screen.PLAYING:
		return
	get_viewport().set_input_as_handled()
	var focused := get_viewport().gui_get_focus_owner() as Button
	if fresh and focused != null and _overlay.is_ancestor_of(focused) and not focused.disabled:
		focused.pressed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	var pause_pressed := event.is_action_pressed(Controls.PAUSE)
	var back_pressed := event.is_action_pressed("ui_cancel")
	if screen == Screen.PLAYING and (pause_pressed or _escape_pressed(event)):
		_show_screen(Screen.PAUSE)
	elif screen == Screen.PAUSE and (pause_pressed or back_pressed):
		_play()
	elif screen == Screen.BRIEFING and back_pressed:
		_leave()
	elif screen in [Screen.FAILED, Screen.COMPLETE] and back_pressed:
		_leave()
	else:
		return
	get_viewport().set_input_as_handled()


func _escape_pressed(event: InputEvent) -> bool:
	return event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE


func _show_screen(next: Screen) -> void:
	var modal := [Screen.TITLE, Screen.BRIEFING, Screen.FAILED, Screen.COMPLETE]
	if next in modal or (next == Screen.PLAYING and screen in modal):
		for hud_name in ["AlertHud", "SensorScope", "HealthBar", "EquipmentPanel"]:
			var hud := get_parent().get_node(hud_name) as Control
			hud.visible = next == Screen.PLAYING
	screen = next
	_title_art.visible = next == Screen.TITLE
	var showing := screen != Screen.PLAYING
	_overlay.visible = showing
	get_tree().paused = showing
	if showing:
		var title := screen == Screen.TITLE
		_slice.visible = title
		_continue.visible = title and not Checkpoint.read(checkpoint_path).is_empty()
		_slice.text = "New slice" if _continue.visible else "Play slice"
		_details.visible = screen in [Screen.BRIEFING, Screen.COMPLETE]
		_primary.visible = screen != Screen.COMPLETE
		_secondary.visible = true
		_secondary.text = "Quit" if title else "Quit to title"
		match screen:
			Screen.TITLE:
				_heading.text = "Red Earth"
				_primary.text = "Start"
			Screen.PAUSE:
				_heading.text = "Paused"
				_primary.text = "Resume"
			Screen.BRIEFING:
				_heading.text = "Briefing"
				_primary.text = "Begin"
				_secondary.text = "Back"
				_details.text = "Major Hale: a Viet Cong supply store lies in the tunnels under a jungle camp. Destroy it with one charge. Exit by the far shaft."
			Screen.FAILED:
				_heading.text = "Khai fell"
				_primary.text = "Restart checkpoint"
			Screen.COMPLETE:
				_heading.text = "Slice complete"
		var focus := _primary if _primary.visible else _secondary
		focus.grab_focus()


func _play() -> void:
	if screen == Screen.BRIEFING:
		_start_mission({})
		return
	if screen == Screen.FAILED:
		_start_mission(mission.checkpoint)
		return
	_show_screen(Screen.PLAYING)


func _play_slice() -> void:
	_show_screen(Screen.BRIEFING)


func _continue_slice() -> void:
	var saved := Checkpoint.read(checkpoint_path)
	if not saved.is_empty():
		_start_mission(saved)


func _start_mission(saved: Dictionary) -> void:
	var level := _mount_slice()
	if level == null:
		return
	mission = SliceMission.new()
	mission.save_path = checkpoint_path
	level.add_child(mission)
	mission.failed.connect(_show_screen.bind(Screen.FAILED))
	mission.completed.connect(_show_result)
	level.exit_reached.connect(get_parent().get_node("AlertHud").trigger_alert_feedback)
	mission.start(saved)
	_show_screen(Screen.PLAYING)


func _mount_slice() -> Node3D:
	var scene := load("res://src/levels/slice.tscn") as PackedScene
	if scene == null:
		return null
	var world: SubViewport = get_parent().get_node("PixelDisplay/World")
	var radio := get_tree().get_first_node_in_group("radio_call")
	if radio != null:
		radio.restore_played([])
	var previous := world.get_child(0)
	world.remove_child(previous)
	previous.queue_free()
	var level := scene.instantiate() as Node3D
	world.add_child(level)
	return level


func _show_result(record: Dictionary) -> void:
	var kills: Dictionary = record["kills"]
	var knockouts: Dictionary = record["knockouts"]
	_details.text = "Kills   %d\nKnockouts   %d" % [
		int(kills["vc"]) + int(kills["us"]), int(knockouts["vc"]) + int(knockouts["us"])]
	_show_screen(Screen.COMPLETE)


func _leave() -> void:
	if screen == Screen.TITLE:
		get_tree().quit()
	elif screen == Screen.BRIEFING:
		_show_screen(Screen.TITLE)
		_slice.grab_focus()
	elif screen in [Screen.PAUSE, Screen.FAILED, Screen.COMPLETE]:
		get_tree().reload_current_scene()
