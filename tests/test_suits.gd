extends "res://tests/test_case.gd"
## Trajes con pasiva en Omega.

const SCENE := preload("res://scenes/rooms/omega_run.tscn")


func _make() -> Node:
	var arena = SCENE.instantiate()
	arena.countdown_step = 0.01
	Engine.get_main_loop().root.add_child(arena)
	return arena


func test_carmesi_damage() -> void:
	Run.start("blaster")
	Run.apply_suit("carmesi")
	ok(is_equal_approx(Game.weapon_damage("blaster"), 1.1), "+10 %% de daño: %f" % Game.weapon_damage("blaster"))


func test_ligero_starts_with_dash() -> void:
	Run.start("blaster")
	Run.apply_suit("ligero")
	eq(Run.perk_stacks("dash"), 1)


func test_saltador_jetpack() -> void:
	Run.start("blaster")
	Run.apply_suit("saltador")
	eq(Run.perk_stacks("jetpack"), 1)


func test_vanguardia_extra_life() -> void:
	Run.start("blaster")
	Run.apply_suit("vanguardia")
	eq(Game.max_lives(), 4)


func test_neon_reroll() -> void:
	Run.start("blaster")
	Run.apply_suit("neon")
	eq(Run.rerolls_left, 1)


func test_rango_no_extra() -> void:
	Run.start("blaster")
	Run.apply_suit("rango")
	eq(Game.max_lives(), 3)
	eq(Run.rerolls_left, 0)
	ok(is_equal_approx(Game.weapon_damage("blaster"), 1.0), "sin ventaja")


func test_sombra_slows_enemy_charge() -> void:
	Game.owned_skins = {"sombra": true}
	Game.equipped_skin = "sombra"
	var arena = _make()
	await arena.begin_run("blaster")
	var e = arena._spawn_enemy_with_prefix("sentinel", "")
	ok(is_equal_approx(e.charge_time, 0.9 * 1.15), "carga 15 %% más lenta: %f" % e.charge_time)
	arena.queue_free()


func test_suit_pick_after_weapon() -> void:
	Game.owned_skins = {"rango": true, "ligero": true}
	var arena = _make()
	arena.start_run()
	arena.card_pick.choose(0)
	eq(arena.card_pick.current[0]["type"], "suit", "después del arma se elige traje")
	var idx := -1
	for i in arena.card_pick.current.size():
		if arena.card_pick.current[i]["target"] == "ligero":
			idx = i
	arena.card_pick.choose(idx)
	eq(Game.equipped_skin, "ligero")
	ok(Run.active, "empieza la partida")
	eq(Run.perk_stacks("dash"), 1, "con su ventaja")
	arena.queue_free()


func test_leyenda_and_kit_chain() -> void:
	Game.owned_skins = {"leyenda": true}
	Game.equipped_skin = "leyenda"
	Game.omega_lab = {"carta_inicial": 1}
	var arena = _make()
	arena.start_run()
	arena.card_pick.choose(0)   # arma
	ok(arena.card_pick.visible, "sale el Kit de inicio")
	for c in arena.card_pick.current:
		eq(c["rarity"], "comun")
	arena.card_pick.choose(0)
	ok(arena.card_pick.visible, "después, la carta rara del traje Leyenda")
	for c in arena.card_pick.current:
		eq(c["rarity"], "rara")
	arena.card_pick.choose(0)
	for i in 60:
		if arena.state == arena.State.RUNNING:
			break
		await Engine.get_main_loop().process_frame
	eq(arena.state, arena.State.RUNNING, "y empieza")
	arena.queue_free()


func test_fair_preset_owns_all_suits() -> void:
	Game.exhibition = true
	Game.apply_exhibition_preset()
	eq(Game.owned_skins.size(), Game.SKIN_ORDER.size())
