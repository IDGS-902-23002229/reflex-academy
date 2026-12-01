extends StaticBody3D
## Diana de entrenamiento.
## - Se rompe al recibir "hits_to_destroy" de daño (un disparo de blaster = 1) y avisa con destroyed.
## - Puede moverse de lado a lado (tracking), durar poco (reflejos) o ser dorada.
## - Con respawn_time > 0 reaparece sola (práctica libre del patio).

signal destroyed(target: Node3D, points: int)
signal expired(target: Node3D)

const BREAK_FX := preload("res://scenes/fx/target_break.tscn")
const POPUP := preload("res://scenes/fx/score_popup.tscn")
const GOLD_MAT := preload("res://materials/gold.tres")

@export var points: int = 100
@export var hits_to_destroy: float = 1.0
@export var lifetime: float = 0.0          ## 0 = no desaparece sola
@export var golden: bool = false
@export var respawn_time: float = 0.0      ## > 0: reaparece en el mismo lugar
@export var free_practice: bool = false    ## cuenta para la práctica libre del patio
@export var credit_value: int = 0          ## > 0: da créditos al romperla (galería del patio)
@export var xp_value: int = 0
@export var move_distance: float = 0.0     ## recorrido lateral en metros
@export var move_speed: float = 0.0        ## velocidad del vaivén
@export var bob_height: float = 0.2
@export var bob_speed: float = 1.6

@onready var visual: Node3D = $Visual

var _hp := 1.0
var _alive := true
var _age := 0.0
var _phase := 0.0
var _move_phase := 0.0
var _spin := 0.0
var _origin := Vector3.ZERO
var _layer := 1


func _ready() -> void:
	_hp = float(hits_to_destroy)
	_origin = position
	_layer = collision_layer
	_phase = randf() * TAU
	_move_phase = randf() * TAU
	if golden:
		points = maxi(points, 500)
		for node in visual.find_children("*", "MeshInstance3D", true, false):
			if node.name.begins_with("Ring") or node.name == "Back" or node.name == "Frame":
				(node as MeshInstance3D).material_override = GOLD_MAT
	_pop_in()


func is_alive() -> bool:
	return _alive


func hit(_point: Vector3, damage := 1.0) -> void:
	if not _alive:
		return
	_hp -= damage
	Sfx.play("hit", -4.0)
	_spin = TAU * 0.5
	visual.scale = Vector3.ONE * 0.8
	if _hp <= 0:
		_break()


func _break() -> void:
	_alive = false
	var fx: Node3D = BREAK_FX.instantiate()
	fx.set("golden", golden)
	get_parent().add_child(fx)
	fx.global_position = global_position + Vector3(0, visual.position.y, 0)
	var popup: Node3D = POPUP.instantiate()
	get_parent().add_child(popup)
	popup.global_position = fx.global_position + Vector3(0, 0.9, 0)
	if credit_value > 0:
		popup.call("setup", "+%d ◈" % credit_value, golden)
		Game.add_rewards(credit_value, xp_value, false)
	else:
		popup.call("setup", "+%d" % points, golden)
	Sfx.play_at("golden" if golden else "break", global_position, 1.0, 0.06, 10.0)
	if free_practice:
		Game.free_practice_hits += 1
	destroyed.emit(self, points)
	if respawn_time > 0.0:
		visible = false
		collision_layer = 0
		await get_tree().create_timer(respawn_time).timeout
		if not is_inside_tree():
			return
		_hp = float(hits_to_destroy)
		_alive = true
		_age = 0.0
		visible = true
		collision_layer = _layer
		_pop_in()
	else:
		queue_free()


func _pop_in() -> void:
	visual.scale = Vector3.ONE * 0.05
	var tween := create_tween()
	tween.tween_property(visual, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_phase += delta * bob_speed
	_spin = move_toward(_spin, 0.0, delta * TAU * 2.5)
	visual.position.y = sin(_phase) * bob_height
	visual.rotation.z = sin(_phase * 0.5) * 0.06
	visual.rotation.y = _spin
	if _alive:
		visual.scale = visual.scale.lerp(Vector3.ONE, 1.0 - exp(-10.0 * delta))
	if move_distance > 0.0:
		_move_phase += delta * move_speed
		position.x = _origin.x + sin(_move_phase) * move_distance
	if lifetime > 0.0 and _alive:
		_age += delta
		if _age >= lifetime:
			_expire()


func _expire() -> void:
	_alive = false
	collision_layer = 0
	expired.emit(self)
	var tween := create_tween()
	tween.tween_property(visual, "scale", Vector3.ONE * 0.01, 0.12)
	tween.tween_callback(queue_free)
