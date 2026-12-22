extends RefCounted

const DATA_PATH := "res://data/rewards.json"
const REINFORCEMENT := "reinforcement"

var pool: Array[String] = []
var offers: Array[String] = []
var reserve := ""
var _pieces: Dictionary
var _milestone_wave: int


func _init(waves_survived: int) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	_pieces = data["pieces"]
	pool.assign(data["base_pool"])
	_milestone_wave = int(data["milestone"]["waves_survived"])
	if waves_survived >= _milestone_wave:
		pool.append(data["milestone"]["reward"])


func roll(rng: RandomNumberGenerator) -> void:
	var choices := pool.duplicate()
	offers.clear()
	for i in 2:
		var index := rng.randi_range(0, choices.size() - 1)
		offers.append(choices.pop_at(index))


func claim(id: String) -> bool:
	if id not in offers:
		return false
	reserve = id
	offers.clear()
	return true


func piece_name(id: String) -> String:
	return _pieces[id]["name"]


func description(id: String) -> String:
	return _pieces[id]["description"]


func charges(id: String) -> int:
	return int(_pieces[id]["charges"])
