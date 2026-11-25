extends Node3D
## Pedazos y destello al romper una diana. Se borra solo.

var golden := false

@onready var shards: CPUParticles3D = $Shards
@onready var light: OmniLight3D = $Light


func _ready() -> void:
	if golden:
		shards.color = Color(2.5, 1.8, 0.4)
		light.light_color = Color(1.0, 0.8, 0.3)
	shards.restart()
	var tween := create_tween()
	tween.tween_property(light, "light_energy", 0.0, 0.25)
	tween.tween_interval(1.0)
	tween.tween_callback(queue_free)
