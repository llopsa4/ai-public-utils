class_name Game
extends Node
## Puts the slice together (PLAN P10): the Campaign (clock, saves and the systems), the Scenario
## (start stores, decrees, win and loss) and the HUD. The world (map and camera) stays in
## main.tscn; this node adds the rules and the interface.

@export var autostart: bool = true

var campaign: Campaign
var scenario: Scenario
var hud: Hud
var marker: SelectionMarker


func _ready() -> void:
	campaign = Campaign.new()
	campaign.name = "Campaign"
	add_child(campaign)
	scenario = Scenario.new(campaign)
	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)
	marker = SelectionMarker.new()
	marker.name = "SelectionMarker"
	add_child(marker)
	hud.work_selected.connect(marker.show_work)
	hud.bind(campaign, scenario)   # announces the work selected at the start
	if autostart:
		scenario.start()
		hud.refresh()
	var art := get_node_or_null("../FrontArt") as FrontArt
	var map := get_node_or_null("../FrontMap") as FrontMap
	if art != null and map != null:
		art.setup(map, campaign)
		art.process_mode = Node.PROCESS_MODE_INHERIT
