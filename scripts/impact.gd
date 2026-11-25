extends Node3D
## Chispas, destello y marca en la pared donde pega un disparo. Se borra solo.

var mark := true

@onready var sparks: CPUParticles3D = $Sparks
@onready var light: OmniLight3D = $Light
@onready var mark_mesh: MeshInstance3D = $Mark


func _ready() -> void:
	sparks.restart()
	mark_mesh.visible = mark
	mark_mesh.rotation.z = randf() * TAU
	var tween := create_tween()
	tween.tween_property(light, "light_energy", 0.0, 0.12)
	if mark:
		var mat := mark_mesh.material_override.duplicate() as StandardMaterial3D
		mark_mesh.material_override = mat
		tween.tween_interval(4.5)
		tween.tween_property(mat, "albedo_color:a", 0.0, 1.0)
	else:
		tween.tween_interval(0.5)
	tween.tween_callback(queue_free)
