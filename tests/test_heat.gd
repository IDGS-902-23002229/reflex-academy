extends "res://tests/test_case.gd"
## Niveles de Calor de Omega: castigos acumulativos a cambio de más Núcleos Ω.

const HEAT := preload("res://scripts/omega/heat.gd")
const ELITES := preload("res://scripts/omega/elites.gd")
const SCENE := preload("res://scenes/rooms/omega_run.tscn")


func _arena_at_heat(h: int) -> Node:
	Game.omega_runs_won = 1
	Game.omega_heat_won = maxi(h - 1, 0)
	Game.omega_heat = h
	var arena = SCENE.instantiate()
	arena.countdown_step = 0.01
	arena.break_time = 0.01
	Engine.get_main_loop().root.add_child(arena)
	return arena


func test_max_heat() -> void:
	Game.omega_runs_won = 0
	eq(Game.max_heat(), 0, "sin ganar no hay Calor")
	Game.omega_runs_won = 1
	Game.omega_heat_won = 0
	eq(Game.max_heat(), 1)
	Game.omega_heat_won = 5
	eq(Game.max_heat(), 5, "tope 5")


func test_heat_saved() -> void:
	Game.omega_heat = 2
	Game.omega_heat_won = 3
	Game.save_game()
	reset_game()
	Game.load_game()
	eq(Game.omega_heat, 2)
	eq(Game.omega_heat_won, 3)


func test_old_save_heat_defaults() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("historia", "intro_done", true)
	cfg.save(Game.SAVE_PATH)
	Game.omega_heat = 4
	Game.load_game()
	eq(Game.omega_heat, 0)
	eq(Game.omega_heat_won, 0)


func test_heat_values() -> void:
	eq(HEAT.enemy_hp_mult(0), 1.0)
	ok(is_equal_approx(HEAT.enemy_hp_mult(1), 1.15), "nivel 1: +15 % vida")
	eq(HEAT.fire_mult(1), 1.0)
	ok(is_equal_approx(HEAT.fire_mult(2), 0.85), "nivel 2: disparan más seguido")
	ok(HEAT.boss_heals(2), "hasta el 2 el jefe cura")
	ok(not HEAT.boss_heals(3), "desde el 3 no")
	eq(HEAT.elites_from_sector(3), 2)
	eq(HEAT.elites_from_sector(4), 1)
	eq(HEAT.extra_enemies(4), 0)
	eq(HEAT.extra_enemies(5), 1)
	ok(is_equal_approx(HEAT.cores_mult(2), 1.5), "+25 % de núcleos por nivel")
	ok(is_equal_approx(ELITES.chance(1, 1), 0.15), "élites desde el sector 1")


func test_heat_enemy_hp_and_fire() -> void:
	var arena = _arena_at_heat(2)
	await arena.begin_run("blaster")
	eq(Run.heat, 2)
	var e = arena._spawn_enemy_with_prefix("sentinel", "")
	ok(is_equal_approx(e.max_hp, 3.0 * 1.15), "vida ×1.15: %f" % e.max_hp)
	ok(is_equal_approx(e.fire_min, (2.8 - 0.08) * 0.85), "dispara más seguido: %f" % e.fire_min)
	arena.queue_free()


func test_heat_clamped_to_max() -> void:
	Game.omega_runs_won = 1
	Game.omega_heat_won = 0
	Game.omega_heat = 5
	var arena = SCENE.instantiate()
	arena.countdown_step = 0.01
	Engine.get_main_loop().root.add_child(arena)
	await arena.begin_run("blaster")
	eq(Run.heat, 1, "no puede pasar del máximo desbloqueado")
	arena.queue_free()


func test_heat3_boss_gives_no_life() -> void:
	var arena = _arena_at_heat(3)
	await arena.begin_run("blaster")
	arena.lives = 2
	arena._plan["boss"] = true
	arena._wave_cleared()
	eq(arena.lives, 2, "en Calor 3 el jefe no devuelve vida")
	arena.queue_free()


func test_victory_raises_heat_won() -> void:
	var arena = _arena_at_heat(2)
	await arena.begin_run("blaster")
	arena._victory()
	eq(Game.omega_heat_won, 2)
	eq(Game.max_heat(), 3, "se desbloquea el siguiente")
	arena.queue_free()


func test_heat4_elites_from_sector_1() -> void:
	var arena = _arena_at_heat(4)
	await arena.begin_run("blaster")
	eq(arena._elites_from_sector(), 1)
	arena.queue_free()


func test_heat5_extra_enemies() -> void:
	var arena = _arena_at_heat(5)
	await arena.begin_run("blaster")
	eq(arena._queue.size() + arena._alive, 4, "sector 1 oleada 1: 3 centinelas + 1")
	arena.queue_free()


func test_heat_cores_bonus() -> void:
	var arena = _arena_at_heat(2)
	await arena.begin_run("blaster")
	arena.waves_cleared = 4
	arena._finish()
	eq(Game.omega_cores, 6, "4 núcleos ×1.5")
	arena.queue_free()


func test_heat_pick_after_first_win() -> void:
	Game.omega_runs_won = 1
	Game.omega_heat_won = 0
	var arena = SCENE.instantiate()
	arena.countdown_step = 0.01
	Engine.get_main_loop().root.add_child(arena)
	arena.start_run()
	arena.card_pick.choose(0)   # arma
	eq(arena.card_pick.current.size(), 2, "Calor 0 y Calor 1")
	if arena.card_pick.current.size() == 2:
		eq(arena.card_pick.current[0]["type"], "heat")
		arena.card_pick.choose(1)
		eq(Game.omega_heat, 1)
		eq(Run.heat, 1)
	arena.queue_free()


func test_heat_cards_not_labeled_cursed() -> void:
	Game.omega_runs_won = 1
	Game.omega_heat_won = 2
	var arena = SCENE.instantiate()
	Engine.get_main_loop().root.add_child(arena)
	arena.start_run()
	arena.card_pick.choose(0)   # arma
	await Engine.get_main_loop().process_frame
	var texts: Array = arena.card_pick.find_children("*", "Label", true, false).map(func(l): return l.text)
	ok(not texts.any(func(t): return t.contains("MALDITA")), "las cartas de Calor no dicen MALDITA")
	ok(texts.any(func(t): return t.contains("NÚCLEOS ×1.50")), "dicen el premio en núcleos")
	arena.queue_free()
