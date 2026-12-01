extends "res://tests/test_case.gd"
## Cartas malditas: ventaja grande con un costo.

const SCENE := preload("res://scenes/rooms/omega_run.tscn")


func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


func _count_cursed(cards: Array) -> int:
	return cards.filter(func(c): return c["type"] == "cursed").size()


func test_no_curses_unless_allowed() -> void:
	Run.start("blaster")
	for s in 200:
		eq(_count_cursed(Run.draw_cards(_rng(s))), 0, "semilla %d" % s)
		if not failures.is_empty():
			return


func test_curses_appear_sometimes() -> void:
	Run.start("blaster")
	var with_curse := 0
	for s in 200:
		var n := _count_cursed(Run.draw_cards(_rng(s), 3, "", true, true))
		ok(n <= 1, "nunca dos malditas (semilla %d)" % s)
		with_curse += 1 if n == 1 else 0
	ok(with_curse >= 20 and with_curse <= 70, "salen en ~20 %% de los sorteos: %d de 200" % with_curse)


func test_gatillo_not_offered_at_one_life() -> void:
	Run.start("blaster")
	ok(not Run._available_curses(1).has("gatillo"), "con 1 vida máxima no se ofrece")
	ok(Run._available_curses(3).has("gatillo"), "con 3 sí")


func test_taken_curse_not_offered_again() -> void:
	Run.start("blaster")
	Run.apply_card({"id": "cursed:pacto", "type": "cursed", "target": "pacto"})
	ok(Run.has_curse("pacto"), "se tomó")
	ok(not Run._available_curses(3).has("pacto"), "ya no se ofrece")


func test_curse_multipliers() -> void:
	Run.start("blaster")
	Run.apply_card({"id": "cursed:gatillo", "type": "cursed", "target": "gatillo"})
	ok(is_equal_approx(Game.weapon_damage("blaster"), 1.4), "+40 %% de daño")
	eq(Game.max_lives(), 2)


func test_sobrecarga() -> void:
	Run.start("blaster")
	Run.curses = {"sobrecarga": true}
	ok(is_equal_approx(Game.fire_interval("blaster"), 0.16 / 1.3), "más cadencia")
	ok(is_equal_approx(Game.reload_time("blaster"), 1.5 * 1.5), "recarga más lenta")


func test_adrenalina_speed() -> void:
	Run.start("blaster")
	Run.curses = {"adrenalina": true}
	ok(is_equal_approx(Game.speed_multiplier(), 1.25), "+25 %% de velocidad")


func test_cristal_doubles_damage_taken() -> void:
	var arena = SCENE.instantiate()
	arena.countdown_step = 0.01
	Engine.get_main_loop().root.add_child(arena)
	await arena.begin_run("blaster")
	arena.lives = 3
	Run.curses = {"cristal": true}
	arena._on_player_hurt(1)
	eq(arena.lives, 1, "cada golpe quita el doble")
	arena.queue_free()


func test_pacto_doubles_cores_and_enemy_hp() -> void:
	var arena = SCENE.instantiate()
	arena.countdown_step = 0.01
	Engine.get_main_loop().root.add_child(arena)
	await arena.begin_run("blaster")
	Run.curses = {"pacto": true}
	arena._spawn_enemy("sentinel")
	var e = arena.enemies_root.get_child(arena.enemies_root.get_child_count() - 1)
	ok(is_equal_approx(e.max_hp, 3.0 * 1.25), "enemigos con +25 %% de vida: %f" % e.max_hp)
	arena.waves_cleared = 4
	arena._finish()
	eq(Game.omega_cores, 8, "núcleos ×2")
	arena.queue_free()
