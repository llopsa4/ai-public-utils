extends Control

@export_file("*.tscn") var primary_scene: String

@onready var title: Label = %Title
@onready var primary: Button = %Primary
@onready var quit_button: Button = %Quit


func _ready() -> void:
	primary.pressed.connect(_open_scene)
	quit_button.pressed.connect(get_tree().quit)
	if visible:
		primary.grab_focus()


func show_result(headline: String) -> void:
	title.text = headline
	show()
	primary.grab_focus()


func _open_scene() -> void:
	var tree := get_tree()
	var error := tree.change_scene_to_file(primary_scene)
	if error == OK:
		tree.paused = false
	else:
		push_error("Downlink could not open %s (error %d)." % [primary_scene, error])
