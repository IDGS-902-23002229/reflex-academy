extends "res://scripts/enemies/sentinel.gd"
## FRANCOTIRADOR (Omega, sector 3+): se queda lejos y alto, carga mucho tiempo con un láser
## visible que te sigue y su disparo es muy rápido y quita 2 vidas. Esquívalo con dash o cúbrete.

const LASER_MAT := preload("res://materials/neon_red.tres")

var _laser_pivot: Node3D


func _ready() -> void:
	points = 300
	charge_time = 2.2
	shot_speed = 45.0
	fire_min = 3.5
	fire_max = 5.0
	super._ready()
	_laser_pivot = Node3D.new()
	_laser_pivot.name = "SniperLaser"
	muzzle.add_child(_laser_pivot)
	var beam := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.03, 0.03, 1.0)
	beam.mesh = mesh
	beam.material_override = LASER_MAT
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = Vector3(0, 0, -0.5)
	_laser_pivot.add_child(beam)
	_laser_pivot.visible = false


func _pick_orbit() -> void:
	super._pick_orbit()
	_radius = randf_range(18.0, 24.0)
	_height = randf_range(6.0, 9.0)


func shot_power() -> int:
	return 2


func _process(delta: float) -> void:
	super._process(delta)
	if not _alive or _laser_pivot == null:
		return
	var player = get_tree().get_first_node_in_group("player")
	_laser_pivot.visible = player != null and _state == "charge"
	if _laser_pivot.visible:
		var target: Vector3 = player.global_position + Vector3(0, 1.1, 0)
		var dist := muzzle.global_position.distance_to(target)
		if dist > 0.2:
			_laser_pivot.look_at(target, Vector3.UP)
			_laser_pivot.scale = Vector3(1, 1, dist)
