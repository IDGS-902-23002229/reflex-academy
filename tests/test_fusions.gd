extends "res://tests/test_case.gd"
## Fusiones de armas: cambian los datos del arma base mientras dura la partida.

const CARDS := preload("res://scripts/omega/cards.gd")


func _fuse(fid: String) -> void:
	var parts: Array = CARDS.FUSIONS[fid]["parts"]
	Game.owned_weapons = {"blaster": 1, parts[0]: 1, parts[1]: 1}
	Run.start(parts[0])
	Run.add_weapon(parts[1])
	Run.levels = {parts[0]: 3, parts[1]: 3}
	Run.apply_card({"id": "fusion:" + fid, "type": "fusion", "target": fid})


func test_trituradora_stats() -> void:
	_fuse("trituradora")
	eq(Game.weapon_info("minigun")["pellets"], 3)
	eq(Game.weapon_info("minigun")["name"], "Trituradora")


func test_trituradora_damage() -> void:
	_fuse("trituradora")
	ok(is_equal_approx(Game.weapon_damage("minigun"), 0.825), "daño %f" % Game.weapon_damage("minigun"))


func test_rifle_riel_pierces() -> void:
	_fuse("rifle_riel")
	eq(Game.shot_mods("sniper")["pierce"], 2)
	ok(Game.weapon_info("sniper").get("auto", false), "dispara en automático")
	ok(is_equal_approx(Game.fire_interval("sniper"), 0.3), "cadencia %f" % Game.fire_interval("sniper"))


func test_espada_cohetes_flag() -> void:
	_fuse("espada_cohetes")
	ok(Game.weapon_info("sword").get("rocket_slash", false), "la espada lanza cohetes")


func test_fusion_gone_after_run() -> void:
	_fuse("trituradora")
	Run.end_run()
	ok(not Game.weapon_info("minigun").has("pellets"), "fuera de Omega la minigun es normal")
	eq(Game.weapon_info("minigun")["name"], "Minigun")


func test_table_not_modified() -> void:
	_fuse("trituradora")
	ok(not Game.WEAPONS["minigun"].has("pellets"), "la tabla original no se toca")


func test_fusion_paints_weapon_gold() -> void:
	Game.owned_weapons = {"blaster": 1, "minigun": 1, "shotgun": 1}
	var arena = preload("res://scenes/rooms/omega_run.tscn").instantiate()
	arena.countdown_step = 0.01
	Engine.get_main_loop().root.add_child(arena)
	await arena.begin_run("minigun")
	Run.add_weapon("shotgun")
	Run.levels = {"minigun": 3, "shotgun": 3}
	arena.state = arena.State.PICK
	arena._on_card_picked({"id": "fusion:trituradora", "type": "fusion", "rarity": "epica",
			"name": "FUSIÓN: Trituradora", "desc": "", "target": "trituradora"})
	eq(arena.player.weapon, "minigun")
	var gold := preload("res://materials/gold.tres")
	var painted := 0
	for model in arena.player.weapon_models("minigun"):
		for m in model.find_children("*", "MeshInstance3D", true, false):
			if m.material_override == gold:
				painted += 1
	ok(painted > 0, "el arma fusionada se pinta dorada")
	arena.queue_free()
