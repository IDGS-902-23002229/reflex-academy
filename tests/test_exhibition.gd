extends "res://tests/test_case.gd"
## Modo feria: partida de exhibición en memoria que empieza en Omega y no guarda progreso.

const SCENE := preload("res://scenes/rooms/omega_run.tscn")


func test_preset_opens_omega() -> void:
	Game.exhibition = true
	Game.apply_exhibition_preset()
	ok(Game.secret_unlocked(), "Omega abierta")
	eq(Game.owned_weapon_list().size(), 7)
	eq(Game.owned_colors.size(), 6)
	eq(Game.omega_cores, 60)
	eq(Game.level(), 10)
	eq(Game.credits, 0)


func test_exhibition_never_writes_progress() -> void:
	Game.credits = 123
	Game.save_game()
	Game.exhibition = true
	Game.apply_exhibition_preset()
	Game.omega_cores = 999
	Game.save_game()
	Game._mark_dirty()
	Game._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	Game.end_exhibition()
	ok(not Game.exhibition, "ya no está en modo feria")
	eq(Game.credits, 123, "vuelve la partida real")
	eq(Game.omega_cores, 0, "los núcleos de la feria no se guardaron")


func test_options_still_saved_in_exhibition() -> void:
	Game.save_game()
	Game.exhibition = true
	Game.apply_exhibition_preset()
	Game.music_volume = 0.33
	Game.save_game()
	Game.end_exhibition()
	ok(is_equal_approx(Game.music_volume, 0.33), "el volumen sí se guardó")


func test_end_exhibition_without_save_is_fresh() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.SAVE_PATH))
	Game.exhibition = true
	Game.apply_exhibition_preset()
	Game.end_exhibition()
	ok(not Game.has_save(), "sin partida real no aparece Continuar")
	ok(not Game.graduated, "partida nueva")


func test_preset_keeps_best_wave_of_the_day() -> void:
	Game.exhibition = true
	Game.apply_exhibition_preset()
	Game.omega_best_wave = 7
	Game.secret_seen = true
	Game.omega_cores = 3
	Game.apply_exhibition_preset()
	eq(Game.omega_best_wave, 7)
	ok(Game.secret_seen, "la explicación de ARIA no se repite")
	eq(Game.omega_cores, 60)


func test_lab_purchase_survives_start_in_fair() -> void:
	Game.exhibition = true
	Game.apply_exhibition_preset()
	ok(Game.buy_lab("reroll"), "el visitante compra en el laboratorio")
	var arena = SCENE.instantiate()
	Engine.get_main_loop().root.add_child(arena)
	arena.start_run()
	eq(Game.lab_level("reroll"), 1, "lo comprado sigue al iniciar la partida")
	arena.queue_free()


func test_visitor_reset_after_run() -> void:
	Game.exhibition = true
	Game.apply_exhibition_preset()
	Game.buy_lab("reroll")
	var arena = SCENE.instantiate()
	arena.countdown_step = 0.01
	Engine.get_main_loop().root.add_child(arena)
	await arena.begin_run("blaster")
	arena.waves_cleared = 3
	arena._finish()
	eq(Game.omega_cores, 60, "el siguiente visitante empieza con 60 núcleos")
	eq(Game.omega_lab, {}, "y el laboratorio vacío")
	ok(Game.omega_best_wave >= 1, "la mejor oleada del día se conserva")
	arena.queue_free()


func test_menu_after_fair_victory_does_not_touch_real_save() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.SAVE_PATH))
	Game.exhibition = true
	Game.apply_exhibition_preset()
	var arena = SCENE.instantiate()
	arena.countdown_step = 0.01
	Engine.get_main_loop().root.add_child(arena)
	await arena.begin_run("blaster")
	arena.won = true
	arena.waves_cleared = 15
	Game._leave_to_menu()   # lo mismo que pausa → menú, sin cambiar de escena
	ok(not Game.exhibition, "salió del modo feria")
	ok(not Game.has_save(), "las recompensas del visitante no llegaron a la partida real")
	eq(Game.omega_cores, 0)
	arena.queue_free()


func test_fair_options_do_not_overwrite_unreadable_save() -> void:
	allow_engine_errors = true   # leer el archivo dañado imprime un error del motor (esperado)
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
	f.store_string("[historia\nesto no es un cfg válido = = =")
	f.close()
	Game.exhibition = true
	Game.save_game()
	var after := FileAccess.get_file_as_string(Game.SAVE_PATH)
	ok(after.begins_with("[historia\nesto no es"), "el archivo que no se pudo leer queda intacto")
