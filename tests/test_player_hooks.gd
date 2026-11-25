extends "res://tests/test_case.gd"
## El jugador real dispara con el trazador nuevo y emite target_hit (regresión de los ganchos).

const PLAYER := preload("res://scenes/player.tscn")
const FAKE_TARGET := preload("res://tests/fixtures/fake_target.gd")


func _setup() -> Array:
	var root: Window = Engine.get_main_loop().root
	var player = PLAYER.instantiate()
	root.add_child(player)
	player.global_position = Vector3.ZERO
	var target := StaticBody3D.new()
	target.set_script(FAKE_TARGET)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(8, 8, 0.3)
	col.shape = shape
	target.add_child(col)
	root.add_child(target)
	target.global_position = Vector3(0, 1.5, -6)
	await Engine.get_main_loop().physics_frame
	await Engine.get_main_loop().physics_frame
	return [player, target]


func test_player_shot_hits_and_emits_target_hit() -> void:
	var pair: Array = await _setup()
	var player = pair[0]
	var target = pair[1]
	var got := []
	player.target_hit.connect(func(c, _p, k): got.append([c, k]))
	player.shoot()
	eq(target.hits, 1)
	eq(got.size(), 1)
	ok(got.size() == 1 and got[0][0] == target, "target_hit debe traer el blanco")
	player.queue_free()
	target.queue_free()


func test_shotgun_pellets_count_once_per_target() -> void:
	Game.owned_weapons = {"blaster": 1, "shotgun": 1}
	var pair: Array = await _setup()
	var player = pair[0]
	var target = pair[1]
	player.equip("shotgun", true)
	player.shoot()
	eq(target.hits, 1, "los perdigones se suman en un solo golpe")
	player.queue_free()
	target.queue_free()
