extends "res://scripts/enemies/sentinel.gd"
## BASTIÓN (Omega, sector 2+): centinela lento con un escudo redondo al frente.
## Los disparos de frente le pegan al escudo, que se va desgastando (cambia de cian a rojo) hasta
## romperse; ya roto, el Bastión recibe daño por cualquier lado. También se le puede rodear: gira lento.

const IMPACT := preload("res://scenes/fx/impact.tscn")
const BREAK_FX := preload("res://scenes/fx/target_break.tscn")
const SHIELD_DOT := 0.5           ## qué tan "de frente" tiene que venir el disparo para que lo tape
const SHIELD_RADIUS := 0.42       ## escudo hexagonal (antes era un recuadro de 1.5 × 1.5)
const SHIELD_HP_FRACTION := 0.6   ## vida del escudo = 60 % de la vida del Bastión
const COLOR_FULL := Color(0.3, 0.85, 1.0, 0.75)
const COLOR_WEAK := Color(1.0, 0.3, 0.25, 0.75)

var shield_hp := 0.0
var _shield_max := 1.0
var _shield: MeshInstance3D
var _shield_mat: StandardMaterial3D


func _ready() -> void:
	points = 250
	speed = 3.0
	turn_speed = 60.0   # gira lento: rodéalo para pegarle por la espalda
	super._ready()
	scale = Vector3.ONE * 1.35
	_shield_max = maxf(max_hp * SHIELD_HP_FRACTION, 1.0)
	shield_hp = _shield_max
	_shield_mat = StandardMaterial3D.new()
	_shield_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shield_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shield_mat.albedo_color = COLOR_FULL
	_shield = MeshInstance3D.new()
	_shield.name = "Shield"
	var mesh := CylinderMesh.new()
	mesh.top_radius = SHIELD_RADIUS
	mesh.bottom_radius = SHIELD_RADIUS
	mesh.height = 0.06
	mesh.radial_segments = 6   # hexagonal, estilo escudo antidisturbios
	_shield.mesh = mesh
	_shield.material_override = _shield_mat
	_shield.rotation_degrees = Vector3(90, 0, 0)   # el disco mira hacia adelante
	_shield.position = Vector3(0, 0, -0.8)
	visual.add_child(_shield)


func shield_up() -> bool:
	return shield_hp > 0.0


func hit(point: Vector3, damage := 1.0) -> void:
	if not _alive:
		return
	var to_point := point - global_position
	if shield_up() and to_point.length() > 0.01 \
			and to_point.normalized().dot((-global_basis.z).normalized()) > SHIELD_DOT:
		_hit_shield(point, damage)
		return
	super.hit(point, damage)


## El escudo absorbe el golpe y se desgasta; al llegar a 0 se rompe.
func _hit_shield(point: Vector3, damage: float) -> void:
	shield_hp = maxf(shield_hp - damage, 0.0)
	var fx: Node3D = IMPACT.instantiate()
	fx.set("mark", false)
	get_tree().current_scene.add_child(fx)
	fx.global_position = point
	if not shield_up():
		_break_shield()
		return
	Sfx.play_at("deflect", point, -3.0)
	_shield_mat.albedo_color = COLOR_WEAK.lerp(COLOR_FULL, shield_hp / _shield_max)
	_shield.scale = Vector3.ONE * 1.15
	create_tween().tween_property(_shield, "scale", Vector3.ONE, 0.15)


func _break_shield() -> void:
	Sfx.play_at("break", _shield.global_position, -1.0)
	var fx: Node3D = BREAK_FX.instantiate()
	get_tree().current_scene.add_child(fx)
	fx.global_position = _shield.global_position
	_shield.visible = false
