extends Control
## Radar de la Simulación Omega (estilo Halo), abajo a la izquierda.
## Gira con la vista: arriba es hacia donde miras. Alcance de 30 m; lo que está más lejos se dibuja
## pegado al borde. Enemigo rojo, dorado en oro, élite del color de su prefijo, jefe grande magenta.
## Una flechita ▲/▼ indica si el enemigo está más de 4 m arriba o abajo de ti.

const ELITES := preload("res://scripts/omega/elites.gd")
const RANGE := 30.0
const SIZE := 180.0
const HEIGHT_MARK := 4.0
const EYE := Vector3(0, 1.6, 0)
const SWEEP_SECONDS := 2.0

const COLOR_BG := Color(0.0, 0.05, 0.1, 0.55)
const COLOR_LINE := Color(0.35, 0.9, 1.0, 0.55)
const COLOR_ENEMY := Color(1.0, 0.25, 0.25)
const COLOR_GOLDEN := Color(1.0, 0.75, 0.2)
const COLOR_BOSS := Color(1.0, 0.25, 0.75)
const COLOR_OBJECTIVE := Color(0.2, 0.9, 0.8)

var player: Node3D = null
var yaw_node: Node3D = null     ## nodo cuyo giro en Y es hacia donde mira el jugador (player.cam_yaw)
var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = 24.0
	offset_right = 24.0 + SIZE
	offset_top = -54.0 - SIZE
	offset_bottom = -54.0


## Dónde va un objetivo en el radar. pos se mide desde el centro (y negativa = adelante).
static func project(player_pos: Vector3, yaw: float, target: Vector3, radius_px: float,
		range_m := RANGE) -> Dictionary:
	var rel := target - player_pos
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var pos := Vector2(rel.dot(right), -rel.dot(forward)) * (radius_px / range_m)
	var edge := pos.length() > radius_px
	if edge:
		pos = pos.normalized() * radius_px
	var height := 0
	if rel.y > HEIGHT_MARK:
		height = 1
	elif rel.y < -HEIGHT_MARK:
		height = -1
	return {"pos": pos, "edge": edge, "height": height}


## Un punto por cada enemigo vivo: {pos, edge, height, color, size, node}.
func blips() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if player == null or not is_instance_valid(player):
		return list
	var yaw := yaw_node.global_rotation.y if yaw_node != null else player.global_rotation.y
	var eye := player.global_position + EYE
	for n in get_tree().get_nodes_in_group("hazards"):
		if not (n is Node3D) or not n.has_method("hit"):
			continue
		if n.has_method("is_alive") and not n.is_alive():
			continue
		var b := project(eye, yaw, (n as Node3D).global_position, SIZE * 0.5 - 6.0)
		var color := COLOR_ENEMY
		var size := 4.0
		if n.is_in_group("boss"):
			color = COLOR_BOSS
			size = 8.0
		elif n.has_meta("elite"):
			color = ELITES.PREFIXES[n.get_meta("elite")]["color"]
			size = 5.0
		elif n.get("golden"):
			color = COLOR_GOLDEN
		b["color"] = color
		b["size"] = size
		b["node"] = n
		list.append(b)
	# Objetivos (zona a defender): anillo turquesa
	for n in get_tree().get_nodes_in_group("objective"):
		if n is Node3D:
			var o := project(eye, yaw, (n as Node3D).global_position, SIZE * 0.5 - 6.0)
			o["color"] = COLOR_OBJECTIVE
			o["size"] = 7.0
			o["node"] = n
			o["ring"] = true
			list.append(o)
	return list


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var c := Vector2(SIZE, SIZE) * 0.5
	var r := SIZE * 0.5
	draw_circle(c, r, COLOR_BG)
	draw_arc(c, r - 1.0, 0.0, TAU, 64, COLOR_LINE, 2.0, true)
	draw_arc(c, r * 0.66, 0.0, TAU, 48, Color(COLOR_LINE, 0.25), 1.0, true)
	draw_arc(c, r * 0.33, 0.0, TAU, 32, Color(COLOR_LINE, 0.25), 1.0, true)
	# Barrido tipo sonar
	var angle := fmod(_time / SWEEP_SECONDS, 1.0) * TAU - PI * 0.5
	draw_line(c, c + Vector2(cos(angle), sin(angle)) * (r - 2.0), Color(COLOR_LINE, 0.8), 2.0, true)
	for b in blips():
		var p: Vector2 = c + b["pos"]
		var col: Color = b["color"]
		var s: float = b["size"]
		if b.get("size", 4.0) >= 8.0:
			col.a = 0.6 + 0.4 * sin(_time * 8.0)   # el jefe parpadea
		if b["edge"] or b.get("ring", false):
			draw_arc(p, s, 0.0, TAU, 16, col, 2.0, true)
		else:
			draw_circle(p, s, col)
		if b["height"] != 0:
			var dir := -1.0 if b["height"] > 0 else 1.0
			var tip := p + Vector2(0, dir * (s + 7.0))
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-4, -dir * 5.0),
					tip + Vector2(4, -dir * 5.0)]), col)
	# Tú: flecha al centro apuntando hacia arriba (hacia donde miras)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(-6, 6), c + Vector2(6, 6)]),
			Color(0.6, 1.0, 1.0))
