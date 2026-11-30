extends "res://tests/test_case.gd"
## Sinergias de módulos: dos módulos juntos desbloquean una carta especial.

const M := preload("res://scripts/omega/modules.gd")
const SENTINEL := preload("res://scenes/enemies/sentinel.tscn")
const FAKE_TARGET := preload("res://tests/fixtures/fake_target.gd")


func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


func test_synergy_needs_both_modules() -> void:
	Run.start("blaster")
	Run.modules = {"rebote": 1}
	eq(Run.available_synergies(), [])
	Run.modules = {"rebote": 1, "perforacion": 1}
	eq(Run.available_synergies(), ["lanza"])


func test_synergy_card_comes_first() -> void:
	Run.start("blaster")
	Run.modules = {"rebote": 1, "perforacion": 1}
	eq(Run.draw_cards(_rng(3))[0]["id"], "synergy:lanza")


func test_fusion_before_synergy() -> void:
	Game.owned_weapons = {"blaster": 1, "minigun": 1, "shotgun": 1}
	Run.start("minigun")
	Run.add_weapon("shotgun")
	Run.levels = {"minigun": 3, "shotgun": 3}
	Run.modules = {"rebote": 1, "perforacion": 1}
	var cards := Run.draw_cards(_rng(3))
	eq(cards[0]["id"], "fusion:trituradora")
	eq(cards[1]["id"], "synergy:lanza")


func test_synergy_taken_once() -> void:
	Run.start("blaster")
	Run.modules = {"rebote": 1, "perforacion": 1}
	Run.apply_card({"id": "synergy:lanza", "type": "synergy", "target": "lanza"})
	ok(Run.has_synergy("lanza"), "tomada")
	eq(Run.available_synergies(), [])


func test_lanza_adds_pierce_and_bounce() -> void:
	Run.start("blaster")
	Run.modules = {"rebote": 1, "perforacion": 1}
	Run.synergies = {"lanza": true}
	eq(Game.shot_mods("blaster"), {"pierce": 2, "bounce": 2})


func test_tormenta_freezes_explosion_victims() -> void:
	Run.start("blaster")
	Run.modules = {"explosion": 1, "congelar": 1}
	Run.synergies = {"tormenta": true}
	var mods = M.new()
	var root: Window = Engine.get_main_loop().root
	root.add_child(mods)
	var dead := StaticBody3D.new()
	dead.set_script(FAKE_TARGET)
	dead.add_to_group("hazards")
	root.add_child(dead)
	var near: Node3D = SENTINEL.instantiate()
	near.max_hp = 50.0
	root.add_child(near)
	near.global_position = Vector3(1.5, 0, 0)
	mods._on_target_hit(dead, Vector3.ZERO, true)
	ok(near._slow < 1.0, "la explosión congela")
	for n in [mods, dead, near]:
		n.queue_free()


func test_cosecha_every_8_kills() -> void:
	Run.start("blaster")
	Run.modules = {"robo_vida": 1, "explosion": 1}
	Run.synergies = {"cosecha": true}
	var mods = M.new()
	var root: Window = Engine.get_main_loop().root
	root.add_child(mods)
	var got := [0]
	mods.life_stolen.connect(func(): got[0] += 1)
	var t := StaticBody3D.new()
	t.set_script(FAKE_TARGET)
	root.add_child(t)
	for i in 16:
		mods._on_target_hit(t, Vector3.ZERO, true)
	eq(got[0], 2, "Sifón cada 8 bajas")
	mods.queue_free()
	t.queue_free()
