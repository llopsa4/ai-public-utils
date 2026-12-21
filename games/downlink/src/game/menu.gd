extends Control

const Console := preload("res://art/ui/console.gd")
const Cursor := preload("res://src/input/cursor.gd")

@export_file("*.tscn") var primary_scene: String

@onready var title: Label = %Title
@onready var primary: Button = %Primary
@onready var quit_button: Button = %Quit


func _ready() -> void:
	Cursor.install(get_window())
	primary.pressed.connect(_on_primary)
	quit_button.pressed.connect(get_tree().quit)
	if visible:
		primary.grab_focus()


func show_result(headline: String) -> void:
	title.text = headline
	if headline == "Link lost":
		title.add_theme_color_override("font_color", Console.AMBER)
	else:
		title.remove_theme_color_override("font_color")
	show()
	primary.grab_focus()


## What the primary button does. The title replaces it.
func _on_primary() -> void:
	_open_scene()


func _open_scene() -> void:
	var tree := get_tree()
	var error := tree.change_scene_to_file(primary_scene)
	if error == OK:
		tree.paused = false
	else:
		push_error("Downlink could not open %s (error %d)." % [primary_scene, error])
