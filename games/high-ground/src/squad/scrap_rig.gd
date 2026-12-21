extends Node3D
## Rigid preview geometry. The Robot supplies movement, yaw and perch state.

enum Kind { TRIKE, INTERCEPTOR }

var _visual: Node3D
var _kind: Kind
var _wheels: Array[Node3D] = []
var _nozzles: Array[Node3D] = []
var _plumes: Array[Node3D] = []
var _time := 0.0
var _steel := _metal(Color("#78817e"))
var _iron := _metal(Color("#3a4143"))
var _rust := _metal(Color("#9e4f32"))
var _bone := _metal(Color("#ddc5a0"))
var _tire := _metal(Color("#242829"), 0.0)
var _turquoise := _metal(Color("#498883"))
var _glass := _metal(Color("#233b46"))
var _warm_fire := _metal(Color("#ffc36b"), 0.0, true)
var _cool_fire := _metal(Color("#9ceafa"), 0.0, true)


func build(visual: Node3D, kind: Kind) -> void:
	_visual = visual
	_kind = kind
	if kind == Kind.TRIKE:
		_build_trike()
		rotation.y = visual.rotation.y
		for plume in _plumes:
			plume.hide()
	else:
		_build_interceptor()


func animate(delta: float, velocity: Vector3, dashing: bool, transitioning: bool, posted: bool) -> void:
	_time += delta
	var flat_velocity := Vector3(velocity.x, 0, velocity.z)
	var speed := flat_velocity.length()
	var boosting := dashing or transitioning
	var settle := minf(delta * 12.0, 1.0)
	if _kind == Kind.TRIKE:
		rotation.y = _visual.rotation.y
		rotation.x = lerpf(rotation.x, 0.22, settle) if transitioning else 0.0
	else:
		var sideways := flat_velocity.dot(_visual.global_basis.x)
		var lean := clampf(sideways / 7.0, -0.5, 0.5)
		rotation.z = lerpf(rotation.z, -lean * 0.75, settle)
		rotation.x = lerpf(rotation.x, 0.22 if transitioning else 0.0, settle)

	for wheel in _wheels:
		wheel.rotation.x = fposmod(wheel.rotation.x - speed * delta / 0.29, TAU)
	for nozzle in _nozzles:
		nozzle.rotation.x = lerpf(nozzle.rotation.x, 1.12 if transitioning else 0.22, settle)

	var plume_length := 0.38
	if posted:
		plume_length *= 0.4
	elif boosting:
		plume_length = 1.23
	elif speed > 0.1:
		plume_length += 0.22
	for index in _plumes.size():
		var plume := _plumes[index]
		if _kind == Kind.TRIKE:
			plume.visible = boosting
		var flicker := 1.0 + 0.12 * sin(_time * 44.0 + index * 2.4)
		plume.scale.z = lerpf(plume.scale.z, plume_length * flicker, settle)


func _build_trike() -> void:
	# Rear axle, exposed frame rails and a narrow steering head.
	_box(self, Vector3(0, 0.43, 0.51), Vector3(1.25, 0.16, 0.2), _iron)
	for side in [-1, 1]:
		var x := float(side)
		_box(self, Vector3(x * 0.21, 0.44, 0.03), Vector3(0.10, 0.10, 1.45), _steel)
		_wheel(Vector3(x * 0.62, 0.34, 0.54), 0.34, 0.32)
		var mudguard := _box(self, Vector3(x * 0.62, 0.71, 0.53), Vector3(0.36, 0.09, 0.62), _rust)
		mudguard.rotation.z = x * 0.15
		_box(mudguard, Vector3(0, 0.049, 0.11), Vector3(0.35, 0.017, 0.065), _iron)
		_rivets(mudguard, 0.13, 0.054, 0.11)
		_box(self, Vector3(x * 0.16, 0.55, -0.84), Vector3(0.09, 0.57, 0.09), _steel).rotation.x = -0.32
	_wheel(Vector3(0, 0.30, -0.93), 0.30, 0.22)

	_box(self, Vector3(0, 0.65, -0.04), Vector3(0.68, 0.36, 0.91), _rust)
	_box(self, Vector3(0, 0.81, -0.43), Vector3(0.49, 0.18, 0.55), _bone).rotation.x = -0.24
	_box(self, Vector3(0, 0.92, 0.03), Vector3(0.48, 0.22, 0.39), _iron)
	_box(self, Vector3(0, 0.99, -0.184), Vector3(0.38, 0.085, 0.035), _glass)
	var cab_plate := _box(self, Vector3(-0.02, 1.065, 0.04), Vector3(0.58, 0.075, 0.37), _bone)
	cab_plate.rotation.y = -0.09
	_box(cab_plate, Vector3(0.19, 0.042, 0.02), Vector3(0.105, 0.014, 0.24), _rust).rotation.y = 0.20
	_rivets(cab_plate, 0.24, 0.043, -0.13)
	_box(self, Vector3(0, 0.69, -1.02), Vector3(0.25, 0.12, 0.07), _warm_fire)
	_box(self, Vector3(0.30, 0.79, 0.35), Vector3(0.16, 0.29, 0.43), _steel)
	for index in range(3):
		_box(self, Vector3(0.38, 0.73 + index * 0.066, 0.33), Vector3(0.03, 0.024, 0.27), _iron)

	for side in [-1, 1]:
		var mount := _pivot(Vector3(float(side) * 0.29, 0.79, 0.58))
		mount.rotation.x = 0.20
		_tube(mount, Vector3.ZERO, 0.15, 0.48, _iron, Vector3.RIGHT, PI / 2.0)
		_tube(mount, Vector3(0, 0, 0.22), 0.16, 0.11, _steel, Vector3.RIGHT, PI / 2.0)
		_exhaust(mount, 0.29, 0.105, _warm_fire)


func _build_interceptor() -> void:
	var hull := _box(self, Vector3(0, 0.68, -0.26), Vector3(0.64, 0.25, 1.35), _turquoise)
	hull.rotation.x = 0.08
	_box(self, Vector3(0, 0.75, -0.83), Vector3(0.40, 0.16, 0.45), _bone).rotation.x = -0.22
	_box(self, Vector3(0, 0.88, -0.47), Vector3(0.36, 0.20, 0.43), _glass).rotation.x = -0.19
	_box(self, Vector3(0, 0.70, -1.052), Vector3(0.22, 0.075, 0.04), _cool_fire)
	_box(self, Vector3(-0.19, 0.95, -0.10), Vector3(0.10, 0.065, 0.40), _steel)
	_box(self, Vector3(0, 0.62, -0.05), Vector3(1.67, 0.09, 0.32), _iron)

	for side in [-1, 1]:
		var x := float(side)
		var spar := _box(self, Vector3(x * 0.61, 0.69, -0.035), Vector3(0.60, 0.105, 0.36), _turquoise)
		spar.rotation.y = -x * 0.40
		var engine := _pivot(Vector3(x * 0.78, 0.67, 0.17))
		engine.rotation.x = 0.22
		_nozzles.append(engine)
		_tube(engine, Vector3(0, 0, 0.14), 0.25, 1.01, _iron, Vector3.RIGHT, PI / 2.0)
		_tube(engine, Vector3(0, 0, -0.28), 0.27, 0.11, _steel, Vector3.RIGHT, PI / 2.0)
		_tube(engine, Vector3(0, 0, -0.344), 0.184, 0.033, _glass, Vector3.RIGHT, PI / 2.0)
		for angle in [0.0, PI / 3.0, 2.0 * PI / 3.0]:
			_box(engine, Vector3(0, 0, -0.365), Vector3(0.29, 0.028, 0.025), _steel).rotation.z = angle
		_tube(engine, Vector3(0, 0, -0.38), 0.053, 0.04, _rust, Vector3.RIGHT, PI / 2.0)
		_tube(engine, Vector3(0, 0, 0.58), 0.22, 0.14, _steel, Vector3.RIGHT, PI / 2.0)
		var armor := _box(engine, Vector3(0, 0.203, 0.17), Vector3(0.37, 0.13, 0.69),
			_bone if side < 0 else _rust)
		armor.rotation.z = x * 0.13
		_box(armor, Vector3(0, 0.067, -0.12), Vector3(0.34, 0.022, 0.075), _iron).rotation.y = x * 0.23
		_rivets(armor, 0.13, 0.083, -0.13)
		var fin := _box(engine, Vector3(x * 0.13, 0.28, 0.38), Vector3(0.075, 0.31, 0.56), _turquoise)
		fin.rotation.z = -x * 0.27
		_box(engine, Vector3(x * 0.12, 0.43, 0.39), Vector3(0.08, 0.05, 0.25), _bone)
		_exhaust(engine, 0.67, 0.16, _cool_fire)


func _wheel(center: Vector3, radius: float, width: float) -> void:
	var wheel := _pivot(center)
	_wheels.append(wheel)
	_tube(wheel, Vector3.ZERO, radius, width, _tire, Vector3.BACK, PI / 2.0)
	for side in [-1, 1]:
		var x := float(side) * width / 2.0
		_tube(wheel, Vector3(x, 0, 0), radius * 0.55, 0.052, _steel, Vector3.BACK, PI / 2.0)
		_tube(wheel, Vector3(x * 1.11, 0, 0), radius * 0.23, 0.07, _rust, Vector3.BACK, PI / 2.0)
	for index in range(8):
		var turn := float(index) * TAU / 8.0
		var offset := Vector3.UP.rotated(Vector3.RIGHT, turn) * radius
		_box(wheel, offset, Vector3(width * 0.89, 0.028, 0.12), _iron).rotation.x = turn


func _rivets(parent: Node3D, spread: float, top: float, depth: float) -> void:
	for side in [-1, 1]:
		_box(parent, Vector3(float(side) * spread, top, depth), Vector3(0.031, 0.021, 0.03), _steel)


func _exhaust(parent: Node3D, rear: float, radius: float, material: StandardMaterial3D) -> void:
	var plume := Node3D.new()
	parent.add_child(plume)
	plume.position.z = rear
	plume.scale.z = 0.24
	plume.visible = _kind != Kind.TRIKE
	_plumes.append(plume)
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = 0
	mesh.height = 0.62
	mesh.radial_segments = 8
	mesh.rings = 0
	var flame := _part(plume, mesh, Vector3(0, 0, 0.28), material)
	flame.rotation.x = -PI / 2.0
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _pivot(center: Vector3) -> Node3D:
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.position = center
	return pivot


func _box(parent: Node3D, center: Vector3, size: Vector3, material: StandardMaterial3D) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _part(parent, mesh, center, material)


func _tube(parent: Node3D, center: Vector3, radius: float, length: float, material: StandardMaterial3D,
		axis: Vector3, angle: float) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 12
	mesh.rings = 0
	var part := _part(parent, mesh, center, material)
	part.rotate(axis, angle)
	return part


func _part(parent: Node3D, mesh: PrimitiveMesh, center: Vector3, material: StandardMaterial3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	mesh.material = material
	part.mesh = mesh
	parent.add_child(part)
	part.position = center
	return part


static func _metal(color: Color, metallic := 0.23, unshaded := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = 0.82
	if unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material
