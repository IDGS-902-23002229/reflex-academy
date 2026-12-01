extends "res://tests/test_case.gd"
## Objetivo de oleada: Defender la zona (oleada 3 de cada sector).

const WAVES := preload("res://scripts/omega/waves.gd")
const ZONE := preload("res://scripts/omega/zone.gd")
const RADAR := preload("res://scripts/omega/radar.gd")
const SCENE := preload("res://scenes/rooms/omega_run.tscn")


func _zone_wave() -> Node:
	var arena = SCENE.instantiate()
	arena.countdown_step = 0.01
	arena.break_time = 0.01
	Engine.get_main_loop().root.add_child(arena)
	await arena.begin_run("blaster")
	arena.wave = 3
	arena._clear_enemies()
	arena._start_wave()
	return arena


func _kill_all(arena) -> void:
	for t in arena._queue.duplicate():
		arena._spawn_enemy(t)
	arena._queue.clear()
	for e in arena.enemies_root.get_children():
		if e.has_method("hit") and e.is_alive():
			e.hit(e.global_position, 99999.0)


func test_objective_on_wave_3() -> void:
	eq(WAVES.wave_plan(1, 3).objective, "zona")
	eq(WAVES.wave_plan(1, 1).objective, "")
	eq(WAVES.wave_plan(2, 5).objective, "", "la del jefe no")
	eq(WAVES.wave_plan(4, 3).objective, "zona", "también en infinito")


func test_zone_progress_only_inside() -> void:
	var z = ZONE.new()
	Engine.get_main_loop().root.add_child(z)
	z.global_position = Vector3.ZERO
	z.tick(1.0, Vector3(2, 0, 0))
	ok(is_equal_approx(z.progress, 1.0), "dentro suma")
	z.tick(1.0, Vector3(10, 0, 0))
	ok(is_equal_approx(z.progress, 1.0), "fuera no suma")
	ok(not z.done(), "aún no")
	z.progress = ZONE.SECONDS
	ok(z.done(), "lleno")
	z.queue_free()


func test_zone_wave_needs_zone() -> void:
	var arena = await _zone_wave()
	ok(arena._zone != null, "aparece la zona")
	_kill_all(arena)
	for i in 10:
		await Engine.get_main_loop().process_frame
	eq(arena.state, arena.State.RUNNING, "matar a todos no termina la oleada de zona")
	ok(arena._alive + arena._queue.size() > 0, "siguen llegando enemigos")
	eq(arena.waves_cleared, 0)
	arena.queue_free()


func test_zone_complete_clears_wave_and_rare_draw() -> void:
	var arena = await _zone_wave()
	arena._zone.progress = ZONE.SECONDS
	for i in 30:
		await Engine.get_main_loop().process_frame
		if arena.card_pick.visible:
			break
	eq(arena.waves_cleared, 1, "la zona completa supera la oleada")
	ok(arena._zone == null, "la zona desaparece")
	ok(arena.card_pick.visible, "salen las cartas")
	for c in arena.card_pick.current:
		eq(c["rarity"], "rara", "premio: cartas raras")
	arena.queue_free()


func test_radar_shows_zone() -> void:
	var arena = await _zone_wave()
	var radar = arena.find_child("Radar", true, false)
	var found: Array = radar.blips().filter(func(b): return b["node"] == arena._zone)
	eq(found.size(), 1, "la zona aparece en el radar")
	arena.queue_free()


func test_reroll_keeps_rare_reward() -> void:
	var arena = await _zone_wave()
	Run.rerolls_left = 1
	arena._zone.progress = ZONE.SECONDS
	for i in 30:
		await Engine.get_main_loop().process_frame
		if arena.card_pick.visible:
			break
	arena._on_reroll()
	for c in arena.card_pick.current:
		eq(c["rarity"], "rara", "al cambiar las cartas siguen siendo raras")
	arena.queue_free()


func test_rare_reward_does_not_carry_to_next_run() -> void:
	var arena = await _zone_wave()
	arena._rare_next = true   # zona completada pero el jugador cayó antes de elegir
	await arena.begin_run("blaster")
	ok(not arena._rare_next, "la siguiente partida (o visitante) no hereda el premio")
	arena.queue_free()
