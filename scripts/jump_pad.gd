extends Area3D
## Plataforma de impulso: lanza hacia arriba a cualquier cuerpo con método launch().

@export var launch_speed: float = 17.0

@onready var ring: Node3D = $Ring

var _t := 0.0
var _boost := 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("launch"):
		body.launch(launch_speed)
		_boost = 1.0


func _process(delta: float) -> void:
	_t += delta
	_boost = move_toward(_boost, 0.0, delta * 2.5)
	var s := 1.0 + sin(_t * 4.0) * 0.04 + _boost * 0.35
	ring.scale = Vector3(s, 1.0, s)
