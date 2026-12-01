extends "res://tests/test_case.gd"
## Pruebas básicas: que el arnés corre aislado y que Game responde.


func test_user_dir_is_isolated() -> void:
	ok(OS.get_user_data_dir().ends_with("Reflex Academy Tests"), OS.get_user_data_dir())


func test_level_from_xp() -> void:
	Game.xp = 0
	eq(Game.level(), 1)
	Game.xp = Game.xp_for_level(2)
	eq(Game.level(), 2)


func test_runner_refuses_real_project() -> void:
	var runner := preload("res://tests/test_runner.gd")
	ok(not runner.safe_to_run("Reflex Academy"), "en el proyecto real (F6 en el editor) no debe correr")
	ok(runner.safe_to_run("Reflex Academy Tests"), "en la copia de tools/run_tests.sh sí")
