class_name MapView
extends CanvasLayer
## The map screen (DESIGN §13, P15): revealed rooms as rectangles, doors where rooms touch, and
## markers for the hero, aid stations, living bosses and the dropped pack. Tab / pad Back (the `map`
## action) opens and closes it; opening pauses the game, closing gives the pause back as it was (so
## the P16 pause menu can open the map with `open()` and return to itself). Escape, pad Start and
## the pad's B close it too. Text and shapes only; fonts and colours follow the menu theme in P16.

const BACKDROP := Color(0.03, 0.03, 0.05, 0.985)
const ROOM_FILL := Color(0.13, 0.14, 0.18)
const ROOM_EDGE := Color(0.45, 0.47, 0.55)
const CURRENT_EDGE := Color(0.95, 0.78, 0.35)
const DOOR := Color(0.95, 0.78, 0.35)
const TEXT := Color(0.86, 0.86, 0.9)
const DIM := Color(0.55, 0.56, 0.62)
const MARKER_COLORS := {
	WorldMap.HERO: Color(0.95, 0.95, 1.0),
	WorldMap.SHRINE: Color(1.0, 0.62, 0.25),
	WorldMap.BOSS: Color(0.85, 0.2, 0.2),
	WorldMap.REMAINS: Color(0.55, 0.7, 1.0),
}
const MARKER_LABELS := {
	WorldMap.HERO: "You",
	WorldMap.SHRINE: "Aid station",
	WorldMap.BOSS: "Boss",
	WorldMap.REMAINS: "Dropped pack",
}
const MARGIN := Vector4(60.0, 80.0, 60.0, 90.0)  # left, top, right, bottom
const MARKER_RADIUS := 7.0

signal opened
signal closed

var map: WorldMap
var area_name := ""

var _camera: RoomCamera
var _open := false
var _was_paused := false
var _canvas: Control


func setup(world_map: WorldMap, camera: RoomCamera, area := "") -> void:
	map = world_map
	_camera = camera
	area_name = area


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.ensure()
	_canvas = _Canvas.new()
	_canvas.view = self
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.visible = false
	add_child(_canvas)


func is_open() -> bool:
	return _open


func toggle() -> void:
	if _open:
		close()
	else:
		open()


func open() -> void:
	if _open:
		return
	_open = true
	_was_paused = get_tree().paused
	get_tree().paused = true
	_canvas.visible = true
	_canvas.queue_redraw()
	opened.emit()


func close() -> void:
	if not _open:
		return
	_open = false
	get_tree().paused = _was_paused
	_canvas.visible = false
	closed.emit()


func _exit_tree() -> void:
	if _open and get_tree() != null:
		get_tree().paused = _was_paused


func _input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if (_open or not get_tree().paused) and event.is_action_pressed(Controls.MAP):
		toggle()
		get_viewport().set_input_as_handled()
	elif _open and (event.is_action_pressed("ui_cancel") or _is_start(event)):
		close()
		get_viewport().set_input_as_handled()


static func _is_start(event: InputEvent) -> bool:
	return event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START


## Where the world rectangle `world` lands on a canvas of `size` pixels: scale and the pixel of the
## world point (left, top-in-world). The world's y axis points up, the screen's down.
static func fit(world: Rect2, size: Vector2) -> Dictionary:
	var margin_total := Vector2(MARGIN.x + MARGIN.z, MARGIN.y + MARGIN.w)
	var avail := (size - margin_total).max(Vector2.ONE)
	var s := minf(avail.x / maxf(world.size.x, 0.001), avail.y / maxf(world.size.y, 0.001))
	var used := world.size * s
	var origin := Vector2(MARGIN.x, MARGIN.y) + (avail - used) * 0.5
	return {"scale": s, "origin": origin, "top": world.end.y, "left": world.position.x}


static func to_screen(fitted: Dictionary, p: Vector2) -> Vector2:
	return fitted["origin"] + Vector2((p.x - fitted["left"]) * fitted["scale"], (fitted["top"] - p.y) * fitted["scale"])


func _hint() -> String:
	return Controls.binding_hint(Controls.MAP) + ": close"


class _Canvas extends Control:
	var view: MapView

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		draw_rect(Rect2(Vector2.ZERO, size), MapView.BACKDROP)
		draw_string(font, Vector2(60.0, 56.0), "Map" + (" — " + view.area_name if view.area_name != "" else ""),
				HORIZONTAL_ALIGNMENT_LEFT, -1.0, 28, MapView.TEXT)
		draw_string(font, Vector2(size.x - 360.0, 56.0), view._hint(), HORIZONTAL_ALIGNMENT_RIGHT, 300.0, 16, MapView.DIM)
		var map := view.map
		if map == null or map.visible_rooms().is_empty():
			draw_string(font, size * 0.5, "Nothing explored yet.", HORIZONTAL_ALIGNMENT_CENTER, 300.0, 18, MapView.DIM)
			return
		var fitted := MapView.fit(map.extent(), size)
		var here: String = view._camera.current if view._camera != null else ""
		for r: Dictionary in map.visible_rooms():
			var rect := _screen_rect(fitted, r["rect"])
			draw_rect(rect, MapView.ROOM_FILL)
		for r: Dictionary in map.visible_rooms():
			var rect := _screen_rect(fitted, r["rect"])
			var current: bool = r["name"] == here
			draw_rect(rect, MapView.CURRENT_EDGE if current else MapView.ROOM_EDGE, false, 3.0 if current else 2.0)
			draw_string(font, rect.position + Vector2(8.0, 20.0), r["name"], HORIZONTAL_ALIGNMENT_LEFT,
					maxf(rect.size.x - 12.0, 80.0), 14, MapView.CURRENT_EDGE if current else MapView.TEXT)
		for d: Dictionary in map.visible_doors():
			draw_line(MapView.to_screen(fitted, d["from"]), MapView.to_screen(fitted, d["to"]), MapView.DOOR, 5.0)
		var kinds := {}
		for m: Dictionary in map.markers():
			kinds[m["kind"]] = true
			_draw_marker(MapView.to_screen(fitted, m["at"]), m["kind"])
		var x := 60.0
		for kind: String in [WorldMap.HERO, WorldMap.SHRINE, WorldMap.BOSS, WorldMap.REMAINS]:
			if kinds.has(kind):
				_draw_marker(Vector2(x + MapView.MARKER_RADIUS, size.y - 48.0), kind)
				draw_string(font, Vector2(x + 22.0, size.y - 42.0), MapView.MARKER_LABELS[kind], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, MapView.DIM)
				x += 22.0 + font.get_string_size(MapView.MARKER_LABELS[kind], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16).x + 32.0
		draw_string(font, Vector2(x, size.y - 42.0), "Gold line: a door", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, MapView.DIM)

	func _screen_rect(fitted: Dictionary, world: Rect2) -> Rect2:
		var a := MapView.to_screen(fitted, Vector2(world.position.x, world.end.y))
		var b := MapView.to_screen(fitted, Vector2(world.end.x, world.position.y))
		return Rect2(a, b - a)

	func _draw_marker(at: Vector2, kind: String) -> void:
		var color: Color = MapView.MARKER_COLORS[kind]
		var r := MapView.MARKER_RADIUS
		match kind:
			WorldMap.HERO:
				draw_circle(at, r, color)
				draw_arc(at, r + 3.0, 0.0, TAU, 24, Color(0, 0, 0, 0.8), 2.0)
			WorldMap.SHRINE:
				draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r - 2), at + Vector2(r, 0), at + Vector2(0, r + 2), at + Vector2(-r, 0)]), color)
			WorldMap.BOSS:
				draw_rect(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), color)
				draw_line(at - Vector2(r, r), at + Vector2(r, r), Color(0, 0, 0), 2.0)
				draw_line(at + Vector2(-r, r), at + Vector2(r, -r), Color(0, 0, 0), 2.0)
			WorldMap.REMAINS:
				draw_arc(at, r, 0.0, TAU, 24, color, 3.0)
