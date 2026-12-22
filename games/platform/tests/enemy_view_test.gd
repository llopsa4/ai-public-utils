extends SceneTree
## P26: each enemy shows its approved P25 model, every state plays its clip, telegraphs stay visible
## (orange overlay), hits flash and flinch, the rim light reaches only enemy meshes, defeat leaves a
## sinking corpse, and the hurtboxes are the data sizes.

const DT := 1.0 / 60.0

var failures: PackedStringArray = []
var stage: Node3D


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	stage = Node3D.new()
	root.add_child(stage)
	await process_frame
	_models_and_light()
	_soldier_clips()
	_rifleman_clips()
	_bat_clips()
	_sentinel_clips()
	_warden_clips()
	_gunner_clips()
	_hits_and_flinch()
	await _corpse()
	stage.free()
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Enemy view tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


func _place(e: Enemy) -> Enemy:
	stage.add_child(e)
	return e


## Puts the enemy in `state` with `time_left` on its timer and draws one frame of its look.
func _show(e: Enemy, state: int, time_left: float) -> StringName:
	e.set("state", state)
	e.set("_time", time_left)
	e._update_look(DT)
	return e.view.clip


func _models_and_light() -> void:
	for e: Enemy in [HollowSoldier.new(), CarrionBat.new(), ShieldSentinel.new(), GateWarden.new()]:
		_place(e)
		_check(e.view != null and e.view.model != null, "%s has a model view" % e.kind)
		_check(EnemyView.has_model(e.kind), "%s model file exists" % e.kind)
		var meshes := e.view.model.find_children("*", "MeshInstance3D", true, false)
		var lit := meshes.size() > 0
		for mesh: MeshInstance3D in meshes:
			lit = lit and (mesh.layers & EnemyView.RIM_LAYER) != 0
		_check(lit, "%s meshes are on the rim layer" % e.kind)
		var lights := e.view.find_children("*", "OmniLight3D", false, false)
		var masked := lights.size() == 2
		for light: OmniLight3D in lights:
			masked = masked and light.light_cull_mask == EnemyView.RIM_LAYER
		_check(masked, "%s has two rim lights limited to the enemy layer" % e.kind)
		var shape := e.find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D
		var box := (shape.shape as BoxShape3D).size
		var size: Array = Enemy.load_type(e.kind)["size"]
		_check(is_equal_approx(box.x, size[0]) and is_equal_approx(box.y, size[1]), "%s hurtbox is the data size" % e.kind)
		var floor_y := 0.0 if e.data.get("flies", false) else -e.size.y * 0.5
		_check(is_equal_approx(e.view.position.y, floor_y), "%s model sits on its feet (or centred for a flyer)" % e.kind)
		e.free()


func _soldier_clips() -> void:
	var s := _place(HollowSoldier.new()) as HollowSoldier
	_check(_show(s, HollowSoldier.State.PATROL, 0.0) == &"idle", "standing soldier idles")
	s.velocity.x = 1.2
	_check(_show(s, HollowSoldier.State.PATROL, 0.0) == &"move", "walking soldier plays move")
	s.velocity.x = 0.0
	var windup: float = s.data["windup"]
	_check(_show(s, HollowSoldier.State.WINDUP, windup) == &"telegraph", "soldier windup plays telegraph")
	_check(s.view.progress() < 0.05, "telegraph starts at the windup's start")
	_check(s.view.tinted() == Enemy.TELEGRAPH_TINT, "soldier windup glows orange")
	_show(s, HollowSoldier.State.WINDUP, 0.0)
	_check(s.view.progress() > 0.95, "telegraph ends as the swing starts")
	_check(_show(s, HollowSoldier.State.SWING, s.data["swing"]) == &"attack", "soldier swing plays attack")
	_check(s.view.tinted().a == 0.0, "no glow once the swing is out")
	_check(_show(s, HollowSoldier.State.RECOVER, 0.0) == &"attack" and s.view.progress() > 0.95, "recovery finishes the attack clip")
	s.free()


func _rifleman_clips() -> void:
	var r := _place(Rifleman.new()) as Rifleman
	_check(r.view.model_path.get_file() == "hollow_soldier.glb", "the rifleman borrows the soldier's model until P49")
	_check(_show(r, Rifleman.State.AIM, r.data["aim"]) == &"idle" and r.view.tinted() == Enemy.TELEGRAPH_TINT, "an aiming rifleman stands and glows orange")
	_check(_show(r, Rifleman.State.BOLT, r.data["bolt"]) == &"idle" and r.view.tinted().a == 0.0, "no glow while he works the bolt")
	_check(_show(r, Rifleman.State.STAB_WINDUP, r.data["stab_windup"]) == &"telegraph", "drawing back the bayonet plays telegraph")
	_check(_show(r, Rifleman.State.STAB, r.data["stab"]) == &"attack", "the stab plays attack")
	_check(_show(r, Rifleman.State.STAB_RECOVER, 0.0) == &"attack" and r.view.progress() > 0.95, "its recovery finishes the attack clip")
	r.free()


func _bat_clips() -> void:
	var b := _place(CarrionBat.new()) as CarrionBat
	_check(_show(b, CarrionBat.State.HOVER, 0.0) == &"idle", "hovering bat idles")
	_check(_show(b, CarrionBat.State.TELEGRAPH, b.data["telegraph"]) == &"telegraph", "bat shriek plays telegraph")
	_check(b.view.tinted() == Enemy.TELEGRAPH_TINT, "bat shriek glows orange")
	b.set("_t", 0.5)
	_check(_show(b, CarrionBat.State.SWOOP, 0.0) == &"attack" and absf(b.view.progress() - 0.5) < 0.05, "swoop plays attack along the arc")
	_check(_show(b, CarrionBat.State.REST, 0.0) == &"idle", "resting bat idles")
	b.free()


func _sentinel_clips() -> void:
	var s := _place(ShieldSentinel.new()) as ShieldSentinel
	_check(_show(s, ShieldSentinel.State.PATROL, 0.0) == &"idle", "standing sentinel idles")
	_check(_show(s, ShieldSentinel.State.WINDUP, s.data["windup"]) == &"telegraph", "sentinel pullback plays telegraph")
	_check(s.view.tinted() == Enemy.TELEGRAPH_TINT, "sentinel pullback glows orange")
	_check(_show(s, ShieldSentinel.State.BASH, s.data["bash_time"]) == &"attack", "bash plays attack")
	_check(_show(s, ShieldSentinel.State.RECOVER, 0.0) == &"attack" and s.view.progress() > 0.95, "sentinel recovery finishes the attack clip")
	s.free()


func _warden_clips() -> void:
	var w := _place(GateWarden.new()) as GateWarden
	_check(_show(w, GateWarden.State.DORMANT, 0.0) == &"idle", "sleeping Warden idles")
	var expected := {
		GateWarden.Attack.CLEAVE: [&"telegraph", &"attack"],
		GateWarden.Attack.LUNGE: [&"telegraph_lunge", &"lunge"],
		GateWarden.Attack.SLAM: [&"telegraph_slam", &"slam"],
	}
	for attack: int in expected:
		w.attack = attack
		var clips: Array = expected[attack]
		var name_: String = GateWarden.ATTACK_NAMES[attack]
		_check(_show(w, GateWarden.State.WINDUP, w.spec()["windup"]) == clips[0], "%s windup plays %s" % [name_, clips[0]])
		_check(w.view.tinted() == Enemy.TELEGRAPH_TINT, "%s windup glows orange" % name_)
		_check(_show(w, GateWarden.State.ACTIVE, w.spec()["active"]) == clips[1], "%s plays %s" % [name_, clips[1]])
		_check(_show(w, GateWarden.State.RECOVER, 0.0) == clips[1] and w.view.progress() > 0.95, "%s recovery finishes %s" % [name_, clips[1]])
	w.attack = GateWarden.Attack.SLAM
	_check(_show(w, GateWarden.State.LEAP, 0.4) == &"telegraph_slam" and w.view.progress() > 0.95, "the slam leap holds the raised blade")
	w.free()


func _gunner_clips() -> void:
	var g := _place(MgGunner.new()) as MgGunner
	_check(g.view.model_path.get_file() == "hollow_soldier.glb", "the MG gunner borrows the soldier's model until P49")
	_check(_show(g, MgGunner.State.DORMANT, 0.0) == &"idle", "sleeping gunner idles")
	var expected := {
		MgGunner.Attack.BURST: [&"idle", &"idle", &"idle"],
		MgGunner.Attack.CHARGE: [&"telegraph", &"move", &"idle"],
		MgGunner.Attack.BUNDLE: [&"telegraph", &"attack", &"attack"],
	}
	for attack: int in expected:
		g.attack = attack as MgGunner.Attack
		var name_: String = MgGunner.ATTACK_NAMES[attack]
		_check(_show(g, MgGunner.State.WINDUP, g.spec()["windup"]) == expected[attack][0], "%s windup plays its clip" % name_)
		_check(g.view.tinted() == Enemy.TELEGRAPH_TINT, "%s windup glows orange" % name_)
		_check(_show(g, MgGunner.State.ACTIVE, 0.1) == expected[attack][1], "%s plays its clip" % name_)
		_check(g.view.tinted().a == 0.0, "no glow once the %s is out" % name_)
		_check(_show(g, MgGunner.State.RECOVER, 0.0) == expected[attack][2], "%s recovery plays its clip" % name_)
	g.take_strike(Vector2.RIGHT, 1, g.center() - Vector2(1, 0))
	g._update_look(DT)
	_check(g.view.clip != &"hurt" and g.view.tinted() == Enemy.HIT_TINT, "the gunner flashes on a hit but never flinches")
	g.free()


func _hits_and_flinch() -> void:
	var s := _place(HollowSoldier.new()) as HollowSoldier
	s.state = HollowSoldier.State.CHASE
	s.take_strike(Vector2.RIGHT, 1, s.center() - Vector2(1, 0))
	s._update_look(DT)
	_check(s.view.tinted() == Enemy.HIT_TINT, "a landed hit flashes white")
	_check(s.view.clip == &"hurt", "a chasing soldier flinches")
	s.state = HollowSoldier.State.WINDUP
	s._update_look(DT)
	_check(s.view.clip == &"telegraph", "a windup shows over a flinch")
	s.free()
	var sentinel := _place(ShieldSentinel.new()) as ShieldSentinel
	sentinel.state = ShieldSentinel.State.ADVANCE
	sentinel.take_strike(Vector2.RIGHT, 1, sentinel.center() + Vector2(sentinel.facing, 0))
	sentinel._update_look(DT)
	_check(sentinel.view.tinted() == Enemy.BLOCK_TINT, "a blocked blow flashes blue")
	_check(sentinel.view.clip != &"hurt", "a blocked blow does not flinch")
	sentinel.free()
	var w := _place(GateWarden.new()) as GateWarden
	w.take_strike(Vector2.RIGHT, 1, w.center() - Vector2(1, 0))
	w._update_look(DT)
	_check(w.view.clip != &"hurt", "the Warden never flinches")
	_check(w.view.tinted() == Enemy.HIT_TINT, "the Warden still flashes on a hit")
	w.free()


func _corpse() -> void:
	var s := _place(HollowSoldier.new(Vector2(3, 0))) as HollowSoldier
	s.take_strike(Vector2.RIGHT, 99, s.center())
	_check(s.defeated and not s.visible, "defeat hides the enemy at once")
	var corpse := stage.get_node_or_null("Corpse") as Node3D
	_check(corpse != null, "defeat leaves a corpse")
	if corpse != null:
		var player := corpse.get_node("AnimationPlayer") as AnimationPlayer
		_check(player.current_animation == &"death", "the corpse plays death")
		_check(absf(corpse.global_position.x - 3.0) < 0.01, "the corpse lies where the enemy fell")
		var wait := player.get_animation(&"death").length + EnemyView.CORPSE_HOLD + EnemyView.CORPSE_SINK + 0.3
		await create_timer(wait).timeout
		await process_frame
		_check(not is_instance_valid(corpse), "the corpse sinks and frees itself")
	s.free()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)
