extends "res://tests/test_case.gd"
## Enemigos nuevos de Omega: Enjambre, Bastión y Francotirador.

const SWARM := "res://scenes/enemies/swarm.tscn"
const BASTION := "res://scenes/enemies/bastion.tscn"
const SNIPER := "res://scenes/enemies/sniper_enemy.tscn"
const PLAYER := preload("res://scenes/player.tscn")


func _spawn(path: String, pos: Vector3) -> Node3D:
	var e: Node3D = load(path).instantiate()
	Engine.get_main_loop().root.add_child(e)
	e.global_position = pos
	return e


func test_new_enemies_in_hazards() -> void:
	for path in [SWARM, BASTION, SNIPER]:
		var e := _spawn(path, Vector3(0, 50, 0))
		ok(e.is_in_group("hazards"), path + " en hazards")
		ok(e.has_signal("died") and e.has_method("hit") and e.has_method("slow"), path + " cumple la interfaz")
		e.queue_free()


func test_bastion_blocks_front() -> void:
	var e := _spawn(BASTION, Vector3.ZERO)
	e.global_basis = Basis()
	e.hit(e.global_position + Vector3(0, 0, -1), 5.0)
	eq(e.health_ratio(), 1.0, "de frente el escudo bloquea")
	e.queue_free()


func test_bastion_hurt_from_behind() -> void:
	var e := _spawn(BASTION, Vector3.ZERO)
	e.global_basis = Basis()
	e.hit(e.global_position + Vector3(0, 0, 1), 5.0)
	ok(e.health_ratio() < 1.0, "por la espalda sí recibe daño")
	e.queue_free()


func test_swarm_explodes_on_player() -> void:
	var player = PLAYER.instantiate()
	Engine.get_main_loop().root.add_child(player)
	player.global_position = Vector3(0, 0, 0)
	var hurt := [0]
	player.hurt.connect(func(_p): hurt[0] += 1)
	var e := _spawn(SWARM, Vector3(0, 1.0, -0.6))
	var died := [false]
	e.died.connect(func(_x): died[0] = true)
	for i in 5:
		await Engine.get_main_loop().process_frame
	eq(hurt[0], 1, "el enjambre quita una vida al chocar")
	ok(died[0], "y se destruye")
	player.queue_free()


func test_sniper_has_laser_and_double_power() -> void:
	var e := _spawn(SNIPER, Vector3(0, 50, 0))
	ok(e.get_node_or_null("Visual/MuzzlePoint/SniperLaser") != null, "tiene láser de apuntado")
	eq(e.shot_power(), 2)
	e.queue_free()


func test_bastion_can_be_flanked() -> void:
	# El jugador está detrás del Bastión: el escudo tarda en girar, así que el disparo real entra.
	var player = PLAYER.instantiate()
	Engine.get_main_loop().root.add_child(player)
	player.global_position = Vector3(0, 0, 8)
	var e := _spawn(BASTION, Vector3(0, 1.5, 0))
	e.global_basis = Basis().scaled(e.scale)   # mira hacia -Z, de espaldas al jugador
	for i in 3:
		await Engine.get_main_loop().process_frame
	await Engine.get_main_loop().physics_frame
	var from: Vector3 = player.global_position + Vector3(0, 1.6, 0)
	var ex: Array[RID] = [player.get_rid()]
	var res: Dictionary = preload("res://scripts/shot_tracer.gd").trace(
			Engine.get_main_loop().root.world_3d.direct_space_state, from, e.global_position - from, 50.0, ex)
	ok(not res.hits.is_empty() and res.hits[0].collider == e, "el rayo llega al Bastión")
	if not res.hits.is_empty():
		e.hit(res.hits[0].position, 5.0)
	ok(e.health_ratio() < 1.0, "por la espalda el disparo real le hace daño")
	e.queue_free()
	player.queue_free()


func test_bastion_shield_takes_damage_instead_of_body() -> void:
	var e := _spawn(BASTION, Vector3.ZERO)
	e.global_basis = Basis()
	var before: float = e.shield_hp
	e.hit(e.global_position + Vector3(0, 0, -1), 1.0)
	eq(e.health_ratio(), 1.0, "de frente pega al escudo, no al cuerpo")
	ok(e.shield_hp < before, "el escudo se desgasta")
	e.queue_free()


func test_bastion_shield_breaks() -> void:
	var e := _spawn(BASTION, Vector3.ZERO)
	e.global_basis = Basis()
	e.hit(e.global_position + Vector3(0, 0, -1), 999.0)
	ok(not e.shield_up(), "el escudo se rompe")
	e.hit(e.global_position + Vector3(0, 0, -1), 1.0)
	ok(e.health_ratio() < 1.0, "ya roto, de frente sí le pega al cuerpo")
	e.queue_free()


func test_bastion_shield_is_small_and_round() -> void:
	var e := _spawn(BASTION, Vector3(0, 50, 0))
	var shield: MeshInstance3D = e.get_node("Visual/Shield")
	ok(shield.mesh is CylinderMesh, "escudo redondo")
	ok((shield.mesh as CylinderMesh).top_radius <= 0.55, "más chico que el recuadro anterior")
	e.queue_free()
