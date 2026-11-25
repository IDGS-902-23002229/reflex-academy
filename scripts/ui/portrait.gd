extends Control
## Retrato de ARIA dibujado con código (círculos y visor brillante).

var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 2.0
	var cyan := Color(0.3, 0.9, 1.0)
	draw_circle(c, r, Color(0.02, 0.08, 0.12, 0.95))
	draw_arc(c, r, 0.0, TAU, 48, cyan, 2.0, true)
	draw_arc(c, r - 6.0, _t * 1.5, _t * 1.5 + PI * 1.2, 32, Color(1.0, 0.55, 0.15, 0.9), 2.0, true)
	# cabeza y hombros
	draw_circle(c + Vector2(0, -6), r * 0.36, Color(0.25, 0.8, 1.0, 0.35))
	draw_arc(c + Vector2(0, -6), r * 0.36, 0.0, TAU, 32, cyan, 1.5, true)
	draw_arc(c + Vector2(0, r * 0.75), r * 0.62, PI * 1.12, PI * 1.88, 32, cyan, 2.0, true)
	# visor (parpadea cuando habla)
	var glow := 0.7 + 0.3 * sin(_t * (16.0 if Dialogue.is_active() else 2.0))
	draw_rect(Rect2(c + Vector2(-r * 0.26, -8), Vector2(r * 0.52, 4)), Color(0.5, 1.0, 1.0, glow))
