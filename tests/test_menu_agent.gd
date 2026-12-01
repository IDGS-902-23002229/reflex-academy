extends "res://tests/test_case.gd"
## Portada: el agente del juego (cuerpo de player.tscn, sin su script) posando del lado derecho.

const MENU := preload("res://scenes/menu.tscn")


func _make() -> Node:
	var menu = MENU.instantiate()
	Engine.get_main_loop().root.add_child(menu)
	return menu


func test_cover_agent_is_the_game_model() -> void:
	var menu = _make()
	for i in 3:
		await Engine.get_main_loop().process_frame
	var agent: Node3D = menu.find_child("CoverAgent", true, false)
	ok(agent != null, "hay agente en la portada")
	if agent == null:
		menu.queue_free()
		return
	ok(agent.get_node_or_null("Visual/Body/Torso/TorsoAct/Head") != null, "es el modelo del agente del juego")
	ok(agent.get_node_or_null("AnimationPlayer") != null, "trae sus animaciones")
	eq(Engine.get_main_loop().get_nodes_in_group("player").size(), 0, "sin el script del jugador (no hay nodo 'player')")
	ok(menu.get_viewport().get_camera_3d() == menu.get_node("OrbitCamera"), "la cámara del menú sigue activa")
	eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE, "el mouse no se captura en el menú")
	ok(agent.global_basis.y.normalized().dot(Vector3.UP) > 0.99, "se mantiene derecho")
	var local: Vector3 = menu.get_node("OrbitCamera").to_local(agent.global_position)
	ok(local.x > 0.8 and local.z < 0.0, "a la derecha, frente a la cámara: %s" % str(local))
	menu.queue_free()


func test_cover_agent_cycles_poses() -> void:
	var menu = _make()
	await Engine.get_main_loop().process_frame
	var seen := {}
	for i in 3:
		seen[menu._pose_name()] = true
		menu._next_pose()
	eq(seen.size(), 3, "tres poses distintas: %s" % str(seen.keys()))
	menu.queue_free()


func test_cover_agent_wears_suit_color() -> void:
	Game.equipped_skin = "carmesi"
	Game.owned_skins = {"rango": true, "carmesi": true}
	var menu = _make()
	await Engine.get_main_loop().process_frame
	var agent: Node3D = menu.find_child("CoverAgent", true, false)
	var colored := false
	for m in agent.find_children("*", "GeometryInstance3D", true, false):
		var mat = (m as GeometryInstance3D).material_override
		if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_color.is_equal_approx(Game.suit_color()):
			colored = true
			break
	ok(colored, "el traje lleva el color equipado")
	Game.equipped_skin = "rango"
	Game.owned_skins = {"rango": true}
	menu.queue_free()
