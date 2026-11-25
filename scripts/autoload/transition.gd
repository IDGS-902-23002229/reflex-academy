extends CanvasLayer
## Fundido a negro entre escenas (Autoload "Transition").

@onready var rect: ColorRect = $Fade

var _busy := false
var _pending := ""   ## si piden otro cambio durante el fundido, se hace al terminar


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rect.color.a = 1.0
	fade(0.0, 0.6)


func change_scene(path: String) -> void:
	if _busy:
		_pending = path
		return
	_busy = true
	await fade(1.0, 0.35)
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	await fade(0.0, 0.5)
	_busy = false
	if _pending != "":
		var next := _pending
		_pending = ""
		change_scene(next)


func fade(alpha: float, time: float) -> void:
	var tween := create_tween()
	tween.tween_property(rect, "color:a", alpha, time)
	await tween.finished
