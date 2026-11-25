extends Node3D
## Consola de una sala: al presionar E inicia (o reinicia) la prueba.

signal activated

@onready var screen: Label3D = $Screen
@onready var trigger: Area3D = $Trigger

var prompt := "[E]  INICIAR PRUEBA"
var enabled := true


func _ready() -> void:
	trigger.body_entered.connect(_on_body_entered)
	trigger.body_exited.connect(_on_body_exited)


func interact() -> void:
	if not enabled:
		return
	Sfx.play("ui_select")
	activated.emit()


func set_screen(text: String) -> void:
	screen.text = text


func set_prompt(text: String, is_enabled: bool) -> void:
	prompt = text
	enabled = is_enabled
	if Game.current_interactable == self:
		Game.set_interactable(self, prompt if enabled else "")


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and enabled:
		Game.set_interactable(self, prompt)


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		Game.clear_interactable(self)
