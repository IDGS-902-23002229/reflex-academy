extends Control
## Minimapa / radar estilo Halo (v1.3 Ángel; v1.4 minimapa en todas las escenas).
## Arriba a la derecha. Gira con la vista: arriba es hacia donde miras. Alcance de 30 m en Omega
## (38 m en el patio y las salas); lo que está más lejos se dibuja pegado al borde.
## - Estructuras: paredes, columnas y plataformas de la escena, muy tenues.
## - Puntos importantes (grupo "map_poi", meta "poi" = {icon, color}): armería, puertas, portal, consolas.
## - Enemigos: rojo, dorado en oro, élite del color de su prefijo, jefe grande magenta (parpadea).
##   Una flechita ▲/▼ indica si está más de 4 m arriba o abajo de ti.
## - Disparos enemigos: puntitos naranjas. Zona a defender: anillo turquesa.

const ELITES := preload("res://scripts/omega/elites.gd")
const UI := preload("res://scripts/ui/ui_style.gd")
const RANGE := 30.0
const SIZE := 190.0
const HEIGHT_MARK := 4.0
const EYE := Vector3(0, 1.6, 0)
const SWEEP_SECONDS := 2.0

const COLOR_BG := Color(0.0, 0.04, 0.08, 0.58)
const COLOR_LINE := Color(0.35, 0.9, 1.0, 0.55)
const COLOR_WALL := Color(0.55, 0.85, 1.0, 0.13)
const COLOR_WALL_LINE := Color(0.6, 0.9, 1.0, 0.3)
const COLOR_ENEMY := Color(1.0, 0.25, 0.25)
const COLOR_GOLDEN := Color(1.0, 0.75, 0.2)
const COLOR_BOSS := Color(1.0, 0.25, 0.75)
const COLOR_OBJECTIVE := Color(0.2, 0.9, 0.8)
const COLOR_SHOT := Color(1.0, 0.6, 0.2, 0.85)

var player: Node3D = null
var yaw_node: Node3D = null     ## nodo cuyo giro en Y es hacia donde mira el jugador (player.cam_yaw)
var range_m := RANGE
var show_sweep := true
var _time := 0.0
var _walls: Array[PackedVector2Array] = []   ## polígonos XZ (mundo) de las estructuras
var _circle := PackedVector2Array()
var _scanned := false


func _ready() -> void:
	add_to_group("minimap")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -24.0 - SIZE
	offset_right = -24.0
	offset_top = 22.0
	offset_bottom = 22.0 + SIZE
	var r := SIZE * 0.5 - 2.0
	for i in 40:
		var a := i * TAU / 40.0
		_circle.append(Vector2(cos(a), sin(a)) * r)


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


func _yaw() -> float:
	return yaw_node.global_rotation.y if yaw_node != null else player.global_rotation.y


## Un punto por cada enemigo vivo: {pos, edge, height, color, size, node}.
func blips() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if player == null or not is_instance_valid(player):
		return list
	var yaw := _yaw()
	var eye := player.global_position + EYE
	for n in get_tree().get_nodes_in_group("hazards"):
		if not (n is Node3D) or not n.has_method("hit"):
			continue
		if n.has_method("is_alive") and not n.is_alive():
			continue
		var b := project(eye, yaw, (n as Node3D).global_position, SIZE * 0.5 - 6.0, range_m)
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
			var o := project(eye, yaw, (n as Node3D).global_position, SIZE * 0.5 - 6.0, range_m)
			o["color"] = COLOR_OBJECTIVE
			o["size"] = 7.0
			o["node"] = n
			o["ring"] = true
			list.append(o)
	return list


# ------------------------------------------------------------------ ESTRUCTURAS
## Junta las paredes, columnas y plataformas de la escena (una sola vez).
func scan_structures() -> void:
	_walls.clear()
	_scanned = true
	var scene := get_tree().current_scene
	if scene == null:
		return
	for n in scene.find_children("*", "CSGShape3D", true, false):
		if n is CSGBox3D and (n as CSGBox3D).is_visible_in_tree():
			_add_box((n as CSGBox3D).global_transform, (n as CSGBox3D).size)
		elif n is CSGCylinder3D and (n as CSGCylinder3D).is_visible_in_tree():
			var c := n as CSGCylinder3D
			_add_cylinder(c.global_transform, c.radius, c.height)
	for n in scene.find_children("*", "CollisionShape3D", true, false):
		var cs := n as CollisionShape3D
		var body := cs.get_parent()
		if not (body is StaticBody3D) or cs.shape == null:
			continue
		if body.is_in_group("hazards") or body.is_in_group("targets") or body.is_in_group("bonus") \
				or body.is_in_group("player"):
			continue
		if cs.shape is BoxShape3D:
			_add_box(cs.global_transform, (cs.shape as BoxShape3D).size)
		elif cs.shape is CylinderShape3D:
			_add_cylinder(cs.global_transform, (cs.shape as CylinderShape3D).radius,
					(cs.shape as CylinderShape3D).height)


func _add_box(xf: Transform3D, size: Vector3) -> void:
	var h := size * 0.5
	var ys := []
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				ys.append((xf * Vector3(h.x * sx, h.y * sy, h.z * sz)).y)
	var top: float = ys.max()
	var bottom: float = ys.min()
	if top < 0.35 or bottom > 7.5 or size.x * size.z > 1600.0:
		return   # piso, techo o cielo: no son estructuras
	var poly := PackedVector2Array()
	for c in [Vector3(-h.x, 0, -h.z), Vector3(h.x, 0, -h.z), Vector3(h.x, 0, h.z), Vector3(-h.x, 0, h.z)]:
		var w: Vector3 = xf * (c as Vector3)
		poly.append(Vector2(w.x, w.z))
	_walls.append(poly)


func _add_cylinder(xf: Transform3D, radius: float, height: float) -> void:
	var top := xf.origin.y + height * 0.5
	var bottom := xf.origin.y - height * 0.5
	if top < 0.35 or bottom > 7.5 or radius > 20.0:
		return
	var poly := PackedVector2Array()
	for i in 10:
		var a := i * TAU / 10.0
		var w := xf * Vector3(cos(a) * radius, 0, sin(a) * radius)
		poly.append(Vector2(w.x, w.z))
	_walls.append(poly)


# ------------------------------------------------------------------ DIBUJO
func _process(delta: float) -> void:
	_time += delta
	if not _scanned and _time > 0.4:
		scan_structures()
	queue_redraw()


func _to_map(p: Vector2, me: Vector3, yaw: float, scale_px: float) -> Vector2:
	var rel := Vector2(p.x - me.x, p.y - me.z)
	var right := Vector2(cos(yaw), -sin(yaw))
	var forward := Vector2(-sin(yaw), -cos(yaw))
	return Vector2(rel.dot(right), -rel.dot(forward)) * scale_px


func _draw() -> void:
	var c := Vector2(SIZE, SIZE) * 0.5
	var r := SIZE * 0.5
	draw_circle(c, r, COLOR_BG)
	if player == null or not is_instance_valid(player):
		return
	var yaw := _yaw()
	var me := player.global_position
	var scale_px := (r - 6.0) / range_m
	# Estructuras (recortadas al círculo)
	draw_set_transform(c)
	for poly in _walls:
		var mp := PackedVector2Array()
		var near := false
		for p in poly:
			var q := _to_map(p, me, yaw, scale_px)
			mp.append(q)
			if q.length() < r * 1.6:
				near = true
		if not near:
			continue
		for piece in Geometry2D.intersect_polygons(mp, _circle):
			draw_colored_polygon(piece, COLOR_WALL)
			var closed := piece.duplicate()
			closed.append(piece[0])
			draw_polyline(closed, COLOR_WALL_LINE, 1.0, true)
	draw_set_transform(Vector2.ZERO)
	# Anillos y cono de visión
	draw_arc(c, r * 0.66, 0.0, TAU, 48, Color(COLOR_LINE, 0.18), 1.0, true)
	draw_arc(c, r * 0.33, 0.0, TAU, 32, Color(COLOR_LINE, 0.18), 1.0, true)
	var fov := deg_to_rad(38.0)
	var cone := PackedVector2Array([c])
	for i in 9:
		var a := -PI * 0.5 - fov + i * fov * 2.0 / 8.0
		cone.append(c + Vector2(cos(a), sin(a)) * (r - 3.0))
	draw_colored_polygon(cone, Color(0.6, 1.0, 1.0, 0.07))
	if show_sweep:
		var angle := fmod(_time / SWEEP_SECONDS, 1.0) * TAU - PI * 0.5
		draw_line(c, c + Vector2(cos(angle), sin(angle)) * (r - 2.0), Color(COLOR_LINE, 0.35), 2.0, true)
	draw_arc(c, r - 1.0, 0.0, TAU, 64, COLOR_LINE, 2.0, true)
	# Norte en el borde
	var north := _to_map(Vector2(me.x, me.z - 1.0), me, yaw, 1.0).normalized()
	var np := c + north * (r - 11.0)
	draw_string(UI.FONT, np + Vector2(-5, 6), "N", HORIZONTAL_ALIGNMENT_CENTER, -1, 15, Color(1, 1, 1, 0.8))
	# Puntos importantes
	for n in get_tree().get_nodes_in_group("map_poi"):
		if not (n is Node3D) or not (n as Node3D).is_visible_in_tree() or not n.has_meta("poi"):
			continue
		var info: Dictionary = n.get_meta("poi")
		var b := project(player.global_position + EYE, yaw, (n as Node3D).global_position, r - 12.0, range_m)
		var col: Color = info.get("color", Color.WHITE)
		var p: Vector2 = c + b["pos"]
		var alpha := 0.55 if b["edge"] else 1.0
		draw_circle(p, 9.0, Color(0, 0.03, 0.06, 0.75 * alpha))
		draw_arc(p, 9.0, 0.0, TAU, 20, Color(col, 0.9 * alpha), 1.5, true)
		draw_string(UI.FONT, p + Vector2(-7, 5), String(info.get("icon", "•")), HORIZONTAL_ALIGNMENT_CENTER, 14, 13,
				Color(col, alpha))
	# Disparos enemigos
	for pr in get_tree().get_nodes_in_group("projectiles"):
		if pr is Node3D and not pr.get("deflected"):
			var b := project(player.global_position + EYE, yaw, (pr as Node3D).global_position, r - 6.0, range_m)
			if not b["edge"]:
				draw_circle(c + b["pos"], 2.0, COLOR_SHOT)
	# Enemigos
	for b in blips():
		var p: Vector2 = c + b["pos"]
		var col: Color = b["color"]
		var s: float = b["size"]
		if b.get("size", 4.0) >= 8.0:
			col.a = 0.6 + 0.4 * sin(_time * 8.0)   # el jefe parpadea
		if b["edge"] or b.get("ring", false):
			draw_arc(p, s, 0.0, TAU, 16, col, 2.0, true)
		else:
			draw_circle(p, s + 1.5, Color(0, 0, 0, 0.5))
			draw_circle(p, s, col)
		if b["height"] != 0:
			var dir := -1.0 if b["height"] > 0 else 1.0
			var tip := p + Vector2(0, dir * (s + 7.0))
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-4, -dir * 5.0),
					tip + Vector2(4, -dir * 5.0)]), col)
	# Tú: flecha al centro apuntando hacia arriba (hacia donde miras)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9), c + Vector2(-6.5, 7), c + Vector2(0, 3.5),
			c + Vector2(6.5, 7)]), Color(0.75, 1.0, 1.0))
