extends Node3D
## Torreta aliada (habilidad de Omega): dura 12 segundos y cada medio segundo le dispara
## al enemigo vivo más cercano que pueda ver. Se arma por código (no tiene escena).

const IMPACT := preload("res://scenes/fx/impact.tscn")
const NEON := preload("res://materials/neon_cyan.tres")
const METAL := preload("res://materials/metal_dark.tres")
const LIFETIME := 12.0
const FIRE_EVERY := 0.5
const RANGE := 25.0
const DAMAGE := 1.5

var _life := LIFETIME
var _fire := 0.3
var _head: Node3D


func _ready() -> void:
	var base := MeshInstance3D.new()
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.25
	base_mesh.bottom_radius = 0.4
	base_mesh.height = 0.8
	base.mesh = base_mesh
	base.material_override = METAL
	base.position.y = 0.4
	add_child(base)
	_head = Node3D.new()
	_head.position.y = 1.0
	add_child(_head)
	var head_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.35, 0.3, 0.6)
	head_mesh.mesh = box
	head_mesh.material_override = NEON
	_head.add_child(head_mesh)
	scale = Vector3.ONE * 0.1
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK)


func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	_fire -= delta
	var target := _nearest_target()
	if target == null:
		return
	_head.look_at(target.global_position, Vector3.UP)
	if _fire <= 0.0:
		_fire = FIRE_EVERY
		_shoot(target)


func _nearest_target() -> Node3D:
	var best: Node3D = null
	var best_d := RANGE
	for e in get_tree().get_nodes_in_group("hazards"):
		if not (e is Node3D) or not e.has_method("hit"):
			continue
		if e.has_method("is_alive") and not e.is_alive():
			continue
		var d := (e as Node3D).global_position.distance_to(_head.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


func _shoot(target: Node3D) -> void:
	var from := _head.global_position
	var query := PhysicsRayQueryParameters3D.create(from, target.global_position)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.collider != target:
		return   # algo lo tapa
	target.hit(target.global_position, DAMAGE)
	var fx: Node3D = IMPACT.instantiate()
	fx.set("mark", false)
	get_parent().add_child(fx)
	fx.global_position = target.global_position
	Sfx.play("shoot", -10.0)
