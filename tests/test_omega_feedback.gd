extends "res://tests/test_case.gd"
## Ajustes de la primera prueba de Ángel: consolas visibles, cerrar resultados con E,
## textos que miran al jugador y sin armas nuevas en las primeras oleadas.

const SCENE := preload("res://scenes/rooms/omega_run.tscn")


func _make() -> Node:
	var arena = SCENE.instantiate()
	arena.countdown_step = 0.01
	arena.break_time = 0.01
	Engine.get_main_loop().root.add_child(arena)
	return arena


func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


func test_consoles_visible_from_spawn() -> void:
	var arena = _make()
	var tree: SceneTree = Engine.get_main_loop()
	for i in 3:
		await tree.physics_frame
	var eye: Vector3 = arena.get_node("PlayerSpawn").global_position + Vector3(0, 1.7, 0)
	for path in ["Console", "LabConsole"]:
		var console: Node3D = arena.get_node(path)
		var query := PhysicsRayQueryParameters3D.create(eye, console.global_position + Vector3(0, 1.1, 0))
		query.exclude = [arena.player.get_rid()]
		var hit: Dictionary = arena.get_world_3d().direct_space_state.intersect_ray(query)
		var blocked: bool = not hit.is_empty() and not console.is_ancestor_of(hit.collider)
		ok(not blocked, "%s tapada por %s" % [path, str(hit.get("collider", ""))])
	arena.queue_free()


func test_e_closes_results() -> void:
	var arena = _make()
	await arena.begin_run("blaster")
	arena.lives = 1
	arena._on_player_hurt(1)
	ok(arena.hud.results.visible, "al morir salen los resultados")
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	arena._input(ev)
	ok(not arena.hud.results.visible, "E cierra la ventana de resultados")
	arena.queue_free()


func test_labels_face_player() -> void:
	var arena = _make()
	var labels: Array = arena.find_children("*", "Label3D", true, false)
	ok(labels.size() >= 4, "hay letreros 3D")
	for l in labels:
		eq((l as Label3D).billboard, BaseMaterial3D.BILLBOARD_FIXED_Y, "%s debe mirar al jugador" % l.name)
	arena.queue_free()


func test_no_new_weapon_cards_when_not_allowed() -> void:
	Run.start("blaster")
	for s in 200:
		for c in Run.draw_cards(_rng(s), 3, "", false):
			ok(c["type"] != "weapon_new", "salió arma nueva con semilla %d" % s)
		if not failures.is_empty():
			return


func test_new_weapons_only_after_two_waves() -> void:
	var arena = _make()
	arena.waves_cleared = 1
	ok(not arena._allow_new_weapons(), "tras la oleada 1 no")
	arena.waves_cleared = 2
	ok(not arena._allow_new_weapons(), "tras la oleada 2 no")
	arena.waves_cleared = 3
	ok(arena._allow_new_weapons(), "tras la oleada 3 sí")
	arena.queue_free()
