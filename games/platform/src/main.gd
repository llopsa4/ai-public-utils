extends Node3D
## Wires a level (the test room or the castle outskirts), the hero, the side camera and the death
## loop together. A level with rooms (Outskirts) gets a RoomCamera and a map (WorldMap, MapView). With a save slot chosen
## (SaveSlots.chosen(): the slot select, or `-- --slot n` on a cold start) a SaveKeeper loads and autosaves it.

@onready var room: TestRoom = $TestRoom if has_node("TestRoom") else $Level
@onready var hero: Player = $Hero
@onready var cam: SideCamera = $SideCamera

var loop: ShrineLoop
var room_camera: RoomCamera
## The save slot being played (SaveSlots.chosen()); null when the game is not saved.
var keeper: SaveKeeper
## The map of a level with rooms, and its screen (Tab / pad Back).
var world_map: WorldMap
var map_view: MapView
## Esc / pad Start: Resume, Map, Settings, Quit to title.
var pause_menu: PauseMenu


func _ready() -> void:
	Settings.ensure()
	hero.position = spawn_point()
	loop = ShrineLoop.new()
	add_child(loop)
	loop.setup(hero, room, spawn_point())
	var slot := SaveSlots.chosen()
	if slot > 0:
		keeper = SaveKeeper.new()
		add_child(keeper)
		keeper.setup(slot, loop, room)
	cam.target = hero
	cam.bounds = room.bounds
	cam.snap()
	if room is Outskirts:
		room_camera = RoomCamera.new()
		add_child(room_camera)
		room_camera.setup(room, hero, cam)
		world_map = WorldMap.new()
		add_child(world_map)
		var explored: Array[String] = []
		if keeper != null:
			explored = keeper.game.rooms
		world_map.setup(room, hero, loop, room_camera, explored)
		map_view = MapView.new()
		add_child(map_view)
		map_view.setup(world_map, room_camera, room.area_name)
		if FrameProbe.requested():
			var probe := FrameProbe.new()
			add_child(probe)
			probe.setup(room, hero)
	Music.set_scene(self, "outskirts", room.enemies)
	pause_menu = PauseMenu.new()
	pause_menu.setup(keeper, map_view)
	add_child(pause_menu)


func spawn_point() -> Vector3:
	return Vector3(room.spawn.x, room.spawn.y + 1.0, 0.0)
