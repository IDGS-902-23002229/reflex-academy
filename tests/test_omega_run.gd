extends "res://tests/test_case.gd"
## Partida completa de Omega en modo headless: oleadas, jefes, victoria, modo infinito y muerte.

const SCENE := preload("res://scenes/rooms/omega_run.tscn")


func _make() -> Node:
	var arena = SCENE.instantiate()
	arena.countdown_step = 0.01
	arena.break_time = 0.01
	Engine.get_main_loop().root.add_child(arena)
	return arena


## Hace aparecer a todos los enemigos que faltan y los destruye.
func _clear_wave(arena) -> void:
	if arena._zone != null and is_instance_valid(arena._zone):
		arena._zone.progress = arena._zone.SECONDS   # oleada de zona: se completa el objetivo
	for t in arena._queue.duplicate():
		arena._spawn_enemy(t)
	arena._queue.clear()
	for e in arena.enemies_root.get_children():
		if e.has_method("hit") and e.is_alive():
			e.hit(e.global_position, 99999.0)
	var tree: SceneTree = Engine.get_main_loop()
	for i in 60:
		await tree.process_frame
		if arena.state == arena.State.PICK and arena.card_pick.visible:
			arena.card_pick.choose(0)
		if arena.state == arena.State.RUNNING and arena._alive + arena._queue.size() > 0:
			break


func test_full_run_reaches_victory_and_infinite() -> void:
	var arena = _make()
	await arena.begin_run("blaster")
	ok(Run.active, "la partida empezó")
	var guard := 0
	while not arena.won and guard < 20:
		await _clear_wave(arena)
		guard += 1
	ok(arena.won, "venció a Centinela Prime")
	eq(arena.waves_cleared, 15)
	eq(arena.bosses_killed, 3)
	eq(arena.sector, 4)
	eq(Game.omega_runs_won, 1)
	ok(Game.omega_cleared, "final de historia")
	arena.queue_free()


func test_death_gives_cores_and_ends_run() -> void:
	var arena = _make()
	await arena.begin_run("blaster")
	await _clear_wave(arena)
	await _clear_wave(arena)
	arena.lives = 1
	arena._on_player_hurt(1)
	ok(not Run.active, "morir termina la partida")
	eq(Game.omega_cores, 2)
	eq(Game.omega_best_wave, 3)
	eq(arena.state, arena.State.RESULTS)
	arena.queue_free()


func test_cards_shown_between_waves() -> void:
	var arena = _make()
	await arena.begin_run("blaster")
	for t in arena._queue.duplicate():
		arena._spawn_enemy(t)
	arena._queue.clear()
	for e in arena.enemies_root.get_children():
		e.hit(e.global_position, 99999.0)
	for i in 20:
		await Engine.get_main_loop().process_frame
	eq(arena.state, arena.State.PICK)
	ok(arena.card_pick.visible, "aparecen las cartas")
	eq(arena.card_pick.current.size(), 3)
	arena.card_pick.choose(0)
	eq(arena.state, arena.State.RUNNING)
	arena.queue_free()


func test_new_weapon_with_full_slots_asks_replace() -> void:
	var arena = _make()
	await arena.begin_run("blaster")
	Run.add_weapon("rifle")
	arena.state = arena.State.BREAK
	arena._on_card_picked({"id": "weapon_new:shotgun", "type": "weapon_new", "rarity": "comun",
			"name": "Escopeta", "desc": "", "target": "shotgun"})
	eq(arena.state, arena.State.PICK)
	eq(arena.card_pick.current.size(), 2)
	arena.card_pick.choose(1)   # soltar el rifle
	eq(Run.slots, ["blaster", "shotgun"])
	eq(arena.player.weapon, "shotgun")
	arena.queue_free()


func test_console_offers_all_bought_weapons() -> void:
	Game.owned_weapons = {"blaster": 2, "rifle": 1, "minigun": 1}
	var arena = _make()
	arena.start_run()
	ok(arena.card_pick.visible, "aparece la elección de arma inicial")
	eq(arena.card_pick.current.map(func(c): return c["target"]), ["blaster", "rifle", "minigun"])
	arena.card_pick.choose(2)
	ok(Run.active, "empieza la partida")
	eq(Run.slots, ["minigun"])
	eq(Game.weapon_level("minigun"), 1)
	arena.queue_free()


func test_leaving_after_victory_keeps_rewards() -> void:
	var arena = _make()
	await arena.begin_run("blaster")
	arena.waves_cleared = 15
	arena.bosses_killed = 3
	arena.score = 8000
	arena._victory()
	eq(arena.exit_door.locked_reason, "", "tras ganar se puede salir por la puerta")
	Game._leave_scene_cleanup()   # lo mismo que pausa → patio o la puerta
	eq(Game.omega_cores, 40, "15 oleadas + 3 jefes + victoria")
	ok(Game.omega_best_wave >= 1, "se guarda la mejor oleada")
	arena.queue_free()


func test_leaving_without_victory_forfeits() -> void:
	var arena = _make()
	await arena.begin_run("blaster")
	arena.waves_cleared = 3
	Game._leave_scene_cleanup()
	eq(Game.omega_cores, 0, "salir sin ganar pierde la partida (roguelite)")
	arena.queue_free()
