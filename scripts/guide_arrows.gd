extends Node3D
## Flechas en el piso que se encienden en secuencia para guiar hacia las salas.

const BRIGHT := preload("res://materials/neon_cyan.tres")
const DIM := preload("res://materials/neon_cyan_dim.tres")

@export var step_time: float = 0.14

var _t := 0.0
var _index := 0


func _process(delta: float) -> void:
	_t += delta
	if _t < step_time:
		return
	_t = 0.0
	var arrows := get_children()
	_index = (_index + 1) % (arrows.size() + 3)
	for i in arrows.size():
		var lit := i == _index or i == _index - 1
		(arrows[i] as MeshInstance3D).material_override = BRIGHT if lit else DIM
