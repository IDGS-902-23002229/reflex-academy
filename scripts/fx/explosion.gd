extends Node3D
## Explosión: chispas, onda que crece y un destello de luz. Se borra sola.

@export var size: float = 1.0

@onready var sparks: CPUParticles3D = $Sparks
@onready var smoke: CPUParticles3D = $Smoke
@onready var wave: MeshInstance3D = $Wave
@onready var light: OmniLight3D = $Light


func _ready() -> void:
	sparks.emitting = true
	smoke.emitting = true
	wave.scale = Vector3.ONE * 0.2 * size
	var mat := (wave.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	wave.material_override = mat
	var tween := create_tween().set_parallel(true)
	tween.tween_property(wave, "scale", Vector3.ONE * 2.8 * size, 0.3).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.35)
	tween.tween_property(light, "light_energy", 0.0, 0.45).from(5.0 * size)
	await get_tree().create_timer(1.6).timeout
	queue_free()
