extends Control
## v1.4: barra de vidas por segmentos (abajo a la izquierda), estilo escudo de casco.
## Cian = vidas, gris = perdidas; con una sola vida la barra se pone roja y parpadea.
## Al perder una vida el segmento se apaga con un destello. Solo aparece en las pruebas y en Omega.

const UI := preload("res://scripts/ui/ui_style.gd")
const SEG_W := 30.0
const SEG_H := 12.0
const GAP := 5.0

var lives := 0
var max_lives := 0
var _flash := 0.0
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = 24.0
	offset_right = 24.0 + 320.0
	offset_top = -96.0
	offset_bottom = -54.0
	visible = false


func set_lives(value: int, max_value: int) -> void:
	if value < lives:
		_flash = 1.0
	lives = value
	max_lives = max_value
	visible = max_value > 0


func _process(delta: float) -> void:
	_t += delta
	_flash = move_toward(_flash, 0.0, delta * 2.5)
	if visible:
		queue_redraw()


func _draw() -> void:
	if max_lives <= 0:
		return
	var critical := lives == 1 and max_lives > 1
	var on := UI.DANGER if critical else UI.INFO
	if critical:
		on.a = 0.65 + 0.35 * sin(_t * 7.0)
	draw_string(UI.FONT, Vector2(0, 14), "ESCUDO", HORIZONTAL_ALIGNMENT_LEFT, -1, UI.XS, Color(UI.DIM, 0.9))
	draw_string(UI.FONT, Vector2(64, 14), "%d / %d" % [lives, max_lives], HORIZONTAL_ALIGNMENT_LEFT, -1, UI.XS,
			on if lives > 0 else UI.DANGER)
	var y := 22.0
	for i in max_lives:
		var x := i * (SEG_W + GAP)
		# segmento inclinado (paralelogramo)
		var pts := PackedVector2Array([Vector2(x + 4, y), Vector2(x + SEG_W + 4, y), Vector2(x + SEG_W, y + SEG_H),
				Vector2(x, y + SEG_H)])
		draw_colored_polygon(pts, Color(0, 0.03, 0.06, 0.7))
		if i < lives:
			var inner := PackedVector2Array([pts[0] + Vector2(1, 2), pts[1] + Vector2(-1, 2), pts[2] + Vector2(-1, -2),
					pts[3] + Vector2(1, -2)])
			draw_colored_polygon(inner, on)
		elif i == lives and _flash > 0.0:
			draw_colored_polygon(pts, Color(1, 1, 1, _flash * 0.8))
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, Color(on, 0.5) if i < lives else Color(UI.DIM, 0.35), 1.0, true)
