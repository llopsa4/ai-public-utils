extends Node3D
## An explosive charge (DESIGN §12). Once armed it blows after its fuse: a loud noise, and
## every guard within the blast radius dies, counted in the kill record. The sabotage objective
## (S11) finds planted charges through the charges group.

signal exploded(charge: Node, at: Vector3)

var fuse_left: float = 0.0
var blast_radius: float = 4.0
var noise: float = 45.0
var armed: bool = false

var _director: Node
var _flash: MeshInstance3D
var _flash_age: float = -1.0


func _enter_tree() -> void:
	add_to_group("charges")


func arm(fuse: float, radius: float, noise_radius: float, director: Node) -> void:
	fuse_left = fuse
	blast_radius = radius
	noise = noise_radius
	_director = director
	armed = true
	var box := BoxMesh.new()
	box.size = Vector3(0.3, 0.16, 0.2)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	material.albedo_color = Color(0.3, 0.32, 0.22)
	box.material = material
	var block := MeshInstance3D.new()
	block.mesh = box
	block.position.y = 0.08
	add_child(block)


func _physics_process(delta: float) -> void:
	if _flash_age >= 0.0:
		_flash_age += delta
		_flash.scale = Vector3.ONE * (1.0 + _flash_age * 6.0)
		(_flash.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.a = maxf(0.0, 0.8 - _flash_age * 2.0)
		if _flash_age > 0.4:
			queue_free()
		return
	if not armed:
		return
	fuse_left -= delta
	if fuse_left <= 0.0:
		detonate()


func detonate() -> void:
	if not armed:
		return
	armed = false
	var at := global_position
	for guard: Node in get_tree().get_nodes_in_group("guards"):
		var offset := (guard as Node3D).global_position - at
		if offset.length() <= blast_radius:
			guard.call("kill")
	if _director != null and is_instance_valid(_director):
		_director.call("make_noise", at, noise)
	exploded.emit(self, at)
	_show_flash()


func _show_flash() -> void:
	for child in get_children():
		child.queue_free()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 0.6, 0.2, 0.8)
	var sphere := SphereMesh.new()
	sphere.radius = blast_radius * 0.2
	sphere.height = blast_radius * 0.4
	sphere.radial_segments = 12
	sphere.rings = 6
	sphere.material = material
	_flash = MeshInstance3D.new()
	_flash.mesh = sphere
	_flash.position.y = 0.5
	add_child(_flash)
	_flash_age = 0.0
