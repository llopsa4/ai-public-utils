extends Node3D

@onready var leader: Node3D = $Leader
@onready var hover_height := leader.position.y

var _hover_phase := 0.0


func _ready() -> void:
	for part: MeshInstance3D in $Wreck.find_children("*", "MeshInstance3D", true, false):
		for surface in range(part.mesh.get_surface_count()):
			var source := part.get_active_material(surface) as BaseMaterial3D
			if source == null:
				continue
			var scorched := source.duplicate() as BaseMaterial3D
			scorched.albedo_color *= Color(0.48, 0.40, 0.34)
			scorched.emission_enabled = false
			scorched.roughness = 0.92
			part.set_surface_override_material(surface, scorched)


func _process(delta: float) -> void:
	_hover_phase = fposmod(_hover_phase + delta * 1.85, TAU)
	leader.position.y = hover_height + sin(_hover_phase) * 0.13
	leader.rotation.z = cos(_hover_phase) * 0.045
