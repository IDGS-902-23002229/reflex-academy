extends Node3D
## Portal Omega: la entrada al nivel secreto, sobre la plataforma elevada del patio.
## Está sellado hasta que tengas TODAS las armas y mejoras al nivel máximo.

const MAT_LOCKED := preload("res://materials/neon_red.tres")
const MAT_OPEN := preload("res://materials/neon_magenta.tres")

@onready var frame_mesh: MeshInstance3D = $Frame
@onready var disk: MeshInstance3D = $Disk
@onready var title: Label3D = $Title
@onready var status: Label3D = $Status
@onready var trigger: Area3D = $Trigger
@onready var light: OmniLight3D = $Light
@onready var sparks: CPUParticles3D = $Sparks

var _opening := false


func _ready() -> void:
	trigger.body_entered.connect(_on_body_entered)
	trigger.body_exited.connect(_on_body_exited)
	Game.inventory_changed.connect(refresh)
	Game.progress_changed.connect(refresh)
	refresh()


func refresh() -> void:
	var open := Game.secret_unlocked()
	frame_mesh.material_override = MAT_OPEN if open else MAT_LOCKED
	disk.visible = open
	sparks.emitting = open
	light.light_color = Color(1.0, 0.3, 0.85) if open else Color(1.0, 0.15, 0.1)
	light.light_energy = 3.0 if open else 0.6
	title.text = "SIMULACIÓN OMEGA" if open else "? ? ?"
	if open:
		status.text = "ACCESO CONCEDIDO" + ("   ·   RÉCORD: RONDA %d" % Game.secret_best_round if Game.secret_best_round > 0 else "")
	else:
		var c := Game.completion()
		status.text = "SEÑAL CIFRADA  ·  EQUIPO %d / %d" % [c.x, c.y]


func prompt_text() -> String:
	if Game.secret_unlocked():
		return "[E]  ENTRAR A LA SIMULACIÓN OMEGA"
	return "ACCESO DENEGADO  ·  lleva todas las armas y mejoras al máximo"


func interact() -> void:
	if _opening:
		return
	if not Game.secret_unlocked():
		Sfx.play("deny")
		Dialogue.say(["Este portal no responde. Su cifrado solo cede ante un equipo completo: todas las armas y mejoras al máximo."], false)
		return
	_opening = true
	Sfx.play("pad_launch")
	var tween := create_tween()
	tween.tween_property(disk, "scale", Vector3(1.4, 1.0, 1.4), 0.4)
	await tween.finished
	Game.enter_secret()


func _process(delta: float) -> void:
	frame_mesh.rotate_object_local(Vector3.UP, delta * (0.8 if disk.visible else 0.1))


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		Game.set_interactable(self, prompt_text())


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		Game.clear_interactable(self)
