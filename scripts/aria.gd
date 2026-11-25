extends Node3D
## Holograma de ARIA, la instructora. Flota, gira hacia el jugador
## y "habla" (parpadea más fuerte) mientras hay un diálogo en pantalla.

const HOLO_MAT := preload("res://materials/holo_aria.tres")

@export var face_player: bool = true

@onready var figure: Node3D = $Figure

var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	figure.position.y = sin(_t * 1.4) * 0.06
	var talk := 0.0
	if Dialogue.is_active():
		talk = 0.55 + 0.45 * sin(_t * 17.0)
	HOLO_MAT.set_shader_parameter("talk", talk)
	if face_player:
		var player = get_tree().get_first_node_in_group("player")
		if player != null:
			var dir: Vector3 = player.global_position - global_position
			if Vector2(dir.x, dir.z).length() > 0.5:
				var yaw := atan2(dir.x, dir.z)
				rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-3.0 * delta))
