extends Camera3D
## Cámara que gira lentamente alrededor de un punto (fondo del menú principal).

@export var center: Vector3 = Vector3(0, 2, 4)
@export var radius: float = 26.0
@export var height: float = 9.0
@export var speed: float = 0.06

var _angle := 0.6


func _process(delta: float) -> void:
	_angle += delta * speed
	global_position = center + Vector3(sin(_angle) * radius, height, cos(_angle) * radius)
	look_at(center + Vector3(0, 1.5, 0))
