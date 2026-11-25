extends "res://tests/test_case.gd"
## Laboratorio Omega: mejoras permanentes que se compran con Núcleos Ω.


func test_buy_needs_cores() -> void:
	Game.omega_cores = 10
	ok(not Game.buy_lab("vida_inicial"), "15 núcleos no alcanzan con 10")
	eq(Game.omega_cores, 10)


func test_buy_spends_cores() -> void:
	Game.omega_cores = 50
	ok(Game.buy_lab("vida_inicial"), "compra con 50")
	eq(Game.omega_cores, 35)
	eq(Game.lab_level("vida_inicial"), 1)
	eq(Game.lab_price("vida_inicial"), 30)


func test_lab_max_level() -> void:
	Game.omega_cores = 999
	ok(Game.buy_lab("reroll"), "primer nivel")
	ok(not Game.buy_lab("reroll"), "ya está al máximo")
	eq(Game.lab_price("reroll"), 0)


func test_run_lives_with_lab() -> void:
	Game.omega_lab = {"vida_inicial": 2}
	Run.start("blaster")
	Run.perks = {"vida": 1}
	eq(Game.max_lives(), 6)


func test_run_rerolls_from_lab() -> void:
	Game.omega_lab = {"reroll": 1}
	Run.start("blaster")
	eq(Run.rerolls_left, 1)


func test_lab_is_saved() -> void:
	Game.omega_cores = 100
	Game.buy_lab("rareza")
	reset_game()
	Game.load_game()
	eq(Game.lab_level("rareza"), 1)
	eq(Game.omega_cores, 80)


func test_starter_kit_shows_common_cards() -> void:
	Game.omega_lab = {"carta_inicial": 1}
	var arena = preload("res://scenes/rooms/omega_run.tscn").instantiate()
	arena.countdown_step = 0.01
	Engine.get_main_loop().root.add_child(arena)
	arena.start_run()
	arena.card_pick.choose(0)
	ok(arena.card_pick.visible, "después del arma sale el Kit de inicio")
	for c in arena.card_pick.current:
		eq(c["rarity"], "comun")
	arena.card_pick.choose(0)
	await Engine.get_main_loop().create_timer(0.2).timeout
	eq(arena.state, arena.State.RUNNING)
	arena.queue_free()


func test_lab_console_only_outside_run() -> void:
	var arena = preload("res://scenes/rooms/omega_run.tscn").instantiate()
	arena.countdown_step = 0.01
	Engine.get_main_loop().root.add_child(arena)
	arena._open_lab()
	ok(arena._lab_ui.visible, "se abre antes de la partida")
	arena._lab_ui.close()
	ok(not Game.ui_open, "al cerrar libera al jugador")
	await arena.begin_run("blaster")
	arena._open_lab()
	ok(not arena._lab_ui.visible, "durante la partida no se abre")
	arena.queue_free()
