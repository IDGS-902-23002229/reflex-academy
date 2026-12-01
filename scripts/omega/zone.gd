extends Node3D
## Objetivo "Defender la zona" (oleada 3 de cada sector en Omega): un círculo de 4 m en el piso.
## Hay que estar dentro 25 s (se va sumando) mientras llegan enemigos sin parar.

const RADIUS := 4.0
const SECONDS := 25.0
const COLOR := Color(0.2, 0.9, 0.8)

var progress := 0.0
var _ring_mat: StandardMaterial3D
var _fill_mat: StandardMaterial3D
var _t := 0.0


func _ready() -> void:
	add_to_group("objective")
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.albedo_color = COLOR
	_ring_mat.emission_enabled = true
	_ring_mat.emission = COLOR
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = RADIUS - 0.15
	torus.outer_radius = RADIUS
	ring.mesh = torus
	ring.material_override = _ring_mat
	ring.position.y = 0.05
	add_child(ring)
	_fill_mat = StandardMaterial3D.new()
	_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fill_mat.albedo_color = Color(COLOR, 0.12)
	var fill := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = RADIUS
	disc.bottom_radius = RADIUS
	disc.height = 0.02
	fill.mesh = disc
	fill.material_override = _fill_mat
	fill.position.y = 0.03
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fill)


## ¿Está "pos" dentro del círculo? (en horizontal, y a menos de 3 m de altura)
func contains(pos: Vector3) -> bool:
	var d := Vector2(pos.x - global_position.x, pos.z - global_position.z).length()
	return d <= RADIUS and absf(pos.y - global_position.y) < 3.0


func tick(delta: float, player_pos: Vector3) -> void:
	if contains(player_pos):
		progress = minf(progress + delta, SECONDS)


func done() -> bool:
	return progress >= SECONDS


func _process(delta: float) -> void:
	_t += delta
	if _ring_mat == null:
		return
	# Pulsa y se va llenando según el progreso
	_ring_mat.emission_energy_multiplier = 1.5 + sin(_t * 4.0) * 0.8
	_fill_mat.albedo_color = Color(COLOR, 0.08 + 0.3 * (progress / SECONDS))
