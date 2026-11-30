extends "res://scripts/enemies/sentinel.gd"
## ENJAMBRE (Omega, sector 1+): dron pequeño y rápido que no dispara: se lanza contra ti.
## Si te alcanza te quita una vida y explota. Te obliga a moverte o a dispararle a tiempo.

const CONTACT_DISTANCE := 1.3


func _ready() -> void:
	points = 50
	speed = 9.0
	super._ready()
	scale = Vector3.ONE * 0.6
	_eye_mat.emission = Color(1.0, 0.5, 0.1)
	_eye_mat.albedo_color = Color(1.0, 0.55, 0.15)


func _process(delta: float) -> void:
	if not _alive:
		return
	_tick_status(delta)
	if not _alive:
		return
	var player = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var d := _slow_delta(delta)
	ring.rotate_y(d * 6.0)
	visual.scale = visual.scale.lerp(Vector3.ONE, 1.0 - exp(-8.0 * delta))
	var chest: Vector3 = player.global_position + Vector3(0, 1.0, 0)
	if global_position.distance_to(chest) < CONTACT_DISTANCE:
		player.take_hit(1, global_position)
		_die()
		return
	global_position += (chest - global_position).limit_length(speed * d)
	if global_position.distance_to(chest) > 0.5:
		look_at(chest, Vector3.UP)
