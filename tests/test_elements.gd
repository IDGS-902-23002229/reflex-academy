extends "res://tests/test_case.gd"
## Elementos según el color del arma (Omega).

const ELEMENTS := preload("res://scripts/omega/elements.gd")
const SENTINEL := preload("res://scenes/enemies/sentinel.tscn")
const SCENE := preload("res://scenes/rooms/omega_run.tscn")


func _root() -> Window:
	return Engine.get_main_loop().root


func _enemy(pos: Vector3, hp := 10.0) -> Node3D:
	var e: Node3D = SENTINEL.instantiate()
	e.max_hp = hp
	_root().add_child(e)
	e.global_position = pos
	return e


func _elements(color: String):
	Run.start("blaster")
	Game.gun_color = color
	var el = ELEMENTS.new()
	el.proc_chance = 1.0
	_root().add_child(el)
	return el


func test_fire_burns_over_time() -> void:
	var el = _elements("rojo")
	var e := _enemy(Vector3(0, 30, 0))
	el._on_target_hit(e, e.global_position, false)
	await Engine.get_main_loop().create_timer(1.1).timeout
	ok(e.health_ratio() < 1.0, "la quemadura hace daño con el tiempo")
	e.queue_free()
	el.queue_free()


func test_burn_kills_once() -> void:
	var e := _enemy(Vector3(0, 30, 0), 1.0)
	var deaths := [0]
	e.died.connect(func(_x): deaths[0] += 1)
	e.burn(100.0, 1.0)
	for i in 5:
		await Engine.get_main_loop().process_frame
	eq(deaths[0], 1, "muere una sola vez")


func test_corrosion_amplifies() -> void:
	var e := _enemy(Vector3(0, 30, 0), 10.0)
	e.expose(1.3, 3.0)
	e.hit(e.global_position, 1.0)
	ok(is_equal_approx(e.health_ratio(), 0.87), "recibe 30 %% más: %f" % e.health_ratio())
	e.queue_free()


func test_lightning_jumps_to_nearest() -> void:
	var el = _elements("magenta")
	var a := _enemy(Vector3(0, 30, 0))
	var b := _enemy(Vector3(3, 30, 0))
	var c := _enemy(Vector3(10, 30, 0))
	el._on_target_hit(a, a.global_position, false)
	ok(b.health_ratio() < 1.0, "el rayo salta al cercano")
	eq(c.health_ratio(), 1.0, "no al lejano")
	for n in [a, b, c, el]:
		n.queue_free()


func test_pulse_pushes_and_interrupts() -> void:
	var el = _elements("blanco")
	var e := _enemy(Vector3(0, 30, -5))
	e._state = "charge"
	var before := e.global_position
	el._on_target_hit(e, e.global_position, false)
	eq(e._state, "cool", "se le cancela el disparo")
	ok(e.global_position.distance_to(before) >= 2.9, "lo empuja 3 m")
	e.queue_free()
	el.queue_free()


func test_gold_gives_more_points() -> void:
	Game.gun_color = "oro"
	var arena = SCENE.instantiate()
	arena.countdown_step = 0.01
	_root().add_child(arena)
	await arena.begin_run("blaster")
	arena._spawn_enemy("sentinel")
	var e = arena.enemies_root.get_child(arena.enemies_root.get_child_count() - 1)
	e.hit(e.global_position, 99999.0)
	eq(arena.score, 150, "oro da +50 %% de puntos")
	arena.queue_free()


func test_element_pick_after_weapon() -> void:
	Game.owned_colors = {"cian": true, "rojo": true}
	var arena = SCENE.instantiate()
	arena.countdown_step = 0.01
	_root().add_child(arena)
	arena.start_run()
	arena.card_pick.choose(0)
	eq(arena.card_pick.current[0]["type"], "element", "después del arma se elige el elemento")
	arena.card_pick.choose(1)
	eq(Game.gun_color, "rojo")
	ok(Run.active, "y empieza la partida")
	arena.queue_free()


func test_pulse_interrupt_has_cooldown() -> void:
	var e := _enemy(Vector3(0, 30, -5))
	e._state = "charge"
	e.interrupt()
	eq(e._state, "cool", "la primera vez sí lo interrumpe")
	e._state = "charge"
	e.interrupt()
	eq(e._state, "charge", "otra vez antes de 3 s no")
	e._tick_status(3.1)
	e.interrupt()
	eq(e._state, "cool", "después de 3 s vuelve a poder")
	e.queue_free()


func test_boss_immune_to_pulse() -> void:
	var e: Node3D = SENTINEL.instantiate()
	e.boss = true
	_root().add_child(e)
	e.global_position = Vector3(0, 30, -5)
	e._state = "charge"
	var before := e.global_position
	e.interrupt()
	e.knockback(Vector3.FORWARD, 3.0)
	eq(e._state, "charge", "el jefe no se interrumpe")
	ok(e.global_position.is_equal_approx(before), "ni se empuja")
	e.queue_free()
