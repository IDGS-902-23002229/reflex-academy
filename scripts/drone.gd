extends StaticBody3D
## Dron del patio que patrulla siguiendo una curva (figura de ocho).
## Es un objetivo extra: si lo derribas te da créditos y experiencia, y reaparece después.

@export var center: Vector3 = Vector3.ZERO
@export var radius: Vector2 = Vector2(18, 10)
@export var speed: float = 0.12
@export var phase: float = 0.0
@export var max_hp: float = 3.0
@export var credit_value: int = 40
@export var xp_value: int = 30
@export var respawn_time: float = 25.0

const EXPLOSION := preload("res://scenes/fx/explosion.tscn")
const POPUP := preload("res://scenes/fx/score_popup.tscn")

var _t := 0.0
var _hp := 3.0
var _alive := true
var _layer := 1


func _ready() -> void:
	_t = phase
	_hp = max_hp
	_layer = collision_layer


func is_alive() -> bool:
	return _alive


func hit(_point: Vector3, damage := 1.0) -> void:
	if not _alive:
		return
	_hp -= damage
	Sfx.play_at("hit", global_position, -3.0)
	if _hp <= 0.0:
		_destroy()


func _destroy() -> void:
	_alive = false
	collision_layer = 0
	visible = false
	var fx: Node3D = EXPLOSION.instantiate()
	fx.set("size", 0.6)
	get_parent().add_child(fx)
	fx.global_position = global_position
	var popup: Node3D = POPUP.instantiate()
	get_parent().add_child(popup)
	popup.global_position = global_position + Vector3(0, 1.0, 0)
	popup.call("setup", "+%d ◈" % credit_value, true)
	Sfx.play_at("explosion_small", global_position, 0.0, 0.06, 10.0)
	Game.add_rewards(credit_value, xp_value, false)
	await get_tree().create_timer(respawn_time, false).timeout
	if not is_inside_tree():
		return
	_hp = max_hp
	_alive = true
	visible = true
	collision_layer = _layer


func _process(delta: float) -> void:
	_t += delta * speed
	var p := center + Vector3(sin(_t) * radius.x, sin(_t * 3.1) * 0.6, sin(_t * 2.0) * radius.y)
	var dir := p - global_position
	global_position = p
	if dir.length() > 0.001:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 0.1)
	rotation.z = sin(_t * 2.0) * 0.15
