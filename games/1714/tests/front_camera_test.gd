extends SceneTree
## P3: the greybox front builds from data and the isometric camera frames it within its limits.

var failures: PackedStringArray = []


func _initialize() -> void:
	var d := FrontMap.load_data()
	_check(not d.is_empty(), "front.json loads")
	var map := FrontMap.new()
	map.build(d)

	# Map pieces exist and have geometry.
	for n in ["Ground", "Sea", "City", "Glacis", "Ditch", "Rampart", "Parapet", "SantaClaraConvent"]:
		var holder := map.get_node_or_null(n)
		_check(holder != null and holder.get_child_count() > 0, "map has %s" % n)
		if holder != null:
			for mi in holder.get_children():
				_check((mi as MeshInstance3D).mesh.get_surface_count() == 1, "%s mesh has a surface" % n)

	# Wall order and the sourced 300 m curtain (HISTORY.md P1b).
	var sc := map.get_node_or_null("SantaClara") as Marker3D
	var pn := map.get_node_or_null("PortalNou") as Marker3D
	var ll := map.get_node_or_null("Llevant") as Marker3D
	_check(sc != null and pn != null and ll != null, "bastion markers exist")
	if sc and pn and ll:
		_check(ll.position.x < sc.position.x and sc.position.x < pn.position.x, "order Llevant, Santa Clara, Portal Nou")
		var gh: float = d.bastion_shape.gorge_half
		var curtain := (pn.position.x - gh) - (sc.position.x + gh)
		_check(is_equal_approx(curtain, 300.0), "Santa Clara–Portal Nou curtain is 300 m (got %s)" % curtain)

	# Rampart height matches data.
	var ramp := (map.get_node("Rampart").get_child(0) as MeshInstance3D).mesh.get_aabb()
	_check(is_equal_approx(ramp.size.y, float(d.wall.height)), "rampart height")
	_check(ramp.position.z < 0.0 and ramp.end.z >= float(d.bastion_shape.salient) - 0.01, "rampart spans the city side to the salients")

	# Camera.
	var cfg := IsoCamera.load_cfg()
	var cam := IsoCamera.new()
	cam.setup(cfg, map.ground_rect())
	_check(cam.projection == Camera3D.PROJECTION_ORTHOGONAL, "orthographic")

	# Every candidate angle frames both bastions of the attacked stretch at the start view,
	# looks down, and points its view at the focus.
	for i in (cfg.presets as Array).size():
		cam.apply_preset(i)
		var fwd := -cam.transform.basis.z
		_check(fwd.y < -0.3, "preset %d looks down" % i)
		var to_focus := Vector3(cam.focus.x, 0, cam.focus.y) - cam.transform.origin
		_check(to_focus.normalized().dot(fwd) > 0.999, "preset %d aims at the focus" % i)
		for m in [sc, pn]:
			var local: Vector3 = cam.transform.affine_inverse() * m.position
			var half_h := cam.size * 0.5
			var half_w := half_h * 16.0 / 9.0
			_check(absf(local.y) < half_h and absf(local.x) < half_w and local.z < -cam.near, "preset %d frames %s" % [i, m.name])
	cam.apply_preset(0)

	# Zoom limits.
	for k in 60:
		cam.zoom_steps(-1)
	_check(is_equal_approx(cam.size, float(cfg.min_size)), "zoom in stops at min_size")
	for k in 60:
		cam.zoom_steps(1)
	_check(is_equal_approx(cam.size, float(cfg.max_size)), "zoom out stops at max_size")

	# Pan limits: the focus never leaves the ground minus the margin.
	var inner := map.ground_rect().grow(-float(cfg.edge_margin))
	cam.pan_ground(Vector2(100000, 100000))
	_check(cam.focus.is_equal_approx(inner.end), "pan clamps at the far corner")
	cam.pan_ground(Vector2(-100000, -100000))
	_check(cam.focus.is_equal_approx(inner.position), "pan clamps at the near corner")

	# The view looks out toward the Besòs (+z); dragging grabs the ground.
	_check(cam.heading().y > 0.0, "camera looks out toward the Besòs")
	cam.focus = Vector2.ZERO
	cam.drag_pixels(Vector2(0, 100), 720)
	_check(cam.focus.normalized().dot(cam.heading()) > 0.999, "drag down pans forward, away from the city")
	cam.focus = Vector2.ZERO
	cam.drag_pixels(Vector2(100, 0), 720)
	_check(cam.focus.normalized().dot(-cam.right_dir()) > 0.999, "drag right pans to screen-left")

	cam.free()
	map.free()
	if failures.is_empty():
		print("front_camera_test: PASS")
		quit(0)
	else:
		for f in failures:
			printerr("FAIL: ", f)
		quit(1)


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
