class_name ModelDetail
extends RefCounted
## Which set of models is shown (P33, DESIGN §16). `path` takes a Standard model's path and returns
## the High GLB of the same file name under `high_dir` when the Video setting asks for High and that
## file exists; otherwise the Standard path. Only the look changes: hurtboxes, collision, timers and
## clip names are the same. A node showing a model joins `GROUP` once it is built and implements
## `reload_model()`, which `refresh` calls so a change shows at once.

const STANDARD := "standard"
const HIGH := "high"
const CHOICES: Array[String] = [STANDARD, HIGH]
const GROUP := &"model_detail"

## Where the High models live; tests point it elsewhere.
static var high_dir := "res://art/models/high"


static func path(standard: String) -> String:
	if Settings.model_detail() == HIGH:
		var high := high_dir.path_join(standard.get_file())
		if ResourceLoader.exists(high):
			return high
	return standard


static func refresh() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.call_group(GROUP, "reload_model")
