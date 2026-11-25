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
	for t in arena._queue.duplicate():
		arena._spawn_enemy(t)
	arena._queue.clear()
	for e in arena.enemies_root.get_children():
		if e.has_method("hit") and e.is_alive():
			e.hit(e.global_position, 99999.0)
	var tree: SceneTree = Engine.get_main_loop()
	for i in 40:
		await tree.process_frame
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
