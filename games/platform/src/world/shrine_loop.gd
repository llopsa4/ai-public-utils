class_name ShrineLoop
extends Node
## The death loop (DESIGN §5). Enemies pay currency into the wallet when defeated. Dying drops the
## carried currency as Remains where the hero fell and puts them back at the last shrine rested at
## (the room spawn until then); touching the Remains gives it back. Resting at a shrine restores
## health, makes it the respawn point and brings every enemy back. Dying also resets the enemies,
## since it ends at a shrine. On Story (DESIGN §15) dying keeps the currency: nothing is dropped and
## any older pile stays where it lies.

const DATA_PATH := "res://data/world.json"

signal rested(shrine: Shrine)
signal remains_dropped(amount: int)
signal remains_recovered(amount: int)

var wallet := Wallet.new()
var remains: Remains
var respawn_point := Vector3.ZERO
var active_shrine: Shrine

var _hero: Player
var _enemies: Array[Enemy] = []
var _traps: Array[Mine] = []
var _shrines: Array[Shrine] = []
var _drops: Dictionary
var _remains_size := Vector2(0.8, 0.8)
var _interact_was_held := false
var _display: WorldDisplay


static func load_data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))


## `spawn` is where the hero appears until the first rest.
func setup(hero: Player, room: TestRoom, spawn: Vector3) -> void:
	_hero = hero
	_enemies = room.enemies
	_traps = room.traps
	_shrines = room.shrines
	respawn_point = spawn
	var data := load_data()
	_drops = data["drops"]
	_remains_size = Vector2(data["remains"]["size"][0], data["remains"]["size"][1])
	_display = WorldDisplay.new()
	add_child(_display)
	wallet.changed.connect(_display.show_currency)
	_display.show_currency(wallet.carried)
	for e: Enemy in _enemies:
		e.slain.connect(_on_slain)
	hero.died.connect(_on_hero_died)


func _physics_process(_delta: float) -> void:
	if _hero == null:
		return
	var interact_held := Input.is_action_pressed(Controls.INTERACT)
	var interact_pressed := interact_held and not _interact_was_held
	_interact_was_held = interact_held
	var near := _shrine_in_reach()
	_display.show_prompt("Rest  [%s]" % Controls.binding_hint(Controls.INTERACT) if near != null else "")
	if near != null and interact_pressed and _hero.is_on_floor():
		rest_at(near)
	_try_recover()


func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED:
		_interact_was_held = Input.is_action_pressed(Controls.INTERACT)


## Full health, respawn point here, enemies back.
func rest_at(shrine: Shrine) -> void:
	_make_active(shrine)
	_hero.restore()
	_hero.last_safe = _hero.position
	_reset_enemies()
	_display.show_message("Rested")
	Sfx.emit(_hero, "shrine_rest")
	var fx := Fx.of(_hero)
	if fx != null:
		fx.rest(Vector2(shrine.position.x, shrine.position.y + shrine.size.y * 0.32))
	rested.emit(shrine)


## A loaded game continues at its last shrine: respawn point and lit orb, without the rest itself.
func continue_at(shrine: Shrine) -> void:
	_make_active(shrine)
	_hero.position = respawn_point
	_hero.last_safe = _hero.position


func shrine_by_id(id: String) -> Shrine:
	for s: Shrine in _shrines:
		if s.id == id:
			return s
	return null


## Puts Remains in the world (a death, or a loaded game); replaces any old pile.
func place_remains(centre: Vector2, amount: int) -> void:
	if remains != null:
		remains.queue_free()
		remains = null
	if amount <= 0:
		return
	remains = Remains.new(centre, amount, _remains_size)
	add_child(remains)


func _make_active(shrine: Shrine) -> void:
	active_shrine = shrine
	respawn_point = shrine.respawn_point()
	for s: Shrine in _shrines:
		s.set_lit(s == shrine)


## Currency amount lying in the world as Remains, 0 if none.
func remains_amount() -> int:
	return remains.amount if remains != null else 0


func _shrine_in_reach() -> Shrine:
	var box := _hero.hurt_rect()
	for s: Shrine in _shrines:
		if box.intersects(s.rest_rect()):
			return s
	return null


func _try_recover() -> void:
	if remains == null or not _hero.hurt_rect().intersects(remains.rect()):
		return
	var amount := remains.amount
	remains.queue_free()
	remains = null
	wallet.add(amount)
	Sfx.emit(_hero, "pickup")
	_display.show_message("Pack recovered  +%d supplies" % amount)
	remains_recovered.emit(amount)


func _on_slain(enemy: Enemy) -> void:
	Sfx.emit(_hero, "death_enemy", enemy.center())
	var fx := Fx.of(_hero)
	if fx != null:
		fx.enemy_death(enemy.center(), enemy.is_boss())
	wallet.add(int(_drops.get(enemy.kind, 0)))
	if enemy.data.get("unlocks", "") == Abilities.WALL_JUMP:
		_display.show_message("Climbing hook: cling to walls and jump off them")


func _on_hero_died() -> void:
	var fell_at := _hero.center()
	Sfx.emit(_hero, "death_hero")
	var fx := Fx.of(_hero)
	if fx != null:
		fx.hero_death(fell_at)
	var amount := 0
	if not Difficulty.keeps_currency():
		amount = wallet.take_all()
		place_remains(_floor_under(fell_at), amount)
	if amount > 0:
		remains_dropped.emit(amount)
	_hero.respawn(respawn_point)
	_reset_enemies()
	_display.show_message("You fell" if amount == 0 else "You fell  (%d dropped)" % amount)


## The hero may die in the air (a bat's blow): the pile lands on the floor below, so it can be reached.
func _floor_under(at: Vector2) -> Vector2:
	var space := _hero.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(Vector3(at.x, at.y, 0.0), Vector3(at.x, at.y - 40.0, 0.0), 1)
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return Vector2(_hero.last_safe.x, _hero.last_safe.y) if _hero.last_safe != Vector3.INF else at
	return Vector2(at.x, hit["position"].y + _remains_size.y * 0.5)


func _reset_enemies() -> void:
	for e: Enemy in _enemies:
		e.reset()
	for m: Mine in _traps:
		m.reset()
