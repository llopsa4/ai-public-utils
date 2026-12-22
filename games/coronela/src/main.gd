extends Node3D
## Greybox battle map with stand-in units, for judging the camera (C4). Clicking to place a
## squad member is only for trying the wall fade; C5 replaces it with real movement.

const Settings := preload("res://src/settings.gd")
const BattleMap := preload("res://src/map/battle_map.gd")
const MapView := preload("res://src/map/map_view.gd")
const BattleCamera := preload("res://src/camera/battle_camera.gd")
const MAP_PATH := "res://data/maps/trench_greybox.json"
const TEXT_PATH := "res://data/text/ui.json"
const TEAM_COLORS := {
	"squad": Color("3f66a8"), "allies": Color("7d9cc4"), "enemies": Color("e4dfd0")}

var settings := Settings.new()
var map := BattleMap.new()
var units: Array[Node3D] = []
var squad: Array[Node3D] = []
var selected := 0

@onready var view: MapView = $Map
@onready var rig: BattleCamera = $BattleCamera
@onready var selection: MeshInstance3D = $Selection
@onready var hover: MeshInstance3D = $Hover


func _ready() -> void:
	settings.load_from()
	settings.apply(get_viewport())
	map.load_from(MAP_PATH)
	view.show_map(map)
	for team: String in map.starts:
		for tile: Vector2i in map.starts[team]:
			_add_stand_in(team, tile)
	rig.limits = Rect2(Vector2.ZERO, map.world_size())
	select(0)
	rig.snap()
	$Hud/Hint.text = BattleMap.read_json(TEXT_PATH).camera_hint


func _process(delta: float) -> void:
	var feet: Array[Vector3] = []
	for unit in units:
		feet.append(unit.position)
	view.update_fade(rig.camera.global_position, feet, delta)
	var tile := tile_under(get_viewport().get_mouse_position())
	hover.visible = map.is_walkable(tile)
	if hover.visible:
		hover.position = map.tile_to_world(tile) + Vector3.UP * 0.03


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_TAB:
		select((selected + 1) % squad.size())
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		place_selected(tile_under(event.position))


func tile_under(screen: Vector2) -> Vector2i:
	return map.pick(rig.camera.project_ray_origin(screen), rig.camera.project_ray_normal(screen))


func select(index: int) -> void:
	selected = index
	_mark_selected()
	rig.look_at_point(squad[selected].position)


func place_selected(tile: Vector2i) -> void:
	if not map.is_walkable(tile):
		return
	for unit in units:
		if map.world_to_tile(unit.position) == tile:
			return
	squad[selected].position = map.tile_to_world(tile)
	_mark_selected()


func _mark_selected() -> void:
	selection.position = squad[selected].position + Vector3.UP * 0.05


func _add_stand_in(team: String, tile: Vector2i) -> void:
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.3
	capsule.height = 1.7
	var material := StandardMaterial3D.new()
	material.albedo_color = TEAM_COLORS[team]
	capsule.material = material
	var body := MeshInstance3D.new()
	body.mesh = capsule
	body.position.y = capsule.height * 0.5
	var unit := Node3D.new()
	unit.add_child(body)
	unit.position = map.tile_to_world(tile)
	add_child(unit)
	units.append(unit)
	if team == "squad":
		squad.append(unit)
