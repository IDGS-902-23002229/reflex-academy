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


func test_console_resets_visitor() -> void:
	Game.exhibition = true
	Game.apply_exhibition_preset()
	Game.omega_lab = {"reroll": 1}
	var arena = SCENE.instantiate()
	Engine.get_main_loop().root.add_child(arena)
	arena.start_run()
	eq(Game.omega_lab, {}, "el siguiente visitante empieza limpio")
	arena.queue_free()
