extends "res://scripts/enemies/sentinel.gd"
## BASTIÓN (Omega, sector 2+): centinela lento con un escudo al frente.
## Los disparos de frente rebotan en el escudo: hay que rodearlo, usar balas que rebotan
## en las paredes o explosiones por detrás.

const SHIELD_MAT := preload("res://materials/neon_cyan_dim.tres")
const IMPACT := preload("res://scenes/fx/impact.tscn")
const SHIELD_DOT := 0.35   ## qué tan "de frente" tiene que venir el disparo para que lo bloquee

var _shield: MeshInstance3D


func _ready() -> void:
	points = 250
	speed = 3.0
	turn_speed = 60.0   # gira lento: rodéalo para pegarle por la espalda
	super._ready()
	scale = Vector3.ONE * 1.35
	_shield = MeshInstance3D.new()
	_shield.name = "Shield"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.5, 1.5, 0.08)
	_shield.mesh = mesh
	_shield.material_override = SHIELD_MAT
	_shield.position = Vector3(0, 0, -0.85)
	visual.add_child(_shield)


func hit(point: Vector3, damage := 1.0) -> void:
	if not _alive:
		return
	var to_point := point - global_position
	if to_point.length() > 0.01 and to_point.normalized().dot((-global_basis.z).normalized()) > SHIELD_DOT:
		_block(point)
		return
	super.hit(point, damage)


func _block(point: Vector3) -> void:
	Sfx.play_at("deflect", point, -2.0)
	_shield.scale = Vector3.ONE * 1.15
	create_tween().tween_property(_shield, "scale", Vector3.ONE, 0.15)
	var fx: Node3D = IMPACT.instantiate()
	fx.set("mark", false)
	get_tree().current_scene.add_child(fx)
	fx.global_position = point
