extends Control
## Selector de armas del HUD (abajo a la izquierda, escalado por el HUD): imagen del arma actual con flechas a los lados.
## Al cambiar de arma la imagen se desliza hacia ese lado, la flecha brilla y por un momento se ven
## el arma anterior y la siguiente. Los puntos de abajo dicen cuántas armas tienes y cuál llevas.
## Las imágenes salen de los modelos del juego (tools/weapon_icons_render.gd + tools/weapon_icons.py).

const UI := preload("res://scripts/ui/ui_style.gd")
const ICON_DIR := "res://ui/weapons/"
const ICON_SIZE := Vector2(216, 81)      ## los PNG son de 256 x 96
const ICON_Y := 46.0                     ## centro vertical de la imagen
const GHOST_X := 122.0                   ## distancia al centro de las armas de al lado
const GHOST_SCALE := 0.42
const SLIDE := 70.0                      ## px que recorre la imagen al cambiar
const SLIDE_TIME := 0.2
const NEIGHBORS_TIME := 1.3              ## s que se ven las armas de al lado tras cambiar
const HINT := "RUEDA · Q"
const ARROW_X := 130.0                   ## distancia de las flechas al centro

var energy := Color(0.38, 0.9, 1.0)     ## color de energía del arma (lo pone el HUD)
var hint := HINT                         ## v1.5: con control dice "LB · RB" / "L1 · R1"
var _icons := {}
var _owned: Array = []
var _current := ""
var _old := ""
var _dir := 1
var _t := 1.0
var _neighbors := 0.0
var _flash := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id in Game.WEAPON_ORDER:
		var path: String = ICON_DIR + id + ".png"
		if ResourceLoader.exists(path):
			_icons[id] = load(path)


## La llama el HUD cada cuadro con el arma equipada y las armas que tienes (en el orden del juego).
func set_weapon(id: String, owned: Array, energy_color: Color) -> void:
	if energy_color != energy:
		energy = energy_color
		queue_redraw()
	if owned != _owned:
		_owned = owned.duplicate()
		queue_redraw()
	if id == _current:
		return
	if _current != "" and _owned.size() > 1:
		var a := _owned.find(_current)
		var b := _owned.find(id)
		var n := _owned.size()
		if a >= 0 and b >= 0:
			_dir = 1 if b == (a + 1) % n else (-1 if a == (b + 1) % n else signi(b - a))
		_old = _current
		_t = 0.0
		_neighbors = NEIGHBORS_TIME
		_flash = 1.0
	_current = id
	queue_redraw()


func _process(delta: float) -> void:
	var busy := false
	if _t < 1.0:
		_t = minf(_t + delta / SLIDE_TIME, 1.0)
		busy = true
	if _neighbors > 0.0:
		_neighbors = maxf(_neighbors - delta, 0.0)
		busy = true
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 2.5, 0.0)
		busy = true
	if busy:
		queue_redraw()


func _draw() -> void:
	if _current == "":
		return
	var cx := size.x * 0.5
	var many := _owned.size() > 1
	var tint := energy.lerp(Color.WHITE, 0.3)
	var e := ease(_t, -2.2)   # entra rápido y frena

	# Armas de al lado (solo un momento después de cambiar)
	if many and _neighbors > 0.0:
		var ga := clampf(_neighbors / 0.4, 0.0, 1.0) * 0.32 * e
		var i := _owned.find(_current)
		var n := _owned.size()
		_draw_icon(_owned[(i - 1 + n) % n], Vector2(cx - GHOST_X, ICON_Y), GHOST_SCALE, Color(UI.DIM, ga))
		_draw_icon(_owned[(i + 1) % n], Vector2(cx + GHOST_X, ICON_Y), GHOST_SCALE, Color(UI.DIM, ga))

	# Base iluminada debajo del arma
	var base_a := 0.28 + 0.45 * _flash
	draw_line(Vector2(cx - 96, ICON_Y + 40), Vector2(cx + 96, ICON_Y + 40), Color(energy, base_a), 2.0, true)
	draw_line(Vector2(cx - 56, ICON_Y + 43), Vector2(cx + 56, ICON_Y + 43), Color(energy, base_a * 0.5), 1.0, true)

	# Arma anterior saliendo y la actual entrando
	if _t < 1.0 and _old != "":
		_draw_icon(_old, Vector2(cx - _dir * SLIDE * e, ICON_Y), 1.0, Color(tint, 1.0 - e))
	_draw_icon(_current, Vector2(cx + _dir * SLIDE * (1.0 - e), ICON_Y), 1.0, Color(tint, e))

	if many:
		# Flechas (la del lado al que cambiaste brilla)
		var left_c := UI.DIM.lerp(tint, _flash if _dir < 0 else 0.0)
		var right_c := UI.DIM.lerp(tint, _flash if _dir > 0 else 0.0)
		_chevron(Vector2(cx - ARROW_X, ICON_Y), -1, Color(left_c, 0.75 + 0.25 * (_flash if _dir < 0 else 0.0)))
		_chevron(Vector2(cx + ARROW_X, ICON_Y), 1, Color(right_c, 0.75 + 0.25 * (_flash if _dir > 0 else 0.0)))
		# Puntos: uno por arma que tienes; el tuyo más grande y del color de energía
		var step := 13.0
		var x0 := cx - step * (_owned.size() - 1) * 0.5
		for k in _owned.size():
			var p := Vector2(x0 + step * k, ICON_Y + 56)
			if _owned[k] == _current:
				draw_circle(p, 4.2, Color(0, 0, 0, 0.55))
				draw_circle(p, 3.4, tint)
			else:
				draw_circle(p, 2.6, Color(0, 0, 0, 0.45))
				draw_circle(p, 2.0, Color(UI.DIM, 0.6))
		# Pista pequeña de cómo cambiar
		var font: Font = UI.FONT
		var w := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var hp := Vector2(cx + ARROW_X + 6 - w, ICON_Y + 61)
		draw_string_outline(font, hp, hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, UI.OUTLINE)
		draw_string(font, hp, hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(UI.DIM, 0.8))


func _draw_icon(id: String, center: Vector2, scale_f: float, color: Color) -> void:
	var tex: Texture2D = _icons.get(id)
	if tex == null or color.a <= 0.01:
		return
	var s := ICON_SIZE * scale_f
	draw_texture_rect(tex, Rect2(center - s * 0.5, s), false, color)


## Flecha "‹" o "›" con contorno oscuro para que se lea sobre fondos claros.
func _chevron(at: Vector2, side: int, color: Color) -> void:
	var pts := PackedVector2Array([at + Vector2(-5 * side, -13), at + Vector2(5 * side, 0),
			at + Vector2(-5 * side, 13)])
	draw_polyline(pts, UI.OUTLINE, 6.0, true)
	draw_polyline(pts, color, 3.0, true)
