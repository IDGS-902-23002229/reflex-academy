extends "res://tests/test_case.gd"
## Omega se abre al graduarse y sus datos se guardan en game.gd.


func test_secret_unlocks_on_graduation() -> void:
	Game.graduated = false
	ok(not Game.secret_unlocked(), "sin graduarse no se abre")
	Game.graduated = true
	ok(Game.secret_unlocked(), "graduado se abre aunque no tenga equipo")


func test_omega_fields_roundtrip() -> void:
	Game.omega_cores = 37
	Game.omega_lab = {"reroll": 1}
	Game.omega_runs_won = 2
	Game.omega_best_wave = 14
	Game.save_game()
	reset_game()
	Game.load_game()
	eq(Game.omega_cores, 37)
	eq(Game.omega_lab, {"reroll": 1})
	eq(Game.omega_runs_won, 2)
	eq(Game.omega_best_wave, 14)


func test_old_save_defaults() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("historia", "omega_cleared", true)
	cfg.save(Game.SAVE_PATH)
	Game.omega_cores = 5
	Game.load_game()
	eq(Game.omega_cores, 0)
	eq(Game.omega_runs_won, 0)
	ok(Game.omega_cleared, "omega_cleared viejo se conserva")


func test_lab_level_reads_dictionary() -> void:
	Game.omega_lab = {"rareza": 2}
	eq(Game.lab_level("rareza"), 2)
	eq(Game.lab_level("reroll"), 0)
