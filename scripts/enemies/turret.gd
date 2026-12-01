extends StaticBody3D
## Torreta de defensa de las salas de prueba.
## Ciclo: enfriar -> CARGAR (el láser te sigue, el ojo brilla y suena la carga) -> DISPARAR.
## El disparo va hacia donde estabas al final de la carga: muévete para esquivarlo o destrúyela.
## No da puntos; reaparece unos segundos después. La dorada te elimina de un solo disparo.

signal destroyed_hazard(turret: Node3D)

const SHOT := preload("res://scenes/fx/enemy_shot.tscn")
const BREAK_FX := preload("res://scenes/fx/target_break.tscn")
const GOLD_MAT := preload("res://materials/gold.tres")
const DETAILER := preload("res://scripts/fx/detailer.gd")

@export var golden: bool = false
@export var max_hp: float = 3.0
@export var charge_time: float = 1.3
@export var cooldown_min: float = 2.0
@export var cooldown_max: float = 3.6
@export var shot_speed: float = 15.0
@export var respawn_time: float = 6.0
var golden_power := 99   ## vidas que quita la dorada (en Fácil, 2)

@onready var head: Node3D = $Head
@onready var eye: MeshInstance3D = $Head/Eye
@onready var muzzle: Node3D = $Head/MuzzlePoint
@onready var laser: Node3D = $Head/MuzzlePoint/Laser
@onready var light: OmniLight3D = $Head/Light

var active := false
var _hp := 3.0
var _alive := true
var _state := "cool"
var _t := 0.0
var _layer := 1
var _base_y := 0.0
var _hover := 0.0
var _aim := Vector3.ZERO
var _eye_mat: StandardMaterial3D
var _laser_mat: StandardMaterial3D


func _ready() -> void:
	_layer = collision_layer
	_base_y = position.y
	_hover = randf() * TAU
	_eye_mat = (eye.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	eye.material_override = _eye_mat
	var laser_mesh: MeshInstance3D = laser.get_child(0)
	_laser_mat = (laser_mesh.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	laser_mesh.material_override = _laser_mat
	if golden:
		max_hp *= 2.0
		for part in ["Shell", "Ring", "Barrel"]:
			(head.get_node(part) as MeshInstance3D).material_override = GOLD_MAT
		_eye_mat.albedo_color = Color(1.0, 0.75, 0.2)
		_eye_mat.emission = Color(1.0, 0.7, 0.15)
		_laser_mat.albedo_color = Color(1.0, 0.75, 0.2, 0.7)
		light.light_color = Color(1.0, 0.75, 0.25)
		scale *= 1.18
	_hp = max_hp
	DETAILER.detail_turret(self, GOLD_MAT if golden else null)   # v1.4: más detalle visual
	laser.visible = false
	_t = randf_range(cooldown_min, cooldown_max) * 0.6
	_aim = global_position + Vector3(0, 0, 5)


## Los disparos y efectos van a la escena, no dentro del grupo de torretas.
func _world() -> Node:
	var scene := get_tree().current_scene
	return scene if scene != null else get_parent()


func set_active(value: bool) -> void:
	active = value
	if not value:
		_state = "cool"
		_t = randf_range(cooldown_min, cooldown_max) * 0.5
		laser.visible = false
		light.light_energy = 0.0


func is_alive() -> bool:
	return _alive


func hit(_point: Vector3, damage := 1.0) -> void:
	if not _alive:
		return
	_hp -= damage
	Sfx.play_at("hit", head.global_position, -4.0)
	head.scale = Vector3.ONE * 0.82
	if _hp <= 0.0:
		_break()


func _break() -> void:
	_alive = false
	collision_layer = 0
	visible = false
	laser.visible = false
	var fx: Node3D = BREAK_FX.instantiate()
	fx.set("golden", golden)
	_world().add_child(fx)
	fx.global_position = head.global_position
	Sfx.play_at("explosion_small", head.global_position, 2.0, 0.06, 10.0)
	destroyed_hazard.emit(self)
	await get_tree().create_timer(respawn_time, false).timeout
	if not is_inside_tree():
		return
	_hp = max_hp
	_alive = true
	visible = true
	collision_layer = _layer
	_state = "cool"
	_t = randf_range(cooldown_min, cooldown_max)
	head.scale = Vector3.ONE * 0.1


func _process(delta: float) -> void:
	if not _alive:
		return
	_hover += delta * 1.7
	position.y = _base_y + sin(_hover) * 0.12
	head.scale = head.scale.lerp(Vector3.ONE, 1.0 - exp(-10.0 * delta))
	var player = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var target: Vector3 = player.global_position + Vector3(0, 1.1, 0)
	if not active:
		head.rotate_y(delta * 0.4)
		return
	_aim = _aim.lerp(target, 1.0 - exp(-(4.0 if _state == "charge" else 2.5) * delta))
	if head.global_position.distance_to(_aim) > 0.2:
		head.look_at(_aim, Vector3.UP)
	match _state:
		"cool":
			_t -= delta
			if _t <= 0.0:
				_state = "charge"
				_t = 0.0
				laser.visible = true
				Sfx.play_at("charge", head.global_position, 3.0 if golden else -1.0, 0.0, 7.0)
		"charge":
			_t += delta
			var k := clampf(_t / charge_time, 0.0, 1.0)
			_eye_mat.emission_energy_multiplier = lerpf(1.5, 10.0, k)
			light.light_energy = k * 3.0
			_laser_mat.albedo_color.a = lerpf(0.15, 0.85, k)
			laser.visible = k < 0.75 or fmod(_t, 0.1) < 0.06
			laser.scale.z = maxf(muzzle.global_position.distance_to(_aim), 0.1)
			if _t >= charge_time:
				_fire()


func _fire() -> void:
	var shot: Node3D = SHOT.instantiate()
	_world().add_child(shot)
	shot.setup(muzzle.global_position, _aim, shot_speed, golden_power if golden else 1, self)
	Sfx.play_at("enemy_shot", muzzle.global_position, 2.0, 0.06, 9.0)
	_state = "cool"
	_t = randf_range(cooldown_min, cooldown_max)
	laser.visible = false
	light.light_energy = 0.0
	_eye_mat.emission_energy_multiplier = 1.5
	head.scale = Vector3(1.12, 1.12, 0.8)
