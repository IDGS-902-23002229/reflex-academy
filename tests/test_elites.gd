extends "res://tests/test_case.gd"
## Enemigos élite de Omega: Blindado, Veloz y Explosivo.

const ELITES := preload("res://scripts/omega/elites.gd")
const SENTINEL := preload("res://scenes/enemies/sentinel.tscn")
const BASTION := preload("res://scenes/enemies/bastion.tscn")
const SCENE := preload("res://scenes/rooms/omega_run.tscn")


func _enemy(scene: PackedScene, hp := 3.0) -> Node3D:
	var e: Node3D = scene.instantiate()
	e.max_hp = hp
	Engine.get_main_loop().root.add_child(e)
	e.global_position = Vector3(0, 40, 0)
	return e


func test_no_elites_in_sector_1() -> void:
	eq(ELITES.chance(1), 0.0)
	ok(is_equal_approx(ELITES.chance(2), 0.15), "15 % en el sector 2")
	ok(is_equal_approx(ELITES.chance(4), 0.25), "+5 % por sector extra")
	var rng := RandomNumberGenerator.new()
	for s in 100:
		rng.seed = s
		eq(ELITES.roll(rng, 1), "")


func test_blindado_doubles_hp() -> void:
	var e := _enemy(SENTINEL, 3.0)
	ELITES.apply(e, "blindado")
	eq(e.max_hp, 6.0)
	eq(e.health_ratio(), 1.0, "empieza con la vida llena")
	eq(e.points, 200)
	e.queue_free()


func test_veloz_is_faster_even_on_bastion() -> void:
	var e := _enemy(BASTION, 8.0)
	ELITES.apply(e, "veloz")
	ok(is_equal_approx(e.speed, 3.0 * 1.6), "Bastión veloz: %f" % e.speed)
	eq(e.points, 500)
	e.queue_free()


func test_decorate_adds_billboard_label() -> void:
	var e := _enemy(SENTINEL)
	ELITES.apply(e, "blindado")
	ELITES.decorate(e, "blindado")
	var labels: Array = e.find_children("*", "Label3D", true, false)
	eq(labels.size(), 1)
	if labels.size() == 1:
		eq(labels[0].text, "BLINDADO")
		eq(labels[0].billboard, BaseMaterial3D.BILLBOARD_FIXED_Y)
	eq(e.get_meta("elite", ""), "blindado")
	e.queue_free()


func test_explosive_elite_hurts_only_near() -> void:
	var arena = SCENE.instantiate()
	arena.countdown_step = 0.01
	Engine.get_main_loop().root.add_child(arena)
	await arena.begin_run("blaster")
	var hurts := [0]
	arena.player.hurt.connect(func(_p): hurts[0] += 1)
	var far = arena._spawn_enemy_with_prefix("sentinel", "explosivo")
	far.global_position = arena.player.global_position + Vector3(6, 0, 0)
	far.hit(far.global_position, 99999.0)
	eq(hurts[0], 0, "lejos no daña")
	var near = arena._spawn_enemy_with_prefix("sentinel", "explosivo")
	near.global_position = arena.player.global_position + Vector3(2, 0, 0)
	near.hit(near.global_position, 99999.0)
	eq(hurts[0], 1, "cerca quita una vida")
	ok(arena._elite_seen, "se registra el primer élite")
	arena.queue_free()


func test_explosive_elite_throws_shrapnel() -> void:
	var arena = SCENE.instantiate()
	arena.countdown_step = 0.01
	Engine.get_main_loop().root.add_child(arena)
	await arena.begin_run("blaster")
	var before := (Engine.get_main_loop() as SceneTree).get_nodes_in_group("projectiles").size()
	var e = arena._spawn_enemy_with_prefix("sentinel", "explosivo")
	e.global_position = arena.player.global_position + Vector3(0, 6, -10)
	e.hit(e.global_position, 99999.0)
	var shots: Array = (Engine.get_main_loop() as SceneTree).get_nodes_in_group("projectiles")
	eq(shots.size() - before, 4, "suelta 4 esquirlas")
	var to_player: Vector3 = (arena.player.global_position - e.global_position).normalized()
	for s in shots:
		ok(s.velocity.normalized().dot(to_player) > 0.7, "las esquirlas van hacia el jugador")
	arena.queue_free()


func test_explosive_uses_chest_height() -> void:
	var arena = SCENE.instantiate()
	arena.countdown_step = 0.01
	Engine.get_main_loop().root.add_child(arena)
	await arena.begin_run("blaster")
	var hurts := [0]
	arena.player.hurt.connect(func(_p): hurts[0] += 1)
	var e = arena._spawn_enemy_with_prefix("sentinel", "explosivo")
	e.global_position = arena.player.global_position + Vector3(0, 4.2, 0)   # 4.2 m sobre los pies, 2.6 m sobre el pecho
	e.hit(e.global_position, 99999.0)
	eq(hurts[0], 1, "a 2.6 m del pecho sí daña")
	arena.queue_free()
