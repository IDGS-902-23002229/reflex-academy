extends CanvasLayer
## Cuadro de diálogo de ARIA (Autoload "Dialogue").
##
## Dialogue.say(["Línea 1", "Línea 2"])          -> bloquea al jugador y avanza con E
## Dialogue.say(["Comentario"], false)            -> no bloquea y avanza solo
## await Dialogue.finished                        -> esperar a que termine

signal finished
signal line_started(text: String)

const CHARS_PER_SECOND := 55.0

@onready var panel: Control = $Panel
@onready var name_label: Label = $Panel/Margin/HBox/VBox/Name
@onready var text_label: Label = $Panel/Margin/HBox/VBox/Text
@onready var hint_label: Label = $Panel/Margin/HBox/VBox/Hint

var _lines: PackedStringArray = []
var _index := 0
var _active := false
var _blocking := true
var _typing := false
var _auto_timer := 0.0


func _ready() -> void:
	panel.visible = false


func is_active() -> bool:
	return _active


func is_blocking() -> bool:
	return _active and _blocking


func say(lines: PackedStringArray, blocking := true, speaker := "ARIA") -> void:
	if lines.is_empty():
		return
	if _active and _blocking:
		Game.input_locked = false
	_lines = lines
	_index = 0
	_active = true
	_blocking = blocking
	name_label.text = speaker
	if blocking:
		Game.input_locked = true
	panel.visible = true
	_show_line()


## Avanza a la siguiente línea (también lo usa el botón E).
func advance() -> void:
	if not _active:
		return
	if _typing:
		text_label.visible_ratio = 1.0
		_typing = false
		return
	_index += 1
	if _index >= _lines.size():
		_end()
	else:
		_show_line()


func skip_all() -> void:
	if _active:
		_end()


## Oculta el diálogo sin avisar a nadie (se usa al cambiar de escena).
func clear() -> void:
	if _active and _blocking:
		Game.input_locked = false
	_active = false
	_typing = false
	panel.visible = false


func _show_line() -> void:
	var text := _lines[_index]
	text_label.text = text
	text_label.visible_ratio = 0.0
	_typing = true
	hint_label.text = Pad.fix_text("[E] continuar") if _blocking else ""
	_auto_timer = clampf(text.length() * 0.06, 2.6, 6.0)
	Sfx.play("blip", -6.0, 0.15)
	line_started.emit(text)


func _end() -> void:
	_active = false
	_typing = false
	panel.visible = false
	if _blocking:
		Game.input_locked = false
	finished.emit()


func _process(delta: float) -> void:
	if _active and _blocking:
		hint_label.text = Pad.fix_text("[E] continuar")   # v1.5: cambia si tomas el control
	if not _active:
		return
	if _typing:
		var total := maxf(float(text_label.text.length()), 1.0)
		text_label.visible_ratio = minf(text_label.visible_ratio + delta * CHARS_PER_SECOND / total, 1.0)
		if text_label.visible_ratio >= 1.0:
			_typing = false
	elif not _blocking:
		_auto_timer -= delta
		if _auto_timer <= 0.0:
			advance()


func _unhandled_input(event: InputEvent) -> void:
	if is_blocking() and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		advance()
