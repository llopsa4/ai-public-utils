extends Node2D
# Camp Fire work-cycle trial, Godot side (studio plan W06). Same villagers, routes and phases as the Phaser side:
# both read scenario.json. The atlas is read from ../../art/atlas (never written).
# Launch:  Godot --path tools/godot-trial -- [--zoom=1] [--n=20] [--speed=1] [--freeze=12] [--hud=1]
#   bench: ... -- --bench=30 --out=<file.json> [--vsync]   (30 s of frame times, vsync off unless --vsync)
#   shot:  ... -- --freeze=12 --shot=<file.png>            (one frame at a fixed game second, then quit)
#   strip: ... -- --strip=t0,t1,step,x,y,w,h --out=<dir>  (cropped frames for a GIF)
# Window size: --resolution 1920x1080 (the project stretch mode is "disabled": one art pixel = one screen pixel at zoom 1).

# The numbers the follow-up change edits (steps in REPORT.md).
const CHOP_FPS := 14.0
const DELIVER_PAUSE := 0.4

const FACINGS := ["s", "sw", "w", "nw", "n", "ne", "e", "se"]

var sc: Dictionary
var P: Dictionary
var size: int
var frames: Dictionary = {}
var routes: Array = []
var views: Array = []
var args: Dictionary = {}
var t0_us := 0
var fixed := -1.0
var hud: Label
var zoom := 1.0
# measuring
var bench_sec := 0.0
var bench_start := 0
var warm := 0
var frame_ms: Array = []
var proc_ms: Array = []
var out_path := ""

func wp(x: float, y: float) -> Vector2:
	return Vector2((x - y) * 32.0 + size * 32.0, (x + y) * 16.0 + 16.0)

func facing_from(d: Vector2) -> String:
	var deg := atan2(-d.x, d.y) * 180.0 / PI
	return FACINGS[((int(roundf(deg / 45.0)) % 8) + 8) % 8]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	sc = JSON.parse_string(FileAccess.get_file_as_string("res://scenario.json"))
	P = sc.params
	size = int(sc.map.size)
	zoom = float(args.get("zoom", 1.0))
	var count := int(args.get("n", 20))
	var speed := float(args.get("speed", 1.0))
	fixed = float(args.get("freeze", -1.0))
	bench_sec = float(args.get("bench", 0.0))
	out_path = str(args.get("out", ""))
	_speed = speed
	if not load_atlases():
		return
	build_ground()
	var store: Array = sc.map.store
	var cam := Camera2D.new()
	cam.position = wp(store[0], store[1])
	cam.zoom = Vector2(zoom, zoom)
	add_child(cam)
	var colors: Array = []
	for hex: String in sc.familyColors:
		colors.append(Color(hex))
	var crowd := Node2D.new()
	crowd.y_sort_enabled = true # depth: feet screen y, like the Phaser side
	add_child(crowd)
	for i in range(count):
		var v: Dictionary = sc.villagers[i]
		var s: Array = v.store
		var f: Array = v.forest
		var ws := wp(s[0], s[1])
		var wf := wp(f[0], f[1])
		var r := {"id": v.id, "key": v.model, "phase": v.phase, "s": s, "f": f,
			"dist": Vector2(f[0] - s[0], f[1] - s[1]).length(), "out": facing_from(wf - ws), "back": facing_from(ws - wf)}
		routes.append(r)
		var holder := Node2D.new()
		var base := make_sprite()
		var cloth := make_sprite()
		cloth.modulate = colors[int(v.family)]
		holder.add_child(base)
		holder.add_child(cloth)
		crowd.add_child(holder)
		views.append({"r": r, "holder": holder, "base": base, "cloth": cloth, "frame": ""})
	if args.has("hud"):
		hud = Label.new()
		hud.position = Vector2(8, 8)
		hud.add_theme_font_size_override("font_size", 16)
		var layer := CanvasLayer.new()
		layer.add_child(hud)
		add_child(layer)
	t0_us = Time.get_ticks_usec()
	if bench_sec > 0.0 and not args.has("vsync"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
	update_views(game_time())
	if args.has("shot") or args.has("strip"):
		run_capture()
	print("ready ", Engine.get_version_info().string, " viewport ", get_viewport().get_visible_rect().size, " window ", get_window().size)

var _speed := 1.0

func game_time() -> float:
	if fixed >= 0.0:
		return fixed
	return float(Time.get_ticks_usec() - t0_us) / 1e6 * _speed

func make_sprite() -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	s.offset = Vector2(-96, -128) # the 192x160 cell, anchor (0.5, 0.8)
	s.scale = Vector2(sc.map.artScale, sc.map.artScale)
	return s

func load_atlases() -> bool:
	var root := ProjectSettings.globalize_path("res://").path_join("../../art/atlas").simplify_path()
	for group in ["man", "woman"]:
		var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(root.path_join(group + ".json")))
		if not manifest is Dictionary:
			push_error("Missing atlas " + group)
			return false
		for sheet in manifest.textures:
			var image := Image.load_from_file(root.path_join(sheet.image))
			if image == null:
				push_error("Missing atlas page " + sheet.image)
				return false
			var texture := ImageTexture.create_from_image(image)
			for frame in sheet.frames:
				var source: Dictionary = frame.frame
				var trim: Dictionary = frame.spriteSourceSize
				var region := AtlasTexture.new()
				region.atlas = texture
				region.region = Rect2(source.x, source.y, source.w, source.h)
				region.margin = Rect2(trim.x, trim.y, frame.sourceSize.w - source.w, frame.sourceSize.h - source.h)
				frames[frame.filename] = region
	return true

## The ground is drawn once into a viewport texture (a static layer, like the Phaser side's canvas texture).
func build_ground() -> void:
	var w := size * 64
	var h := size * 32 + 32
	var vp := SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var painter := GroundPainter.new()
	painter.scenario = sc
	painter.size = size
	vp.add_child(painter)
	add_child(vp)
	var sprite := Sprite2D.new()
	sprite.centered = false
	sprite.texture = vp.get_texture()
	sprite.z_index = -100
	add_child(sprite)

func pose_at(r: Dictionary, t: float) -> Dictionary:
	var leg: float = r.dist / P.speed
	var cycle: float = 2.0 * leg + P.chopSec + P.deliverBeat + DELIVER_PAUSE
	var tl := fposmod(t + r.phase, cycle)
	var s: Array = r.s
	var f: Array = r.f
	if tl < leg:
		var k := tl / leg
		return {"x": s[0] + (f[0] - s[0]) * k, "y": s[1] + (f[1] - s[1]) * k, "anim": "walk", "n": int(tl * P.walkFps) % int(P.walkFrames), "facing": r.out}
	if tl < leg + P.chopSec:
		return {"x": f[0], "y": f[1], "anim": "chop", "n": int((tl - leg) * CHOP_FPS) % int(P.chopFrames), "facing": r.out}
	var b: float = tl - leg - P.chopSec
	if b < leg:
		var k2 := 1.0 - b / leg
		return {"x": s[0] + (f[0] - s[0]) * k2, "y": s[1] + (f[1] - s[1]) * k2, "anim": "carry_walk", "n": int(b * P.carryFps) % int(P.carryFrames), "facing": r.back}
	return {"x": s[0], "y": s[1], "anim": "idle", "n": int((b - leg) * P.idleFps) % int(P.idleFrames), "facing": r.back}

func frame_name(key: String, layer: String, p: Dictionary) -> String:
	return "%s/%s/%s/%s/%02d" % [key, layer, p.anim, p.facing, p.n]

func update_views(t: float) -> void:
	for v in views:
		var p := pose_at(v.r, t)
		v.holder.position = wp(p.x, p.y)
		var fb := frame_name(v.r.key, "base", p)
		if fb != v.frame:
			v.frame = fb
			v.base.texture = frames[fb]
			v.cloth.texture = frames[frame_name(v.r.key, "cloth", p)]
	if hud:
		hud.text = "Godot %s | %s | zoom %s | n %d | t %.1f s" % [Engine.get_version_info().string, get_window().size, zoom, views.size(), t]

func _process(delta: float) -> void:
	var a := Time.get_ticks_usec()
	update_views(game_time())
	if bench_sec > 0.0:
		var now := Time.get_ticks_usec()
		warm += 1
		if warm <= 60: # warm-up frames, as on the Phaser side
			return
		if bench_start == 0:
			bench_start = now
			return
		proc_ms.append(float(now - a) / 1000.0)
		frame_ms.append(delta * 1000.0)
		if float(now - bench_start) / 1e6 >= bench_sec:
			var f := FileAccess.open(out_path, FileAccess.WRITE)
			f.store_string(JSON.stringify({"frames": frame_ms, "upd": proc_ms, "version": Engine.get_version_info().string,
				"w": get_window().size.x, "h": get_window().size.y, "zoom": zoom, "n": views.size(),
				"renderer": ProjectSettings.get_setting("rendering/renderer/rendering_method"),
				"adapter": RenderingServer.get_video_adapter_name()}))
			f.close()
			get_tree().quit()

func grab(path: String, rect: Rect2i) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if rect.size != Vector2i.ZERO:
		img = img.get_region(rect)
	img.save_png(path)

func run_capture() -> void:
	# let the ground viewport render once and the first frames settle
	for i in range(4):
		await get_tree().process_frame
	if args.has("shot"):
		await grab(str(args.shot), Rect2i())
		print("saved ", args.shot, " ", get_viewport().get_texture().get_image().get_size())
	else:
		var p: PackedStringArray = str(args.strip).split(",")
		var rect := Rect2i(int(p[3]), int(p[4]), int(p[5]), int(p[6]))
		DirAccess.make_dir_recursive_absolute(out_path)
		var i := 0
		var t := float(p[0])
		while t <= float(p[1]) + 1e-9:
			fixed = t
			update_views(t)
			await grab("%s/%04d.png" % [out_path, i], rect)
			i += 1
			t += float(p[2])
	get_tree().quit()

class GroundPainter extends Node2D:
	var scenario: Dictionary
	var size: int
	func wp(x: float, y: float) -> Vector2:
		return Vector2((x - y) * 32.0 + size * 32.0, (x + y) * 16.0 + 16.0)
	func diamond(x: float, y: float, fill: Color, line: Color) -> void:
		var c := wp(x, y)
		var pts := PackedVector2Array([c + Vector2(0, -16), c + Vector2(32, 0), c + Vector2(0, 16), c + Vector2(-32, 0)])
		draw_colored_polygon(pts, fill)
		line.a = 0.16
		pts.append(pts[0])
		draw_polyline(pts, line, 1.0)
	func _draw() -> void:
		draw_rect(Rect2(0, 0, size * 64, size * 32 + 32), Color("#212a1f"))
		for x in range(size):
			for y in range(size):
				diamond(x, y, Color("#495e37"), Color("#1f2a1b"))
		for t: Array in scenario.map.forest:
			diamond(t[0], t[1], Color("#2e4a2c"), Color("#14200f"))
		var st: Array = scenario.map.store
		var half: float = scenario.map.storeHalf
		var x: float = st[0] - half + 0.5
		while x < st[0] + half:
			var y: float = st[1] - half + 0.5
			while y < st[1] + half:
				diamond(x, y, Color("#846143"), Color("#4b3623"))
				y += 1.0
			x += 1.0
