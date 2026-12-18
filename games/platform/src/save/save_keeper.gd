class_name SaveKeeper
extends Node
## Plays one save slot (DESIGN §13). On setup it loads the slot into the world: abilities, beaten
## bosses (kept down), the last shrine (the hero starts there, at full health), carried currency
## and the remains, and sets its difficulty. Empty or refused slots start a new game at the difficulty
## chosen on the new-slot picker (whatever `Difficulty.current` is). It counts play time while the tree runs
## unpaused and autosaves on resting, gaining an unlock, beating a boss and on quit (window close,
## or `save_now()` from quit to title). Saves asked for in one frame are written once, at its end.

signal saved(slot: int)

var slot := 0
## The game as last loaded or saved; play_time and rooms keep counting here.
var game: SaveGame

var _loop: ShrineLoop
var _room: TestRoom
var _pending := false


func setup(slot_number: int, loop: ShrineLoop, room: TestRoom) -> void:
	slot = slot_number
	_loop = loop
	_room = room
	game = SaveSlots.load_slot(slot)
	if game == null:
		game = SaveGame.new()
		game.difficulty = Difficulty.current
	Difficulty.set_preset(game.difficulty)
	game.area = room.area_name
	Abilities.restore(game.abilities)
	for e: Enemy in room.enemies:
		if e.is_boss() and game.bosses.has(e.save_id()):
			e.set_down()
		e.slain.connect(_on_slain)
	var shrine := loop.shrine_by_id(game.shrine)
	if shrine != null:
		loop.continue_at(shrine)
	loop.wallet.add(game.currency)
	loop.place_remains(game.remains_at, game.remains_amount)
	loop.rested.connect(func(_s: Shrine) -> void: request_save())
	Abilities.events.granted.connect(_on_granted)


func _exit_tree() -> void:
	if Abilities.events.granted.is_connected(_on_granted):
		Abilities.events.granted.disconnect(_on_granted)


func _process(delta: float) -> void:
	if game != null:
		game.play_time += delta


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and game != null:
		save_now()


## Writes at the end of this frame (several triggers in one frame make one write).
func request_save() -> void:
	if _pending:
		return
	_pending = true
	_flush.call_deferred()


## Writes the slot now; quit to title calls this before leaving the game.
func save_now() -> bool:
	_pending = false
	_gather()
	var ok := SaveSlots.write(slot, game)
	if ok:
		saved.emit(slot)
	return ok


func _flush() -> void:
	if _pending:
		save_now()


func _gather() -> void:
	game.abilities = Abilities.owned()
	game.difficulty = Difficulty.current
	for e: Enemy in _room.enemies:
		if e.is_boss() and e.defeated and not game.bosses.has(e.save_id()):
			game.bosses.append(e.save_id())
	if _loop.active_shrine != null:
		game.shrine = _loop.active_shrine.id
	game.currency = _loop.wallet.carried
	game.remains_amount = _loop.remains_amount()
	game.remains_at = Vector2(_loop.remains.position.x, _loop.remains.position.y) if _loop.remains != null else Vector2.ZERO


func _on_slain(enemy: Enemy) -> void:
	if enemy.is_boss():
		request_save()


func _on_granted(_ability: String) -> void:
	request_save()
