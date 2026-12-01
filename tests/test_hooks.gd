extends "res://tests/test_case.gd"
## Ganchos de Game para Omega: datos del arma, modificadores de disparo y teclas nuevas.


func test_weapon_info_matches_table() -> void:
	eq(Game.weapon_info("rifle")["mag"], 30)


func test_input_actions_exist() -> void:
	ok(InputMap.has_action("dash"), "falta la acción dash")
	ok(InputMap.has_action("ability"), "falta la acción ability")


func test_shot_mods_default() -> void:
	eq(Game.shot_mods("blaster"), {"pierce": 0, "bounce": 0})
