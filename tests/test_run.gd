extends "res://tests/test_case.gd"
## Run: la partida de Omega empieza desde cero y no toca la armería.


func test_start_gives_only_start_weapon() -> void:
	Game.owned_weapons = {"blaster": 5, "rifle": 5}
	Run.start("rifle")
	eq(Game.owned_weapon_list(), ["rifle"])
	eq(Game.weapon_level("rifle"), 1)


func test_armory_upgrades_ignored() -> void:
	Game.upgrades = {"cargador": 5, "escudo": 3, "jetpack": 5}
	Run.start("blaster")
	eq(Game.magazine("blaster"), 12)
	eq(Game.max_lives(), 3)
	eq(Game.air_jumps(), 1)


func test_end_run_restores_armory() -> void:
	Game.owned_weapons = {"blaster": 5}
	Game.upgrades = {"cargador": 5}
	Run.start("blaster")
	Run.end_run()
	eq(Game.weapon_level("blaster"), 5)
	eq(Game.magazine("blaster"), 31)


func test_max_two_weapons_replace() -> void:
	Run.start("blaster")
	Run.add_weapon("rifle")
	Run.add_weapon("shotgun")
	eq(Run.slots, ["blaster", "rifle"])
	Run.add_weapon("shotgun", "blaster")
	eq(Run.slots, ["shotgun", "rifle"])
	eq(Run.weapon_level("blaster"), 0)


func test_level_up_caps_at_5() -> void:
	Run.start("blaster")
	for i in 7:
		Run.level_up_weapon("blaster")
	eq(Run.weapon_level("blaster"), 5)


func test_equip_in_run_keeps_saved_weapon() -> void:
	Game.owned_weapons = {"blaster": 1, "rifle": 1}
	Game.equipped_weapon = "rifle"
	Run.start("blaster")
	Game.equip_weapon("blaster")
	eq(Game.equipped_weapon, "rifle")


func test_leave_scene_cleanup_ends_run() -> void:
	Run.start("blaster")
	Game._leave_scene_cleanup()
	ok(not Run.active, "salir de la escena debe terminar la partida")


func test_shot_mods_with_modules() -> void:
	Run.start("blaster")
	Run.modules = {"perforacion": 1, "rebote": 2}
	eq(Game.shot_mods("blaster"), {"pierce": 1, "bounce": 2})


func test_speed_perk_adds_10_percent() -> void:
	Run.start("blaster")
	Run.perks = {"velocidad": 2}
	eq(snappedf(Game.speed_multiplier(), 0.001), 1.2)
