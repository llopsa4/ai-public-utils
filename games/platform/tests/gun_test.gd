extends SceneTree
## P41: the gun. Rules first, stepped on Gun / Combat with fixed 1/60 s steps: one round per press,
## fire rate, magazine, reload and what interrupts it, aim, range, nearest target, walls, shields and
## the down-shot bounce. Then scripted runs in the real room: shoot the dummy, a wall in the way,
## bounce off the dummy and the spikes, empty the magazine, break off a reload with a melee swing or
## a hit, refill on respawn, and the ammunition readout.

const DT := 1.0 / 60.0

var failures: PackedStringArray = []


class Target:
	var rect: Rect2
	var pogo_able: bool
	var shielded := false
	var hits := 0
	var last_direction := Vector2.ZERO

	func _init(r: Rect2, pogo := true) -> void:
		rect = r
		pogo_able = pogo

	func combat_rect() -> Rect2:
		return rect

	func take_strike(direction: Vector2, _damage: int, _origin: Vector2) -> bool:
		if shielded:
			return false
		hits += 1
		last_direction = direction
		return true


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_fire_rate()
	_magazine_and_reload()
	_reload_interrupted()
	_waits_for_free_hands()
	_aim()
	_range_and_walls()
	_nearest_and_shield()
	_bounce_rules()
	await _scene_shoot_dummy()
	await _scene_wall_stops()
	await _scene_bounce("dummy")
	await _scene_bounce("spikes")
	await _scene_magazine()
	await _scene_reload_breaks()
	await _scene_view_range()
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Gun tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


# --- Rules -----------------------------------------------------------------------------------

func _fire(g: Gun, aim := 0.0, on_floor := true, facing := 1) -> bool:
	## Presses and steps until the round goes off; false when none does within a second.
	for i in 60:
		g.press()
		if g.step(DT, aim, on_floor, facing):
			return true
	return false


func _empty(g: Gun) -> void:
	while g.rounds > 0:
		_fire(g)


func _fire_rate() -> void:
	var g := Gun.new()
	g.press()
	_check(g.step(DT, 0.0, true, 1), "a press fires at once")
	_check(g.rounds == g.magazine - 1, "a shot spends one round")
	var extra := 0
	for i in 60:
		extra += 1 if g.step(DT, 0.0, true, 1) else 0
	_check(extra == 0, "one press fires one round")
	var frames := 0
	_fire(g)
	while true:
		g.press()
		frames += 1
		if g.step(DT, 0.0, true, 1):
			break
	_check(absi(frames - ceili(g.fire_interval / DT)) <= 1, "mashing fires every fire_interval (%d frames)" % frames)


func _magazine_and_reload() -> void:
	var g := Gun.new()
	var clicks := [0]
	g.clicked.connect(func() -> void: clicks[0] += 1)
	_empty(g)
	_check(g.rounds == 0 and clicks[0] == 0, "the magazine empties after %d rounds" % g.magazine)
	_check(not g.is_reloading(), "emptying it does not reload by itself")
	for i in 30:
		g.step(DT, 0.0, true, 1)
	g.press()
	_check(not g.step(DT, 0.0, true, 1) and clicks[0] == 1, "an empty gun clicks")
	_check(g.is_reloading(), "and starts reloading")
	var frames := 0
	while g.is_reloading() and frames < 600:
		g.press_reload()
		g.step(DT, 0.0, true, 1)
		frames += 1
	_check(absi(frames - roundi(g.reload_time / DT)) <= 1, "a reload lasts reload_time (%d frames)" % frames)
	_check(g.rounds == g.magazine, "and fills the magazine")
	for i in 20:
		g.step(DT, 0.0, true, 1)
	g.press_reload()
	g.step(DT, 0.0, true, 1)
	_check(not g.is_reloading(), "a full magazine is not reloaded")
	_fire(g)
	g.press_reload()
	g.step(DT, 0.0, true, 1)
	_check(g.is_reloading(), "a part-used magazine can be reloaded")
	_check(not _step_pressing(g, 30), "no shot goes off during a reload")


func _step_pressing(g: Gun, frames: int) -> bool:
	for i in frames:
		g.press()
		if g.step(DT, 0.0, true, 1):
			return true
	return false


func _reload_interrupted() -> void:
	var g := Gun.new()
	for i in 3:
		_fire(g)
	var left := g.rounds
	g.press_reload()
	for i in 20:
		g.step(DT, 0.0, true, 1)
	_check(g.is_reloading() and g.reload_progress() > 0.0, "the reload is under way")
	g.interrupt()
	_check(not g.is_reloading() and g.rounds == left, "an interrupted reload keeps the rounds left (%d)" % g.rounds)
	_check(_fire(g), "and the gun fires again at once")
	g.press_reload()
	g.step(DT, 0.0, true, 1)
	_check(g.reload_progress() < 0.05, "the next reload starts over")
	g.refill()
	_check(g.rounds == g.magazine and not g.is_reloading(), "a refill is instant")


func _waits_for_free_hands() -> void:
	var g := Gun.new()
	g.press()
	_check(not g.step(DT, 0.0, true, 1, false), "no shot during a dodge or a swing")
	_check(g.step(DT, 0.0, true, 1, true), "the queued shot follows")
	g.press_reload()
	g.step(DT, 0.0, true, 1)
	var before := g.reload_progress()
	for i in 10:
		g.step(DT, 0.0, true, 1, false)
	_check(g.reload_progress() > before, "a reload goes on through a dodge")


func _aim() -> void:
	var cases := [
		[1.0, true, 1, Vector2(0, 1), "up on the ground shoots up"],
		[-1.0, false, 1, Vector2(0, -1), "down in the air shoots down"],
		[-1.0, true, 1, Vector2(1, 0), "down on the ground shoots forward"],
		[0.0, false, -1, Vector2(-1, 0), "facing left shoots left"],
	]
	for c: Array in cases:
		var g := Gun.new()
		_fire(g, c[0], c[1], c[2])
		_check(g.vector() == c[3], c[4])
		var far := Target.new(Rect2(Vector2(c[3]) * 2.5 - Vector2(0.5, 0.5), Vector2.ONE))
		var behind := Target.new(Rect2(Vector2(c[3]) * -2.5 - Vector2(0.5, 0.5), Vector2.ONE))
		Combat.shoot(g, Vector2.ZERO, [behind, far])
		_check(far.hits == 1 and behind.hits == 0 and far.last_direction == c[3], "%s and hits only what is there" % c[4])


func _range_and_walls() -> void:
	var g := Gun.new()
	_fire(g)
	var inside := Target.new(Rect2(g.side_range - 0.2, -1.0, 0.8, 2.0))
	var outside := Target.new(Rect2(g.side_range + 0.2, -1.0, 0.8, 2.0))
	_check(Combat.shoot(g, Vector2.ZERO, [inside])["hits"] == 1, "a target just inside the range is hit")
	var miss := Combat.shoot(g, Vector2.ZERO, [outside])
	_check(miss["hits"] == 0 and is_equal_approx(miss["to"].x, g.side_range), "a round stops at its range")
	var covered := Target.new(Rect2(5.0, -1.0, 0.8, 2.0))
	var wall := Combat.shoot(g, Vector2.ZERO, [covered], 4.0)
	_check(covered.hits == 0 and is_equal_approx(wall["to"].x, 4.0), "a wall in front stops the round")
	_check(Combat.shoot(g, Vector2.ZERO, [covered], 7.0)["hits"] == 1, "a wall behind the target does not")


func _nearest_and_shield() -> void:
	var g := Gun.new()
	_fire(g)
	var near := Target.new(Rect2(3.0, -1.0, 0.8, 2.0))
	var far := Target.new(Rect2(5.0, -1.0, 0.8, 2.0))
	var r := Combat.shoot(g, Vector2.ZERO, [far, near])
	_check(near.hits == 1 and far.hits == 0, "only the nearest target is hit")
	_check(is_equal_approx(r["points"][0].x, 3.0), "the hit is on its near side")
	near.shielded = true
	r = Combat.shoot(g, Vector2.ZERO, [far, near])
	_check(r["blocked"] == 1 and r["hits"] == 0 and far.hits == 0, "a shield stops the round")
	var touching := Target.new(Rect2(-0.2, -1.0, 0.8, 2.0))
	_check(Combat.shoot(g, Vector2.ZERO, [near, touching])["hits"] == 1, "a target against the muzzle is hit")


func _bounce_rules() -> void:
	var g := Gun.new()
	_fire(g, -1.0, false)
	var close := Rect2(-0.4, -g.bounce_reach - 0.9, 0.8, 1.0)
	var deep := Rect2(-0.4, -g.bounce_reach - 1.2, 0.8, 1.0)
	_check(Combat.shoot(g, Vector2.ZERO, [Target.new(close)])["pogo"], "a down shot on a target close below bounces")
	var r := Combat.shoot(g, Vector2.ZERO, [Target.new(deep)])
	_check(r["hits"] == 1 and not r["pogo"], "one farther below is hit without a bounce")
	_check(not Combat.shoot(g, Vector2.ZERO, [Target.new(close, false)])["pogo"], "nor off a target that cannot be bounced on")
	_check(not Combat.shoot(g, Vector2.ZERO, [])["pogo"], "nor off bare ground")
	var side := Gun.new()
	_fire(side, 0.0, false)
	_check(not Combat.shoot(side, Vector2.ZERO, [Target.new(Rect2(1.0, -1.0, 0.8, 2.0))])["pogo"], "a forward shot never bounces")


# --- Scripted runs in the room ---------------------------------------------------------------

func _start() -> Node3D:
	var main: Node3D = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	# Only the dummy and the spikes matter here.
	for e: Enemy in main.room.enemies:
		e.set_down()
	return main


func _end(main: Node3D) -> void:
	for a: String in [Controls.MOVE_LEFT, Controls.MOVE_RIGHT, Controls.FIRE, Controls.MELEE, Controls.RELOAD, Controls.AIM_UP, Controls.AIM_DOWN]:
		Input.action_release(a)
	main.queue_free()
	await process_frame


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _tap(action: String) -> void:
	Input.action_press(action)
	await physics_frame
	Input.action_release(action)
	await physics_frame


func _find(main: Node3D, type: Variant) -> Node3D:
	for n in main.get_tree().get_nodes_in_group(Combat.TARGETS):
		if is_instance_of(n, type):
			return n
	return null


func _scene_shoot_dummy() -> void:
	var main: Node3D = await _start()
	var hero: Player = main.get_node("Hero")
	var dummy: TrainingDummy = _find(main, TrainingDummy)
	hero.position = Vector3(dummy.position.x - 5.0, 0.95, 0.0)
	hero.facing = 1
	await _frames(10)
	var x := hero.position.x
	Input.action_press(Controls.FIRE)
	await _frames(2)
	_check(not get_nodes_in_group(Fx.GROUP_TRACER).is_empty(), "a shot draws a tracer")
	await _frames(60)
	Input.action_release(Controls.FIRE)
	_check(dummy.hits == 1, "holding fire shoots the dummy once from 5 m (%d)" % dummy.hits)
	_check(hero.gun.rounds == hero.gun.magazine - 1, "and spends one round")
	_check(absf(hero.position.x - x) < 0.01, "the hero stays put")
	_check(get_nodes_in_group(Fx.GROUP_TRACER).is_empty(), "the tracer is gone")
	await _end(main)


func _scene_wall_stops() -> void:
	var main: Node3D = await _start()
	var hero: Player = main.get_node("Hero")
	# The pillar (x 9 to 11) stands between the hero and a dummy on its far side.
	var dummy := TrainingDummy.new(Vector2(12.0, 0.0))
	main.room.add_child(dummy)
	hero.position = Vector3(6.0, 0.95, 0.0)
	hero.facing = 1
	await _frames(10)
	await _tap(Controls.FIRE)
	_check(hero.gun.rounds == hero.gun.magazine - 1 and dummy.hits == 0, "the pillar stops the round (%d)" % dummy.hits)
	await _end(main)


func _scene_bounce(what: String) -> void:
	var main: Node3D = await _start()
	var hero: Player = main.get_node("Hero")
	var target: Node3D = _find(main, TrainingDummy if what == "dummy" else Spikes)
	var top: float = target.combat_rect().end.y
	hero.position = Vector3(target.position.x, top + 3.5, 0.0)
	hero.velocity = Vector3.ZERO
	Input.action_press(Controls.AIM_DOWN)
	var peak := -INF
	var bounced := false
	for i in 120:
		if hero.position.y < top + 2.3 and not bounced:
			Input.action_press(Controls.FIRE)
		await physics_frame
		if hero.velocity.y > 0.0:
			bounced = true
			Input.action_release(Controls.FIRE)
			peak = maxf(peak, hero.position.y)
		elif bounced:
			break
	_check(bounced and target.hits == 1, "a down shot bounces the hero off the %s" % what)
	_check(peak > top + 3.0, "the bounce lifts the hero (peak %.2f over %.2f)" % [peak, top])
	_check(hero.gun.rounds == hero.gun.magazine - 1, "and spends a round")
	_check(hero.health.points == hero.health.max_points, "without costing health")
	await _end(main)


func _scene_magazine() -> void:
	var main: Node3D = await _start()
	var hero: Player = main.get_node("Hero")
	var ammo: AmmoDisplay = null
	for child in hero.get_children():
		if child is AmmoDisplay:
			ammo = child
	_check(ammo != null and ammo.lit_bars() == hero.gun.magazine, "the readout starts full")
	for i in 200:
		if hero.gun.rounds == 0:
			break
		await _tap(Controls.FIRE)
	_check(hero.gun.rounds == 0 and ammo.lit_bars() == 0, "tapping fire empties the magazine")
	_check(ammo.hint().contains("[R / LB]"), "an empty magazine shows the reload binding (%s)" % ammo.hint())
	await _tap(Controls.RELOAD)
	# The last round may have hit the dummy: let the hitstop pass.
	await _frames(3)
	_check(hero.gun.is_reloading() and ammo.hint() == "Reloading", "the reload button reloads")
	await _frames(roundi(hero.gun.reload_time / DT) + 2)
	_check(hero.gun.rounds == hero.gun.magazine and ammo.lit_bars() == hero.gun.magazine, "the magazine is full again")
	await _tap(Controls.FIRE)
	hero.respawn(hero.position)
	_check(hero.gun.rounds == hero.gun.magazine, "a respawn refills the magazine")
	await _end(main)


func _scene_reload_breaks() -> void:
	var main: Node3D = await _start()
	var hero: Player = main.get_node("Hero")
	await _frames(10)
	await _tap(Controls.FIRE)
	await _frames(20)
	await _tap(Controls.RELOAD)
	_check(hero.gun.is_reloading(), "reloading before the swing")
	await _tap(Controls.MELEE)
	_check(hero.melee.is_swinging() and not hero.gun.is_reloading(), "a melee swing breaks off the reload")
	_check(hero.gun.rounds == hero.gun.magazine - 1, "keeping the rounds left")
	await _frames(40)
	await _tap(Controls.RELOAD)
	_check(hero.gun.is_reloading(), "reloading before the hit")
	hero.take_damage(1, hero.position.x + 1.0)
	_check(not hero.gun.is_reloading(), "a hit breaks off the reload")
	await _end(main)


## DESIGN §6: the range stays inside the camera view, once the camera has settled ahead of the hero.
## Checked at 16:10 (Steam Deck), the narrowest supported screen; headless windows are square.
func _scene_view_range() -> void:
	root.size = Vector2i(1280, 800)
	var main: Node3D = await _start()
	var hero: Player = main.get_node("Hero")
	hero.position = Vector3(13.0, 6.0, 0.0)
	hero.facing = 1
	main.cam.snap()
	var view: Rect2 = main.cam.view_rect()
	var at := hero.center()
	_check(at.x + hero.gun.side_range < view.end.x, "the forward range ends inside the view (%s, hero at %s)" % [view, at])
	_check(at.y + hero.gun.up_range < view.end.y, "the upward range ends inside the view")
	_check(at.y - hero.gun.down_range > view.position.y, "the downward range ends inside the view")
	await _end(main)


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures.append(description)
