extends Node3D
## Gira (y opcionalmente flota) un objeto decorativo.

@export var axis: Vector3 = Vector3.UP
@export var speed_degrees: float = 45.0
@export var bob_height: float = 0.0
@export var bob_speed: float = 1.5

var _base_y := 0.0
var _t := 0.0


func _ready() -> void:
	_base_y = position.y
	_t = randf() * TAU


func _process(delta: float) -> void:
	rotate_object_local(axis.normalized(), deg_to_rad(speed_degrees) * delta)
	if bob_height != 0.0:
		_t += delta * bob_speed
		position.y = _base_y + sin(_t) * bob_height
