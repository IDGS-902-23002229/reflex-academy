extends Node3D
## Cohete de la bazuca: vuela recto, explota al chocar y daña todo lo que esté cerca.

signal exploded(result: int, marker: int, at: Vector3)

const EXPLOSION := preload("res://scenes/fx/explosion.tscn")

@export var speed: float = 38.0

var _dir := Vector3.FORWARD
var _shooter: CollisionObject3D = null
var _damage := 7.0
var _radius := 3.5
var _life := 4.0
var _done := false


func launch(from: Vector3, dir: Vector3, shooter: CollisionObject3D, damage: float, radius: float) -> void:
	global_position = from
	_dir = dir.normalized()
	_shooter = shooter
	_damage = damage
	_radius = radius
	look_at(from + _dir, Vector3.UP if absf(_dir.y) < 0.99 else Vector3.RIGHT)


func _physics_process(delta: float) -> void:
	if _done:
		return
	_life -= delta
	var step := _dir * speed * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, global_position + step)
	if _shooter != null and is_instance_valid(_shooter):
		query.exclude = [_shooter.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		_explode(hit.position)
		return
	global_position += step
	if _life <= 0.0:
		_explode(global_position)


func _explode(at: Vector3) -> void:
	_done = true
	var fx: Node3D = EXPLOSION.instantiate()
	get_parent().add_child(fx)
	fx.global_position = at
	Sfx.play_at("explosion", global_position, 3.0, 0.06, 14.0)
	var result := 0
	var marker := -1
	var done := {}
	for group in ["targets", "bonus", "hazards"]:
		for n in get_tree().get_nodes_in_group(group):
			if not (n is Node3D) or not n.has_method("hit") or done.has(n):
				continue
			if n.has_method("is_alive") and not n.is_alive():
				continue
			var d := (n as Node3D).global_position.distance_to(at)
			if d > _radius:
				continue
			done[n] = true
			n.hit(at, _damage * lerpf(1.0, 0.45, d / _radius))
			if group == "hazards":
				if result == 0:
					result = 2
			else:
				result = 1
			var kind := 0
			if n.has_method("is_alive") and not n.is_alive():
				kind = 2 if n.get("golden") else 1
			marker = maxi(marker, kind)
	exploded.emit(result, marker, at)
	queue_free()
