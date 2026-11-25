extends Control
## Mira dinámica: se abre al moverse o saltar, se cierra al apuntar
## y muestra un hitmarker (X) al acertar: blanco = impacto, rojo = destruida, dorado = dorada.

@export var color: Color = Color(0.55, 1.0, 1.0, 0.95)

const HIT_COLORS := [Color(1, 1, 1, 1), Color(1.0, 0.35, 0.3, 1), Color(1.0, 0.82, 0.25, 1)]

var _spread := 0.0
var _hit_timer := 0.0
var _hit_kind := 0


func _ready() -> void:
	add_to_group("crosshair")


func show_hit(kind: int) -> void:
	_hit_kind = kind
	_hit_timer = 0.22 if kind > 0 else 0.14


func _process(delta: float) -> void:
	var target := 0.0
	var p = get_tree().get_first_node_in_group("player")
	if p != null:
		var v: Vector3 = p.velocity
		target = Vector2(v.x, v.z).length() * 0.9 + absf(v.y) * 0.4
		if p.aiming:
			target *= 0.3
	_spread = lerpf(_spread, target, 1.0 - exp(-12.0 * delta))
	_hit_timer = maxf(_hit_timer - delta, 0.0)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var shadow := Color(0, 0, 0, 0.45)
	var gap := 5.0 + _spread
	var length := 9.0
	for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		draw_line(c + d * gap + Vector2.ONE, c + d * (gap + length) + Vector2.ONE, shadow, 3.0)
		draw_line(c + d * gap, c + d * (gap + length), color, 2.0, true)
	draw_circle(c, 2.0, color)
	if _hit_timer > 0.0:
		var col: Color = HIT_COLORS[_hit_kind]
		col.a = clampf(_hit_timer / 0.14, 0.0, 1.0)
		var inner := 7.0
		var outer := 15.0 + (5.0 if _hit_kind > 0 else 0.0)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var n: Vector2 = d.normalized()
			draw_line(c + n * inner, c + n * outer, Color(0, 0, 0, col.a * 0.5), 4.0)
			draw_line(c + n * inner, c + n * outer, col, 2.5, true)
