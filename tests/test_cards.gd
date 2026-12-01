extends "res://tests/test_case.gd"
## Cartas de Omega: pool de armas, sorteo por rareza, máximos, fusiones y habilidades.


func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


func _ids(cards: Array) -> Array:
	return cards.map(func(c): return c["id"])


func test_pool_excludes_unbought_specials() -> void:
	Game.owned_weapons = {"blaster": 1}
	Run.start("blaster")
	eq(Run.weapon_pool(), ["blaster", "rifle", "sniper", "shotgun"])


func test_pool_includes_bought_special() -> void:
	Game.owned_weapons = {"blaster": 1, "minigun": 1}
	Run.start("blaster")
	ok(Run.weapon_pool().has("minigun"), "la minigun comprada entra al sorteo")


func test_draw_with_only_blaster_owned() -> void:
	Game.owned_weapons = {"blaster": 1}
	Run.start("blaster")
	for s in 200:
		var ids := _ids(Run.draw_cards(_rng(s)))
		eq(ids.size(), 3, "semilla %d" % s)
		var unique := {}
		for id in ids:
			unique[id] = true
		eq(unique.size(), 3, "cartas repetidas con semilla %d: %s" % [s, str(ids)])
		if not failures.is_empty():
			return


func test_draw_never_offers_maxed() -> void:
	Run.start("blaster")
	Run.perks = {"dash": 1}
	for s in 200:
		ok(not _ids(Run.draw_cards(_rng(s))).has("perk:dash"), "ofreció dash ya tomado (semilla %d)" % s)
		if not failures.is_empty():
			return


func test_weapon_card_guaranteed() -> void:
	Run.start("blaster")
	for s in 200:
		var types: Array = Run.draw_cards(_rng(s)).map(func(c): return c["type"])
		ok(types.has("weapon_new") or types.has("weapon_level"), "sin carta de arma (semilla %d)" % s)
		if not failures.is_empty():
			return


func test_fusion_card_forced_first() -> void:
	Game.owned_weapons = {"blaster": 1, "minigun": 1, "shotgun": 1}
	Run.start("minigun")
	Run.add_weapon("shotgun")
	Run.levels = {"minigun": 3, "shotgun": 3}
	eq(Run.available_fusions(), ["trituradora"])
	eq(Run.draw_cards(_rng(1))[0]["id"], "fusion:trituradora")


func test_fusion_frees_slot() -> void:
	Game.owned_weapons = {"blaster": 1, "minigun": 1, "shotgun": 1}
	Run.start("minigun")
	Run.add_weapon("shotgun")
	Run.levels = {"minigun": 3, "shotgun": 3}
	Run.apply_card(Run.draw_cards(_rng(1))[0])
	eq(Run.slots, ["minigun"])
	eq(Run.fusions, {"minigun": "trituradora"})


func test_no_fusion_below_level_3() -> void:
	Game.owned_weapons = {"blaster": 1, "minigun": 1, "shotgun": 1}
	Run.start("minigun")
	Run.add_weapon("shotgun")
	Run.levels = {"minigun": 3, "shotgun": 2}
	eq(Run.available_fusions(), [])


func test_ability_replaces() -> void:
	Run.start("blaster")
	Run.apply_card({"id": "ability:reflejo", "type": "ability", "target": "reflejo"})
	Run.apply_card({"id": "ability:emp", "type": "ability", "target": "emp"})
	eq(Run.ability, "emp")


func test_module_cap() -> void:
	Run.start("blaster")
	for i in 3:
		Run.apply_card({"id": "module:rebote", "type": "module", "target": "rebote"})
	eq(Run.module_stacks("rebote"), 2)


func test_weapon_new_with_replace() -> void:
	Run.start("blaster")
	Run.add_weapon("rifle")
	Run.apply_card({"id": "weapon_new:shotgun", "type": "weapon_new", "target": "shotgun", "replace": "rifle"})
	eq(Run.slots, ["blaster", "shotgun"])


func test_only_rarity() -> void:
	Run.start("blaster")
	for s in 50:
		for c in Run.draw_cards(_rng(s), 3, "comun"):
			eq(c["rarity"], "comun")
		if not failures.is_empty():
			return


func test_card_applied_signal() -> void:
	Run.start("blaster")
	var got := []
	Run.card_applied.connect(func(c): got.append(c["id"]))
	Run.apply_card({"id": "perk:vida", "type": "perk", "target": "vida"})
	eq(got, ["perk:vida"])
	eq(Run.perk_stacks("vida"), 1)
