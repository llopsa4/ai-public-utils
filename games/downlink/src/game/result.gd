extends "res://src/game/menu.gd"
## The end of a run (D40, DESIGN §19): LINK LOST or CANYONS CLEAR over the final mission view, a run report
## with this run's tally, the Salvage balance, and the next Fabricator cost.
## Salvage is kept on both endings.

@onready var report: Label = %Report
@onready var _run: Node = get_node("/root/RunState")


func _ready() -> void:
	super()
	# The report has one button. Quitting to the title is the pause menu's (D41).
	quit_button.hide()


func show_result(headline: String) -> void:
	report.text = report_text()
	super(headline)


## The report's lines for the run that just ended.
func report_text() -> String:
	return "Rooms cleared  %d\nEnemies destroyed  %d\nSalvage recovered  %d\n\nSalvage balance  %d\n%s" % [
		_run.run_rooms, _run.run_kills, _run.run_salvage, _run.salvage, _fabricator_summary()]


func _fabricator_summary() -> String:
	var cheapest := -1
	for id: String in _run.fabricator_tracks():
		var cost: int = _run.fabricator_cost(id)
		if cost >= 0 and (cheapest < 0 or cost < cheapest):
			cheapest = cost
	if cheapest < 0:
		return "Fabricator fully upgraded"
	var shortfall: int = cheapest - _run.salvage
	if shortfall > 0:
		return "Fabricator upgrade from %d\nNeed %d more Salvage" % [cheapest, shortfall]
	return "Fabricator upgrade available from %d" % cheapest
