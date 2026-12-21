extends "res://src/game/menu.gd"
## The end of a run (D40, DESIGN §19): LINK LOST or CANYONS CLEAR over the final mission view, a run report
## (rooms cleared, enemies destroyed and Salvage recovered this run) and one button, Return to base.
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
	return "Rooms cleared  %d\nEnemies destroyed  %d\nSalvage recovered  %d" % [
		_run.run_rooms, _run.run_kills, _run.run_salvage]
