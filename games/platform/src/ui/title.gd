class_name Title
extends Node
## The title scene and the game's main scene (P16): a dark, foggy, slowly drifting view of the castle
## outskirts behind the `TitleMenu`. The level behind is frozen (its processing is off) and has no
## hero. A cold start with `-- --slot n` or `-- --measure` skips the menus and goes straight into the
## slice, as before the screens existed; coming back from the game always shows the menus.

const SCENE := "res://src/ui/title.tscn"
## The camera drifts along the road and back, in metres on the play plane.
const CAMERA_FROM := Vector3(6.0, 3.2, 15.0)
const CAMERA_TO := Vector3(27.0, 3.8, 15.0)
const DRIFT_SECONDS := 70.0
const FOG_BOOST := 2.2
const FOV := 55.0

static var _launched := false

var menu: TitleMenu
var camera: Camera3D
var _clock := 0.0


func _ready() -> void:
	Settings.ensure()
	var cold_start := not _launched
	_launched = true
	if cold_start and (FrameProbe.requested() or SaveSlots.chosen() > 0):
		get_tree().change_scene_to_file.call_deferred(TitleMenu.GAME_SCENE)
		return
	SaveSlots.selected = 0
	Music.set_scene(self, "title")
	_build_backdrop()
	menu = TitleMenu.new()
	add_child(menu)


func _process(delta: float) -> void:
	if camera == null:
		return
	_clock += delta
	var t := 0.5 - 0.5 * cos(_clock * TAU / DRIFT_SECONDS)
	camera.position = CAMERA_FROM.lerp(CAMERA_TO, t)


func _build_backdrop() -> void:
	var level := Outskirts.new()
	level.name = "Backdrop"
	level.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(level)
	for child in level.get_children():
		if child is WorldEnvironment:
			child.environment.fog_density *= FOG_BOOST
	camera = Camera3D.new()
	camera.fov = FOV
	camera.position = CAMERA_FROM
	add_child(camera)
	camera.make_current()
