extends Control
## v1.4: indicadores alrededor de la mira (estilo Fortnite / Halo).
## - DAÑO: arco rojo hacia donde vino el disparo que te pegó (1.4 s).
## - DISPARO ENTRANTE: flecha naranja hacia un disparo enemigo que viene hacia ti (más brillante si está cerca).
## - ENEMIGO CARGANDO: marca "!" amarilla parpadeando hacia una torreta o centinela que está por disparar.
## - ENEMIGO CERCA: marca blanca tenue hacia enemigos cercanos que no estás viendo.
## Las direcciones se calculan desde la cámara: arriba = adelante, derecha = derecha.

const RADIUS := 118.0
const HIT_TIME := 1.4

var player = null
var _hits: Array = []     ## [posición del atacante, tiempo restante, letal]
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func add_hit(from: Vector3, lethal := false) -> void:
	_hits.append([from, HIT_TIME, lethal])
	if _hits.size() > 6:
		_hits.pop_front()


## Ángulo en pantalla (0 = arriba) de un punto del mundo, visto desde la cámara del jugador.
func bearing(world: Vector3) -> float:
	var cam: Camera3D = player.camera
	var rel := world - cam.global_position
	var basis := cam.global_transform.basis
	var fwd := -basis.z
	fwd.y = 0.0
	var right := basis.x
	right.y = 0.0
	if fwd.length() < 0.01:
		fwd = -player.cam_yaw.global_transform.basis.z
	return atan2(rel.dot(right.normalized()), rel.dot(fwd.normalized()))


func _on_screen(world: Vector3) -> bool:
	var cam: Camera3D = player.camera
	if cam.is_position_behind(world):
		return false
	var p := cam.unproject_position(world)
	var vp := get_viewport_rect().size
	return p.x > vp.x * 0.08 and p.x < vp.x * 0.92 and p.y > vp.y * 0.08 and p.y < vp.y * 0.92


func _process(delta: float) -> void:
	_t += delta
	for h in _hits:
		h[1] -= delta
	_hits = _hits.filter(func(h): return h[1] > 0.0)
	visible = player != null and is_instance_valid(player) and not player.scoped
	queue_redraw()


func _draw() -> void:
	if player == null or not is_instance_valid(player):
		return
	var center := get_viewport_rect().size * 0.5
	var me: Vector3 = player.global_position + Vector3(0, 1.2, 0)
	# Daño recibido: arco rojo
	for h in _hits:
		var a := bearing(h[0]) - PI * 0.5
		var k: float = clampf(h[1] / HIT_TIME, 0.0, 1.0)
		var col := Color(1.0, 0.75, 0.15, k) if h[2] else Color(1.0, 0.2, 0.15, k * 0.95)
		draw_arc(center, RADIUS + 6.0, a - 0.4, a + 0.4, 24, Color(col, col.a * 0.3), 18.0, true)
		draw_arc(center, RADIUS + 6.0, a - 0.34, a + 0.34, 24, col, 6.0, true)
	# Disparos que vienen hacia ti
	for pr in get_tree().get_nodes_in_group("projectiles"):
		if not (pr is Node3D) or pr.get("deflected"):
			continue
		var pos: Vector3 = (pr as Node3D).global_position
		var vel: Vector3 = pr.get("velocity") if pr.get("velocity") != null else Vector3.ZERO
		var to_me := me - pos
		var dist := to_me.length()
		if dist > 32.0 or dist < 0.5 or vel.length() < 0.1 or vel.normalized().dot(to_me / dist) < 0.85:
			continue
		var k := clampf(1.0 - dist / 32.0, 0.15, 1.0)
		_chevron(center, bearing(pos), Color(1.0, 0.55, 0.15, 0.35 + 0.65 * k), 9.0 + 6.0 * k)
	# Enemigos: cargando disparo ("!") o cerca y fuera de la vista (marca tenue)
	for n in get_tree().get_nodes_in_group("hazards"):
		if not (n is Node3D) or not n.has_method("hit"):
			continue
		if n.has_method("is_alive") and not n.is_alive():
			continue
		var pos: Vector3 = (n as Node3D).global_position
		var dist := pos.distance_to(me)
		if dist > 40.0:
			continue
		var charging: bool = n.get("_state") == "charge" and (n.get("active") != false)
		var seen := _on_screen(pos)
		if charging:
			var blink := 0.55 + 0.45 * sin(_t * 14.0)
			_mark(center, bearing(pos), Color(1.0, 0.85, 0.2, blink if not seen else blink * 0.5))
		elif not seen and dist < 16.0:
			_tick(center, bearing(pos), Color(1, 1, 1, 0.35 * (1.0 - dist / 16.0) + 0.1))


func _chevron(center: Vector2, ang: float, col: Color, size: float) -> void:
	var dir := Vector2(sin(ang), -cos(ang))
	var side := Vector2(-dir.y, dir.x)
	var tip := center + dir * (RADIUS + 22.0)
	var base := tip - dir * size
	draw_colored_polygon(PackedVector2Array([tip, base + side * size * 0.7, base - side * size * 0.7]), col)


func _mark(center: Vector2, ang: float, col: Color) -> void:
	var dir := Vector2(sin(ang), -cos(ang))
	var p := center + dir * (RADIUS - 14.0)
	draw_circle(p, 9.0, Color(0, 0, 0, col.a * 0.45))
	draw_line(p + Vector2(0, -5), p + Vector2(0, 2), col, 3.0, true)
	draw_circle(p + Vector2(0, 5), 1.7, col)


func _tick(center: Vector2, ang: float, col: Color) -> void:
	var dir := Vector2(sin(ang), -cos(ang))
	draw_line(center + dir * (RADIUS - 4.0), center + dir * (RADIUS + 8.0), col, 3.0, true)
