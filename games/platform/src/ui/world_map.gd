class_name WorldMap
extends Node
## What the map knows (DESIGN §13, P15): which camera rooms the hero has entered, the doors between
## rooms that touch, and the markers inside revealed rooms (hero, shrines, living bosses, the dropped
## remains). MapView draws it. `revealed` is the list the save holds (`SaveGame.rooms`): pass the
## keeper's array to `setup` and every reveal is saved with the next autosave.

signal revealed_room(room_name: String)

## Two rooms touch when they share an edge segment at least this long (metres).
const MIN_DOOR := 0.05
const HERO := "hero"
const SHRINE := "shrine"
const BOSS := "boss"
const REMAINS := "remains"

## Names of the rooms entered so far.
var revealed: Array[String] = []

var _level: Outskirts
var _hero: Player
var _loop: ShrineLoop
var _doors: Array[Dictionary] = []


## `saved` is the slot's room list (shared, not copied); omit it for an unsaved game. The room the
## hero is in at the start is revealed at once, and so is every room the camera enters later.
func setup(level: Outskirts, hero: Player, loop: ShrineLoop, camera: RoomCamera, saved: Array[String] = []) -> void:
	_level = level
	_hero = hero
	_loop = loop
	revealed = saved
	_doors = doors(level.rooms)
	camera.entered.connect(reveal)
	if camera.current != "":
		reveal(camera.current)


## Marks a room as entered; false when it already was or does not exist.
func reveal(room_name: String) -> bool:
	if revealed.has(room_name) or _room(room_name).is_empty():
		return false
	revealed.append(room_name)
	revealed_room.emit(room_name)
	return true


func is_revealed(room_name: String) -> bool:
	return revealed.has(room_name)


## Revealed rooms, as Outskirts.rooms entries ({name, rect}).
func visible_rooms() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in _level.rooms:
		if revealed.has(r["name"]):
			out.append(r)
	return out


## Doors with at least one revealed side: a door to a room not yet entered shows where to go next.
func visible_doors() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d: Dictionary in _doors:
		if revealed.has(d["a"]) or revealed.has(d["b"]):
			out.append(d)
	return out


## Every door of the level, revealed or not.
func all_doors() -> Array[Dictionary]:
	return _doors


## Markers `{kind, at, room}` for things inside revealed rooms; the hero always shows.
func markers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({"kind": HERO, "at": _hero.center(), "room": _level.room_at(_hero.center()).get("name", "")})
	for s: Shrine in _level.shrines:
		_add(out, SHRINE, s.center())
	for e: Enemy in _level.enemies:
		if e.is_boss() and not e.defeated:
			_add(out, BOSS, e.spawn)
	if _loop != null and _loop.remains != null and _loop.remains_amount() > 0:
		_add(out, REMAINS, Vector2(_loop.remains.position.x, _loop.remains.position.y))
	return out


## The rectangle around every revealed room, {} as an empty Rect2 when none is.
func extent() -> Rect2:
	var rooms := visible_rooms()
	if rooms.is_empty():
		return Rect2()
	var box: Rect2 = rooms[0]["rect"]
	for r: Dictionary in rooms:
		box = box.merge(r["rect"])
	return box


## Doors between rooms that touch edge to edge: `{a, b, from, to}`, the shared segment in world
## coordinates. Rooms that only overlap or meet at a corner have no door (a drop between them is
## not one).
static func doors(rooms: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in rooms.size():
		for j in range(i + 1, rooms.size()):
			var a: Rect2 = rooms[i]["rect"]
			var b: Rect2 = rooms[j]["rect"]
			var segment := _shared_edge(a, b)
			if not segment.is_empty():
				out.append({"a": rooms[i]["name"], "b": rooms[j]["name"], "from": segment[0], "to": segment[1]})
	return out


static func _shared_edge(a: Rect2, b: Rect2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var lo := maxf(a.position.y, b.position.y)
	var hi := minf(a.end.y, b.end.y)
	if hi - lo > MIN_DOOR:
		if is_equal_approx(a.end.x, b.position.x):
			out.assign([Vector2(a.end.x, lo), Vector2(a.end.x, hi)])
			return out
		if is_equal_approx(b.end.x, a.position.x):
			out.assign([Vector2(a.position.x, lo), Vector2(a.position.x, hi)])
			return out
	lo = maxf(a.position.x, b.position.x)
	hi = minf(a.end.x, b.end.x)
	if hi - lo > MIN_DOOR:
		if is_equal_approx(a.end.y, b.position.y):
			out.assign([Vector2(lo, a.end.y), Vector2(hi, a.end.y)])
			return out
		if is_equal_approx(b.end.y, a.position.y):
			out.assign([Vector2(lo, a.position.y), Vector2(hi, a.position.y)])
			return out
	return out


func _room(room_name: String) -> Dictionary:
	for r: Dictionary in _level.rooms:
		if r["name"] == room_name:
			return r
	return {}


## Adds a marker when it lies in a revealed room (or in none, e.g. remains dropped in a pit).
func _add(out: Array[Dictionary], kind: String, at: Vector2) -> void:
	var room_name: String = _level.room_at(at).get("name", "")
	if room_name == "" or revealed.has(room_name):
		out.append({"kind": kind, "at": at, "room": room_name})
