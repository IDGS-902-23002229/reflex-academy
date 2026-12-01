extends Node
## Dash (Ctrl, carta "Impulsor lateral") y habilidad activa (C) de la Simulación Omega.
## Habilidades: Reflejo (cámara lenta 3 s), Pulso EMP (borra disparos y aturde), Torreta aliada.
## stop_all() devuelve el tiempo a la normalidad; también se llama al salir de la escena.

const CARDS := preload("res://scripts/omega/cards.gd")
const ALLY_TURRET := preload("res://scripts/omega/ally_turret.gd")
const DASH_SPEED := 22.0
const DASH_COOLDOWN := 1.2
const SLOWMO_SCALE := 0.35
const SLOWMO_SECONDS := 3.0
const EMP_RADIUS := 15.0

var _player: Node = null
var _cooldown := 0.0
var _dash_cooldown := 0.0
var _slowmo_left := 0.0


func setup(player: Node) -> void:
	_player = player
	if player.has_signal("dash_requested") and not player.dash_requested.is_connected(_on_dash):
		player.dash_requested.connect(_on_dash)
		player.ability_requested.connect(_use_ability)


func cooldown_left() -> float:
	return maxf(_cooldown, 0.0)


## Texto para el HUD: "[C] Reflejo LISTA" o "[C] Reflejo 12 s".
func status_text() -> String:
	if Run.ability == "":
		return ""
	var name: String = CARDS.ABILITIES[Run.ability]["name"]
	return "[C] %s %s" % [name, "LISTA" if _cooldown <= 0.0 else "%d s" % ceili(_cooldown)]


func reset() -> void:
	stop_all()
	_cooldown = 0.0
	_dash_cooldown = 0.0


func stop_all() -> void:
	_slowmo_left = 0.0
	Engine.time_scale = 1.0


func _exit_tree() -> void:
	stop_all()


func _process(delta: float) -> void:
	_cooldown -= delta
	_dash_cooldown -= delta
	if _slowmo_left > 0.0:
		# La cámara lenta se mide en segundos reales
		_slowmo_left -= delta / maxf(Engine.time_scale, 0.01)
		if _slowmo_left <= 0.0:
			stop_all()


func _on_dash(direction: Vector3) -> void:
	if not Run.active or Run.perk_stacks("dash") <= 0 or _dash_cooldown > 0.0 or _player == null:
		return
	if direction.length() < 0.01:
		return
	_dash_cooldown = DASH_COOLDOWN
	_player.velocity = direction.normalized() * DASH_SPEED + Vector3.UP * 2.0
	Sfx.play("jet", -2.0)


func _use_ability() -> void:
	if not Run.active or Run.ability == "" or _cooldown > 0.0:
		return
	_cooldown = float(CARDS.ABILITIES[Run.ability]["cooldown"])
	match Run.ability:
		"reflejo":
			Engine.time_scale = SLOWMO_SCALE
			_slowmo_left = SLOWMO_SECONDS
			Sfx.play("charge", -2.0, 0.0)
		"emp":
			for p in get_tree().get_nodes_in_group("projectiles"):
				p.queue_free()
			var center: Vector3 = _player.global_position if _player != null else Vector3.ZERO
			for e in get_tree().get_nodes_in_group("hazards"):
				if e is Node3D and e.has_method("slow") and (e as Node3D).global_position.distance_to(center) <= EMP_RADIUS:
					e.slow(0.2, 1.5)
			Sfx.play("deflect", 0.0, 0.0)
		"torreta":
			var turret: Node3D = ALLY_TURRET.new()
			get_tree().current_scene.add_child(turret)
			var origin: Vector3 = _player.global_position if _player != null else Vector3.ZERO
			var forward := Vector3.FORWARD
			if _player != null and _player.get("cam_yaw") != null:
				forward = -(_player.cam_yaw as Node3D).global_transform.basis.z
			forward.y = 0.0
			turret.global_position = origin + forward.normalized() * 2.0
			Sfx.play("pad_launch", -4.0)
