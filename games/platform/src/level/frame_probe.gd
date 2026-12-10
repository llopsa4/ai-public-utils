class_name FrameProbe
extends Node
## Frame-time measurement for the slice (TESTING.md, Performance). Started by running the game with
## `-- --measure`: vsync and the frame cap are switched off, the hero is kept at full health and taken
## through every room in turn (the enemies keep acting), and frame times are recorded. The summary
## goes to stdout and to user://frame_times.txt, then the game quits.

const WARMUP := 2.0
const PER_ROOM := 4.0
const ARG := "--measure"

var _level: Outskirts
var _hero: Player
var _stops: Array[Vector3] = []
var _times: PackedFloat64Array = []
var _clock := 0.0
var _stop := -1
var _last_usec := 0


static func requested() -> bool:
	return OS.get_cmdline_user_args().has(ARG)


func setup(level: Outskirts, hero: Player) -> void:
	_level = level
	_hero = hero
	for r: Dictionary in level.rooms:
		var rect: Rect2 = r["rect"]
		_stops.append(Vector3(rect.get_center().x, rect.position.y + 3.0, 0.0))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _last_usec > 0 and _stop >= 0:
		_times.append((now - _last_usec) / 1000.0)
	_last_usec = now
	if _hero.health.points < _hero.health.max_points:
		_hero.restore()
	_clock += delta
	var want := -1 if _clock < WARMUP else int((_clock - WARMUP) / PER_ROOM)
	if want == _stop:
		return
	_stop = want
	if _stop >= _stops.size():
		_finish()
		return
	if _stop >= 0:
		_hero.respawn(_stops[_stop])


func _finish() -> void:
	var sorted := _times.duplicate()
	sorted.sort()
	var total := 0.0
	for t in sorted:
		total += t
	var n := sorted.size()
	var size := get_viewport().get_visible_rect().size
	var lines := PackedStringArray([
		"Frame times, castle outskirts, %dx%d, %s" % [size.x, size.y, RenderingServer.get_video_adapter_name()],
		"frames %d  avg %.2f ms  p95 %.2f ms  p99 %.2f ms  max %.2f ms  (avg %.0f fps)" % [
			n, total / n, sorted[int(n * 0.95)], sorted[int(n * 0.99)], sorted[n - 1], 1000.0 * n / total],
	])
	var text := "\n".join(lines)
	print(text)
	var f := FileAccess.open("user://frame_times.txt", FileAccess.WRITE)
	if f != null:
		f.store_string(text + "\n")
	get_tree().quit()
