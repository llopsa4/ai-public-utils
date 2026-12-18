extends SceneTree
## P33: the Standard / High model detail setting. With no High files everything still loads from
## Standard; with stand-in High files the knight, enemies and castle kit pick them, both on a fresh
## load and when the setting changes mid-game. The stand-ins live only in the resource cache under a
## folder that does not exist, so real High models never change what this checks.

const PATH := "user://test_model_detail.json"
const HIGH_DIR := "res://art/models/test_high"
const KNIGHT := "res://art/models/knight.glb"
const KIT := "res://art/models/level/outskirts_kit.glb"
const KINDS: Array[String] = ["hollow_soldier", "shield_sentinel", "carrion_bat", "gate_warden"]

var failures: PackedStringArray = []
var _stand_ins: Array[PackedScene] = []
var _levels_checked := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Settings.settings_path = PATH
	Controls.settings_path = PATH
	_clean()
	Settings.forget()
	ModelDetail.high_dir = HIGH_DIR
	await _without_high_files()
	_add_stand_ins()
	await _swapping()
	await _fresh_load()
	_check(_levels_checked == 5, "all five level checks ran to the end (%d did)" % _levels_checked)
	_clean()
	Settings.forget()
	Controls.forget()
	Settings.settings_path = "user://settings.json"
	Controls.settings_path = "user://settings.json"
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Model detail tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)


func _clean() -> void:
	for suffix: String in ["", ".tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


func _standards() -> Array[String]:
	var out: Array[String] = [KNIGHT, KIT]
	for kind in KINDS:
		out.append(EnemyView.path_for(kind))
	return out


func _add_stand_ins() -> void:
	for standard in _standards():
		var scene := (load(standard) as PackedScene).duplicate() as PackedScene
		scene.take_over_path(HIGH_DIR.path_join(standard.get_file()))
		_stand_ins.append(scene)


func _level() -> Node:
	var level: Node = (load("res://src/level/outskirts.tscn") as PackedScene).instantiate()
	root.add_child(level)
	return level


func _drop(level: Node) -> void:
	level.queue_free()
	await process_frame


func _enemy_views() -> Array[EnemyView]:
	var out: Array[EnemyView] = []
	for node in get_nodes_in_group(ModelDetail.GROUP):
		if node is EnemyView:
			out.append(node)
	return out


## Every model on show comes from the set `high` names, and the node really holds that file.
func _check_level(level: Node, high: bool, when: String) -> void:
	var knight: Node = level.hero.get_node("Visual")
	var want := HIGH_DIR.path_join("knight.glb") if high else KNIGHT
	_check(knight.model_path == want and knight._model.scene_file_path == want,
		"%s: the knight shows %s (got %s)" % [when, want, knight._model.scene_file_path])
	want = HIGH_DIR.path_join("outskirts_kit.glb") if high else KIT
	var room := level.room as Outskirts
	_check(room.model_path == want, "%s: the castle kit is %s (got %s)" % [when, want, room.model_path])
	var views := _enemy_views()
	_check(views.size() >= KINDS.size(), "%s: the level has enemy views" % when)
	for view in views:
		var file := view.model.scene_file_path
		_check(file == view.model_path and file.begins_with(HIGH_DIR) == high,
			"%s: an enemy shows the %s set (got %s)" % [when, "High" if high else "Standard", file])
	_levels_checked += 1


func _without_high_files() -> void:
	Settings.set_value("video", "model_detail", "high")
	for standard in _standards():
		_check(ModelDetail.path(standard) == standard, "no High file: %s stays Standard" % standard.get_file())
	var level := _level()
	await physics_frame
	_check_level(level, false, "High with no High files")
	_check(level.room.get_node("CastleArt").get_child_count() > 0, "High with no High files: the castle is built")
	await _drop(level)


func _swapping() -> void:
	Settings.set_value("video", "model_detail", "standard")
	for standard in _standards():
		_check(ModelDetail.path(standard) == standard, "Standard ignores the High %s" % standard.get_file())
	var level := _level()
	await physics_frame
	_check_level(level, false, "Standard")
	var pieces: int = level.room.get_node("CastleArt").get_child_count()
	var view := _enemy_views()[0]
	view.pose(&"walk", 1, 0.0, false, 0.5)
	view.tint(Color(1, 0.5, 0, 0.5))
	var basis := view.model.basis
	var clip := view.clip
	var at := view.progress()
	paused = true
	Settings.set_value("video", "model_detail", "high")
	_check_level(level, true, "switched to High while paused")
	_check(view.clip == clip and is_equal_approx(view.progress(), at) and is_equal_approx(at, 0.5), "the pose survives the swap (%s %.2f, was %s %.2f)" % [view.clip, view.progress(), clip, at])
	_check(view.model.basis.is_equal_approx(basis), "the facing survives the swap")
	var overlaid := true
	for mesh: MeshInstance3D in view.model.find_children("*", "MeshInstance3D", true, false):
		overlaid = overlaid and mesh.material_overlay != null and (mesh.layers & EnemyView.RIM_LAYER) != 0
	_check(overlaid, "the tint and rim layer survive the swap")
	_check(level.room.get_node("CastleArt").get_child_count() == pieces, "the swapped castle has the same pieces")
	Settings.reset("video")
	_check_level(level, false, "reset to defaults")
	paused = false
	await _drop(level)


func _fresh_load() -> void:
	Settings.set_value("video", "model_detail", "high")
	Settings.forget()
	var level := _level()
	await physics_frame
	_check(Settings.model_detail() == "high", "High survives a restart")
	_check_level(level, true, "loaded with High saved")
	await _drop(level)
