extends "res://tests/test_case.gd"
## Oleadas de Omega: 3 sectores × 4 oleadas + jefe, y modo infinito.

const W := preload("res://scripts/omega/waves.gd")


func test_sector1_wave1() -> void:
	var p: Dictionary = W.wave_plan(1, 1)
	eq(p.sentinel, 3)
	eq(p.swarm, 0)
	ok(not p.boss, "la oleada 1 no es de jefe")


func test_boss_wave() -> void:
	var p: Dictionary = W.wave_plan(2, 5)
	ok(p.boss, "la oleada 5 es de jefe")
	eq(p.boss_hp, 80.0)
	eq(p.bastion, 2)


func test_final_boss_is_prime() -> void:
	eq(W.wave_plan(3, 5).boss_name, "CENTINELA PRIME")


func test_infinite_grows() -> void:
	ok(W.wave_plan(4, 4).sentinel > W.wave_plan(3, 4).sentinel, "el sector 4 trae más enemigos")
	ok(W.wave_plan(4, 1).hp_mult > W.wave_plan(3, 1).hp_mult, "y más resistentes")


func test_global_wave() -> void:
	eq(W.global_wave(1, 1), 1)
	eq(W.global_wave(3, 5), 15)


func test_rewards_example() -> void:
	eq(W.rewards(12, 3, true, 8000), {"cores": 37, "credits": 2000, "xp": 2000})
