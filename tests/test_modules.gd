extends "res://tests/test_case.gd"
## Módulos de disparo, dash y habilidades activas de Omega.

const M := preload("res://scripts/omega/modules.gd")
const A := preload("res://scripts/omega/abilities.gd")
const SENTINEL := preload("res://scenes/enemies/sentinel.tscn")
const FAKE_TARGET := preload("res://tests/fixtures/fake_target.gd")


func _root() -> Window:
	return Engine.get_main_loop().root


func _fake(pos: Vector3) -> StaticBody3D:
	var t := StaticBody3D.new()
	t.set_script(FAKE_TARGET)
	t.add_to_group("hazards")
	_root().add_child(t)
	t.global_position = pos
	return t


func test_lifesteal_due() -> void:
	ok(M.lifesteal_due(15), "15 bajas")
	ok(not M.lifesteal_due(14), "14 bajas no")
	ok(M.lifesteal_due(30), "30 bajas")


func test_sentinel_slow() -> void:
	var e = SENTINEL.instantiate()
	_root().add_child(e)
	e.slow(0.5, 2.0)
	eq(e._slow, 0.5)
	e.queue_free()


func test_explosion_module_hurts_neighbors() -> void:
	Run.start("blaster")
	Run.modules = {"explosion": 1}
	var mods = M.new()
	_root().add_child(mods)
	var dead := _fake(Vector3(0, 0, 0))
	var near := _fake(Vector3(1.5, 0, 0))
	var far := _fake(Vector3(9, 0, 0))
	mods._on_target_hit(dead, Vector3.ZERO, true)
	eq(near.hits, 1, "el cercano recibe la explosión")
	eq(far.hits, 0, "el lejano no")
	eq(dead.hits, 0, "el muerto no se vuelve a golpear")
	for n in [mods, dead, near, far]:
		n.queue_free()


func test_lifesteal_signal_every_15_kills() -> void:
	Run.start("blaster")
	Run.modules = {"robo_vida": 1}
	var mods = M.new()
	_root().add_child(mods)
	var got := [0]
	mods.life_stolen.connect(func(): got[0] += 1)
	var t := _fake(Vector3.ZERO)
	for i in 30:
		mods._on_target_hit(t, Vector3.ZERO, true)
	eq(got[0], 2)
	mods.queue_free()
	t.queue_free()


func test_dash_needs_perk() -> void:
	Run.start("blaster")
	var body := CharacterBody3D.new()
	_root().add_child(body)
	var ab = A.new()
	_root().add_child(ab)
	ab.setup(body)
	ab._on_dash(Vector3.FORWARD)
	eq(body.velocity, Vector3.ZERO, "sin la carta no hay dash")
	Run.perks = {"dash": 1}
	ab._on_dash(Vector3.FORWARD)
	eq(snappedf(body.velocity.z, 0.01), -22.0)
	ab.queue_free()
	body.queue_free()


func test_reflejo_sets_time_scale() -> void:
	Run.start("blaster")
	Run.ability = "reflejo"
	var ab = A.new()
	_root().add_child(ab)
	ab._use_ability()
	eq(Engine.time_scale, 0.35)
	ab.stop_all()
	ab.queue_free()


func test_stop_all_restores_time_scale() -> void:
	Run.start("blaster")
	Run.ability = "reflejo"
	var ab = A.new()
	_root().add_child(ab)
	ab._use_ability()
	ab.stop_all()
	eq(Engine.time_scale, 1.0)
	ab.queue_free()


func test_leaving_scene_restores_time_scale() -> void:
	Run.start("blaster")
	Run.ability = "reflejo"
	var ab = A.new()
	_root().add_child(ab)
	ab._use_ability()
	_root().remove_child(ab)
	eq(Engine.time_scale, 1.0)
	ab.free()


func test_emp_clears_projectiles() -> void:
	Run.start("blaster")
	Run.ability = "emp"
	var shot := Node3D.new()
	shot.add_to_group("projectiles")
	_root().add_child(shot)
	var ab = A.new()
	_root().add_child(ab)
	ab._use_ability()
	ok(shot.is_queued_for_deletion(), "el EMP borra el disparo")
	ok(ab.cooldown_left() > 0.0, "y entra en recarga")
	ab.queue_free()


func test_ability_on_cooldown_does_nothing() -> void:
	Run.start("blaster")
	Run.ability = "emp"
	var ab = A.new()
	_root().add_child(ab)
	ab._use_ability()
	var shot := Node3D.new()
	shot.add_to_group("projectiles")
	_root().add_child(shot)
	ab._use_ability()
	ok(not shot.is_queued_for_deletion(), "en recarga no se usa")
	ab.queue_free()
	shot.queue_free()


func test_ally_turret_shoots_nearest_hazard() -> void:
	var turret = preload("res://scripts/omega/ally_turret.gd").new()
	_root().add_child(turret)
	var t := _fake(Vector3(0, 1, -5))
	await Engine.get_main_loop().create_timer(0.6).timeout
	ok(t.hits >= 1, "la torreta aliada debe dispararle")
	turret.queue_free()
	t.queue_free()
