extends Node3D
## Puerta de una sala de prueba.
## En el patio lleva a una sala (si ya está desbloqueada).
## Dentro de una sala (is_exit = true) regresa al patio.

const MAT_LOCKED := preload("res://materials/neon_red.tres")
const MAT_OPEN := preload("res://materials/neon_cyan.tres")
const MAT_DONE := preload("res://materials/neon_green.tres")

@export var room_id: String = "precision"
@export var is_exit: bool = false

@onready var panel_l: Node3D = $PanelL
@onready var panel_r: Node3D = $PanelR
@onready var status_light: MeshInstance3D = $StatusLight
@onready var title: Label3D = $Title
@onready var status: Label3D = $Status
@onready var trigger: Area3D = $Trigger

## Si no está vacío, la puerta no abre y ARIA dice este mensaje.
var locked_reason := "":
	set(value):
		locked_reason = value
		_refresh_prompt()

var _opening := false


func _ready() -> void:
	trigger.body_entered.connect(_on_body_entered)
	trigger.body_exited.connect(_on_body_exited)
	refresh()


func refresh() -> void:
	if is_exit:
		title.text = "PATIO DE LA\nACADEMIA"
		status.text = "SALIDA"
		status_light.material_override = MAT_OPEN
		return
	var info: Dictionary = Game.ROOMS[room_id]
	title.text = String(info["title"]).replace(" · ", "\n")
	if Game.passed.has(room_id):
		var record: Dictionary = Game.best.get(room_id, {})
		status.text = "APROBADA  %s  ·  %d pts" % [Game.stars_text(Game.stars(room_id)), int(record.get("score", 0))]
		status_light.material_override = MAT_DONE
	elif Game.is_unlocked(room_id):
		status.text = "DISPONIBLE"
		status_light.material_override = MAT_OPEN
	else:
		status.text = "BLOQUEADA"
		status_light.material_override = MAT_LOCKED


func prompt_text() -> String:
	if is_exit:
		return locked_reason if locked_reason != "" else "[E]  VOLVER AL PATIO"
	if Game.is_unlocked(room_id):
		return "[E]  ENTRAR A LA %s" % Game.ROOMS[room_id]["title"]
	return "BLOQUEADA  ·  primero aprueba la %s" % Game.ROOMS[Game.ROOMS[room_id]["requires"]]["short"]


func interact() -> void:
	if _opening:
		return
	if is_exit:
		if locked_reason != "":
			Sfx.play("deny")
			return
		_open_and(Game.return_to_hub)
	elif Game.is_unlocked(room_id):
		_open_and(Game.enter_room.bind(room_id))
	else:
		Sfx.play("deny")
		var req: String = Game.ROOMS[room_id]["requires"]
		Dialogue.say(["Esa sala sigue bloqueada. Primero aprueba la %s." % Game.ROOMS[req]["short"]], false)


func _open_and(callback: Callable) -> void:
	_opening = true
	Sfx.play_at("door", global_position, 2.0, 0.04, 6.0)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(panel_l, "position:x", panel_l.position.x - 1.5, 0.55).set_ease(Tween.EASE_OUT)
	tween.tween_property(panel_r, "position:x", panel_r.position.x + 1.5, 0.55).set_ease(Tween.EASE_OUT)
	await tween.finished
	callback.call()


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		Game.set_interactable(self, prompt_text())


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		Game.clear_interactable(self)


func _refresh_prompt() -> void:
	if Game.current_interactable == self:
		Game.set_interactable(self, prompt_text())
