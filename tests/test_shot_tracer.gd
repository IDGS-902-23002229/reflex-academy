extends "res://tests/test_case.gd"
## ShotTracer: disparos con perforación y rebote.

const ShotTracer := preload("res://scripts/shot_tracer.gd")
const FAKE_TARGET := preload("res://tests/fixtures/fake_target.gd")

var _made: Array[Node] = []


func _box(z: float, is_target: bool) -> StaticBody3D:
	var body := StaticBody3D.new()
	if is_target:
		body.set_script(FAKE_TARGET)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2, 2, 0.2)
	col.shape = shape
	body.add_child(col)
	Engine.get_main_loop().root.add_child(body)
	body.global_position = Vector3(0, 0, z)
	_made.append(body)
	return body


func _shoot(pierce: int, bounce: int) -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop()
	await tree.physics_frame
	await tree.physics_frame
	var space := tree.root.world_3d.direct_space_state
	var ex: Array[RID] = []
	var res: Dictionary = ShotTracer.trace(space, Vector3.ZERO, Vector3.FORWARD, 50.0, ex, pierce, bounce)
	for n in _made:
		n.queue_free()
	_made.clear()
	return res


func test_plain_ray_stops_at_first_target() -> void:
	var target := _box(-3.0, true)
	_box(-6.0, false)
	var res: Dictionary = await _shoot(0, 0)
	eq(res.hits.size(), 1)
	ok(res.hits.size() > 0 and res.hits[0].collider == target, "el primer impacto debe ser el blanco")


func test_pierce_passes_through_target() -> void:
	_box(-3.0, true)
	var wall := _box(-6.0, false)
	var res: Dictionary = await _shoot(1, 0)
	eq(res.hits.size(), 2)
	ok(res.hits.size() > 1 and res.hits[1].collider == wall, "tras perforar debe llegar a la pared")


func test_bounce_reflects_off_wall() -> void:
	_box(-4.0, false)
	var target := _box(3.0, true)
	var res: Dictionary = await _shoot(0, 1)
	eq(res.hits.size(), 2)
	ok(res.hits.size() > 1 and res.hits[1].collider == target, "el rebote debe pegarle al blanco de atrás")


func test_targets_do_not_bounce() -> void:
	_box(-3.0, true)
	var res: Dictionary = await _shoot(0, 1)
	eq(res.hits.size(), 1)
