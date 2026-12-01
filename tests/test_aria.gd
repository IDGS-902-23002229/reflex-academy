extends "res://tests/test_case.gd"
## ARIA reacciona a lo que pasa en la partida de Omega (una vez por evento y por partida).

const SCENE := preload("res://scenes/rooms/omega_run.tscn")
const LINES := preload("res://scripts/omega/aria_lines.gd")


func _make() -> Node:
	var arena = SCENE.instantiate()
	arena.countdown_step = 0.01
	arena.break_time = 0.01
	Engine.get_main_loop().root.add_child(arena)
	return arena


func test_event_said_once_per_run() -> void:
	var arena = _make()
	await arena.begin_run("blaster")
	var count := [0]
	Dialogue.line_started.connect(func(_t): count[0] += 1)
	ok(arena._aria("elite"), "la primera vez habla")
	ok(not arena._aria("elite"), "la segunda no")
	eq(count[0], 1)
	await arena.begin_run("blaster")
	ok(arena._aria("elite"), "en otra partida vuelve a poder")
	arena.queue_free()


func test_card_events() -> void:
	var arena = _make()
	await arena.begin_run("blaster")
	arena._apply_card({"id": "cursed:pacto", "type": "cursed", "target": "pacto", "name": "Pacto Omega"})
	ok(arena._said.has("cursed"), "comenta la maldita")
	arena.queue_free()


func test_first_elite_line() -> void:
	var arena = _make()
	await arena.begin_run("blaster")
	arena._spawn_enemy_with_prefix("sentinel", "blindado")
	ok(arena._said.has("elite"), "comenta el primer élite")
	arena.queue_free()


func test_last_life_line() -> void:
	var arena = _make()
	await arena.begin_run("blaster")
	arena.lives = 2
	arena._on_player_hurt(1)
	ok(arena._said.has("last_life"), "avisa que queda una vida")
	arena.queue_free()


func test_death_line_fast() -> void:
	var arena = _make()
	await arena.begin_run("blaster")
	eq(arena._death_line(), LINES.LINES["death_fast"])
	arena.queue_free()


func test_death_line_boss() -> void:
	var arena = _make()
	await arena.begin_run("blaster")
	arena._plan["boss"] = true
	eq(arena._death_line(), LINES.LINES["death_boss"])
	arena.queue_free()


func test_record_line() -> void:
	Game.omega_best_wave = 1
	var arena = _make()
	await arena.begin_run("blaster")
	for i in 2:
		if arena._zone != null and is_instance_valid(arena._zone):
			arena._zone.progress = arena._zone.SECONDS
		for t in arena._queue.duplicate():
			arena._spawn_enemy(t)
		arena._queue.clear()
		for e in arena.enemies_root.get_children():
			if e.has_method("hit") and e.is_alive():
				e.hit(e.global_position, 99999.0)
		for f in 30:
			await Engine.get_main_loop().process_frame
			if arena.state == arena.State.PICK and arena.card_pick.visible:
				arena.card_pick.choose(0)
	ok(arena._said.has("record"), "celebra la nueva mejor oleada")
	eq(arena._death_line(), LINES.LINES["death_record"])
	arena.queue_free()
