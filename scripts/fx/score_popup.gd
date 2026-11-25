extends Label3D
## Texto flotante "+100" que sube y se desvanece.


func setup(value: String, golden := false) -> void:
	text = value
	if golden:
		modulate = Color(2.6, 1.9, 0.4)
		font_size = 120
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "position:y", position.y + 1.0, 0.8).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, 0.8).set_delay(0.25)
	tween.chain().tween_callback(queue_free)
