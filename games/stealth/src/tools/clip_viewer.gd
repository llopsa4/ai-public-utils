extends Node3D
## Review tool (S4): plays every clip on Khai and the guerrilla side by side.
## Left/Right: previous/next clip. Space: pause. Up/Down: playback speed. Q/E: turn the models.
## T: moving clips travel across the ground at their natural speed (on by default).

const TRACK := 4.0

const CharacterView := preload("res://src/player/character_view.gd")
const CLIPS: Array[StringName] = [
	&"idle", &"walk", &"quiet_walk", &"run", &"crouch_idle", &"crouch", &"crawl_idle", &"crawl",
	&"wall_press", &"aim", &"takedown", &"knocked_out", &"wake_up", &"death",
]

var _views: Array[Node3D] = []
var _index := 0
var _speed := 1.0
var _paused := false
var _travel := true
var _distance := 0.0
var _turn := PI - deg_to_rad(30.0)  # the views face -Z; turn them toward the camera

@onready var _label: Label = $UI/Label


func _ready() -> void:
	for entry: Array in [["res://art/models/khai.glb", -0.7], ["res://art/models/guerrilla.glb", 0.7]]:
		var view: Node3D = CharacterView.new()
		view.model = load(entry[0])
		view.position.x = entry[1]
		$Models.add_child(view)
		_views.append(view)
	_show.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	match (event as InputEventKey).keycode:
		KEY_RIGHT:
			_index = (_index + 1) % CLIPS.size()
		KEY_LEFT:
			_index = (_index - 1 + CLIPS.size()) % CLIPS.size()
		KEY_SPACE:
			_paused = not _paused
		KEY_UP:
			_speed = minf(_speed * 2.0, 4.0)
		KEY_DOWN:
			_speed = maxf(_speed * 0.5, 0.125)
		KEY_T:
			_travel = not _travel
		KEY_ESCAPE:
			get_tree().quit()
			return
		_:
			return
	_show()


func _process(delta: float) -> void:
	if Input.is_key_pressed(KEY_Q):
		_turn += delta * 2.0
	if Input.is_key_pressed(KEY_E):
		_turn -= delta * 2.0
	$Models.rotation.y = _turn
	var natural: Dictionary = _views[0].config.get("natural_speed", {}) if not _views.is_empty() else {}
	var clip := String(CLIPS[_index])
	if _travel and natural.has(clip) and not _paused:
		_distance = fmod(_distance + delta * _speed * float(natural[clip]) * float(_views[0].config["scale"]), TRACK)
	elif not natural.has(clip) or not _travel:
		_distance = TRACK * 0.5
	for view in _views:
		view.position.z = TRACK * 0.5 - _distance


func _show() -> void:
	var clip := CLIPS[_index]
	_distance = 0.0
	for view in _views:
		var player: AnimationPlayer = view.animation_player
		if view.current_clip == clip:
			player.speed_scale = 0.0 if _paused else _speed
		else:
			view.play(clip, 0.0 if _paused else _speed)
			player.seek(0.0, true)
	var length: float = _views[0].animation_player.get_animation(clip).length
	_label.text = "%d/%d  %s  (%.2f s)   speed ×%s%s\n←/→ clip   Space pause   ↑/↓ speed   Q/E turn   T travel %s   Esc quit" % [
		_index + 1, CLIPS.size(), clip, length, str(_speed), "   PAUSED" if _paused else "",
		"on" if _travel else "off"
	]
