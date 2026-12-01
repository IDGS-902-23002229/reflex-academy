extends Node3D
## Patio de la Academia (escena principal del juego).
## - Primera partida: ARIA da la bienvenida y guía un tutorial paso a paso.
## - Al volver de una sala aprobada: se abre la siguiente sala; al aprobar las tres, graduación.
## - Armería: compra armas, mejoras, trajes y colores con los créditos que ganas.
## - Minijuegos: galería de tiro (+créditos por diana), drones del cielo y el circuito de anillos.
## - Con todo el equipo al máximo se abre el Portal Omega (nivel secreto).

const TARGET := preload("res://scenes/props/target.tscn")
const SHOP := preload("res://scripts/ui/shop.gd")
const RING_TIME := 75.0

@onready var player = $Player
@onready var hud = $HUD
@onready var doors: Node3D = $Doors
@onready var tutorial_root: Node3D = $TutorialTargets
@onready var fireworks: Node3D = $Fireworks
@onready var shop_console = $ShopBooth/Console
@onready var ring_console = $RingCircuit/Console
@onready var rings: Node3D = $RingCircuit/Rings
@onready var portal = $Portal

var shop: CanvasLayer
var _intro_skipped := false
var _look_total := 0.0
var _last_yaw := 0.0
var _step_pos := Vector3.ZERO
var _camera_toggles := 0
var _reloaded := false
var _tutorial_left := 0
# Circuito de anillos
var ring_running := false
var ring_index := 0
var ring_time := 0.0
var _story_busy := false
var _check_secret := false


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.play_music()
	Sfx.set_ambience("hub")
	_place_player()
	for door in doors.get_children():
		door.refresh()
	player.camera_toggled.connect(func(_fp): _camera_toggles += 1)
	player.reload_finished.connect(func(): _reloaded = true)
	shop = SHOP.new()
	add_child(shop)
	shop.closed.connect(_on_shop_closed)
	Game.inventory_changed.connect(_on_inventory_changed)
	shop_console.prompt = "[E]  ABRIR ARMERÍA"
	shop_console.set_screen("ARMERÍA")
	shop_console.activated.connect(_open_shop)
	ring_console.prompt = "[E]  CIRCUITO DE JETPACK"
	ring_console.activated.connect(_start_rings)
	_update_ring_screen()
	_setup_rings()
	_mark_map()
	if Game.graduated:
		_show_graduate_sign()
	hud.refresh_story()
	_update_marker()
	await get_tree().create_timer(0.7, false).timeout
	if Game.practice_mode:
		# Práctica libre: sin historia, munición infinita y todas tus armas compradas
		hud.big("PRÁCTICA LIBRE", Color(0.5, 1.0, 0.8), 1.2)
		Dialogue.say(["Práctica libre: munición infinita. Prueba tus armas en la galería, los drones y el circuito. " +
				"Inspecciona tu arma con F. Sal desde la pausa."], false)
		return
	if not Game.intro_done:
		_run_intro()
	elif Game.pending_event != "":
		_run_event(Game.pending_event)
	elif _secret_needs_announce():
		_announce_secret()
	elif Game.return_room == "secret":
		Dialogue.say(["Bienvenido de vuelta de la simulación. El portal seguirá abierto."], false)
	elif Game.return_room != "" and not Game.passed.has(Game.return_room):
		Dialogue.say(["Cuando estés listo, vuelve a intentar la %s. Si no puedes, mejora tu equipo en la armería." %
				Game.ROOMS[Game.return_room]["short"]], false)
	else:
		Dialogue.say(["Bienvenido de vuelta. Objetivo: %s." % Game.objective_text()], false)


## v1.4: puntos importantes en el minimapa.
func _mark_map() -> void:
	var ui := preload("res://scripts/ui/ui_style.gd")
	ui.poi(shop_console, "◈", ui.REWARD)
	ui.poi(ring_console, "◎", ui.INFO)
	ui.poi(portal, "Ω", Color(1.0, 0.35, 0.85))
	ui.poi(find_child("ARIA", true, false), "A", ui.INFO)
	for door in doors.get_children():
		var rid: String = door.get("room_id") if door.get("room_id") != null else ""
		if rid != "" and Game.ROOMS.has(rid):
			var color: Color = ui.SUCCESS if Game.passed.has(rid) else ui.TEXT
			ui.poi(door, str(Game.ROOM_ORDER.find(rid) + 1), color)


func _process(delta: float) -> void:
	var yaw: float = player.cam_yaw.rotation.y
	_look_total += absf(wrapf(yaw - _last_yaw, -PI, PI))
	_last_yaw = yaw
	if ring_running:
		_update_rings(delta)
	if _check_secret and not shop.visible and not Dialogue.is_blocking():
		_check_secret = false
		if _secret_needs_announce():
			_announce_secret()


func _place_player() -> void:
	var marker: Node3D = $Spawns/Start
	if Game.return_room != "" and has_node("Spawns/Door_" + Game.return_room):
		marker = get_node("Spawns/Door_" + Game.return_room)
	player.set_spawn(marker.global_position, marker.global_rotation.y)
	_last_yaw = player.cam_yaw.rotation.y


# ------------------------------------------------------------------ ARMERÍA
func _open_shop() -> void:
	if ring_running or Dialogue.is_blocking():
		return
	shop.open()


func _on_shop_closed() -> void:
	portal.refresh()
	hud.refresh_story()
	_update_marker()
	if _secret_needs_announce():
		_announce_secret()


## Si se completa el equipo (por ejemplo con el código ARIADEV desde la pausa), ARIA avisa.
func _on_inventory_changed() -> void:
	_update_marker()
	_check_secret = true


func _secret_needs_announce() -> bool:
	return Game.intro_done and Game.secret_unlocked() and not Game.secret_announced


func _announce_secret() -> void:
	Game.secret_announced = true
	Game.save_game()
	portal.refresh()
	Sfx.play("alarm")
	hud.big("SEÑAL DESCONOCIDA", Color(1.0, 0.35, 0.85), 1.6)
	_update_marker()
	await _say([
		"Recluta… detecto una señal cifrada que nunca había visto. Viene de la plataforma elevada.",
		"Te graduaste: esa es la llave. Se abrió el Portal Omega, una simulación de combate real.",
		"Ahí empiezas desde cero: cada oleada que superes te deja elegir armas, módulos y habilidades. Si caes, vuelves a empezar.",
	])


# ------------------------------------------------------------------ CIRCUITO DE ANILLOS
func _setup_rings() -> void:
	var list := rings.get_children()
	for i in list.size():
		var r: Node3D = list[i]
		var next_pos: Vector3 = list[i + 1].global_position if i + 1 < list.size() else r.global_position \
				+ (r.global_position - list[i - 1].global_position)
		if r.global_position.distance_to(next_pos) > 0.1:
			r.look_at(next_pos, Vector3.UP)
		r.visible = false


func _start_rings() -> void:
	if ring_running or Dialogue.is_blocking():
		return
	ring_running = true
	ring_index = 0
	ring_time = RING_TIME
	ring_console.set_prompt("", false)
	ring_console.set_screen("EN\nCURSO")
	hud.show_room_panel(true)
	_show_rings()
	Sfx.play("go")
	hud.big("¡VUELA!", Color(0.5, 1.0, 0.6), 0.6)
	Dialogue.say(["Circuito de jetpack: atraviesa los anillos en orden antes de que se acabe el tiempo."], false)


func _show_rings() -> void:
	var list := rings.get_children()
	for i in list.size():
		var r: Node3D = list[i]
		r.visible = i >= ring_index and i <= ring_index + 1
		r.scale = Vector3.ONE * (1.0 if i == ring_index else 0.6)
	if ring_index < list.size():
		hud.marker_target = list[ring_index]
		hud.marker_text = "ANILLO %d" % (ring_index + 1)
		hud.marker_height = 0.0


func _update_rings(delta: float) -> void:
	ring_time -= delta
	var list := rings.get_children()
	var total := list.size()
	hud.update_room(maxf(ring_time, 0.0), 0, 0.0, "ANILLO %d / %d   ·   MEJOR TIEMPO %s" % [mini(ring_index + 1, total),
			total, ("%.1f s" % Game.rings_best) if Game.rings_best > 0.0 else "—"], ring_time <= 10.0)
	hud.room_score.text = "CIRCUITO DE JETPACK"
	var current: Node3D = list[ring_index]
	var chest: Vector3 = player.global_position + Vector3(0, 1.0, 0)
	if chest.distance_to(current.global_position) < 2.3:
		Sfx.play("ring")
		ring_index += 1
		if ring_index >= total:
			_finish_rings(true)
			return
		hud.toast("ANILLO %d / %d" % [ring_index, total], Color(0.5, 1.0, 0.6))
		_show_rings()
	if ring_time <= 0.0:
		_finish_rings(false)


func _finish_rings(success: bool) -> void:
	ring_running = false
	for r in rings.get_children():
		r.visible = false
	hud.show_room_panel(false)
	hud.marker_height = 2.6
	ring_console.set_prompt("[E]  CIRCUITO DE JETPACK", true)
	var used := RING_TIME - ring_time
	if success:
		var record := Game.rings_best <= 0.0 or used < Game.rings_best
		if record:
			Game.rings_best = used
		var credits := int(clampf(700.0 - used * 6.0, 200.0, 700.0))
		Game.add_rewards(credits, 260)
		Sfx.play("success")
		hud.big("CIRCUITO COMPLETO  ·  %.1f s" % used, Color(0.5, 1.0, 0.6), 1.6)
		if record:
			hud.toast("¡NUEVO RÉCORD DEL CIRCUITO!", Color(1.0, 0.85, 0.3))
	else:
		Game.add_rewards(20, 20)
		Sfx.play("fail")
		hud.big("SE ACABÓ EL TIEMPO", Color(1.0, 0.45, 0.4), 1.2)
		Dialogue.say(["Mejora tu jetpack en la armería: más impulso hace el circuito mucho más fácil."], false)
	_update_ring_screen()
	_update_marker()


func _update_ring_screen() -> void:
	ring_console.set_screen("RÉCORD\n%.1f s" % Game.rings_best if Game.rings_best > 0.0 else "CIRCUITO\nJETPACK")


# ------------------------------------------------------------------ INTRO / TUTORIAL
func _run_intro() -> void:
	Game.tutorial_running = true
	hud.set_objective("Escucha a ARIA")
	await _say([
		"Bienvenido a la Academia Reflex, recluta. Soy ARIA, la inteligencia artificial que dirigirá tu entrenamiento.",
		"Aquí no importa de dónde vienes. Importa qué tan rápido reaccionas.",
		"Para graduarte como Agente de la División Vanguardia deberás aprobar tres pruebas de simulación.",
		"Antes de empezar revisaremos tu equipo. Sigue mis instrucciones.",
	])
	if _intro_skipped: return
	await _step("Mira alrededor con el mouse", "Mueve el mouse para mirar alrededor.",
			func(): return _look_total > 2.2)
	if _intro_skipped: return
	await _step("Camina con W A S D", "Usa W, A, S y D, o las flechas, para moverte.",
			func(): return _flat_distance(player.global_position, _step_pos) > 4.0)
	if _intro_skipped: return
	await _step("Salta con ESPACIO (dos veces = jetpack)",
			"Salta con ESPACIO. Si presionas otra vez en el aire, tu jetpack te da un segundo impulso.",
			func(): return player.global_position.y > _step_pos.y + 0.8)
	if _intro_skipped: return
	await _step("Presiona V dos veces (3ª persona y regreso)",
			"Con la tecla V ves tu traje en tercera persona. Presiónala otra vez para volver a la vista normal.",
			func(): return _camera_toggles >= 2)
	if _intro_skipped: return
	_spawn_tutorial_targets()
	await _step("Destruye las 3 dianas de calibración",
			"Dispara con clic izquierdo a las dianas de calibración. Mantén clic derecho para apuntar con más precisión.",
			func(): return _tutorial_left <= 0)
	if _intro_skipped: return
	if player.ammo >= player.magazine_size:
		player.ammo = 5  # la calibración gastó energía: así siempre hay algo que recargar
		player.ammo_changed.emit(player.ammo, player.magazine_size)
	await _step("Recarga con R", "Tu blaster usa celdas de energía. Recarga con R antes de que se agote.",
			func(): return _reloaded)
	if _intro_skipped: return
	await _say([
		"Equipo verificado. Buen trabajo, recluta.",
		"Cada diana, dron y prueba te da créditos ◈ y experiencia. Con la experiencia subes de nivel y de rango.",
		"Los créditos se gastan en la armería, aquí a tu izquierda: armas nuevas, cargadores, jetpack, escudos y trajes.",
		"Te advierto algo: las salas tienen torretas que disparan. Mejora tu equipo para pasar las pruebas.",
		"Dos consejos: con F inspeccionas tu arma, y en Opciones puedes cambiar la dificultad o activar munición infinita en el patio.",
		"Las tres salas están al fondo del patio. Empieza por la Sala 1: Precisión. ¡Suerte!",
	])
	if _intro_skipped: return
	_finish_intro()


func _step(objective: String, line: String, check: Callable) -> void:
	hud.set_objective(objective)
	Dialogue.say([line], false)
	_step_pos = player.global_position
	_look_total = 0.0
	_camera_toggles = 0
	_reloaded = false
	while not _intro_skipped and not check.call():
		await get_tree().process_frame
	if _intro_skipped:
		return
	Sfx.play("ui_select")
	hud.toast("LISTO  ·  " + objective, Color(0.5, 1.0, 0.7))
	Game.add_rewards(20, 40)
	await get_tree().create_timer(0.7, false).timeout


func _say(lines: PackedStringArray) -> void:
	Dialogue.say(lines)
	await Dialogue.finished


func _spawn_tutorial_targets() -> void:
	_tutorial_left = 0
	for marker in tutorial_root.get_children():
		var t: Node3D = TARGET.instantiate()
		t.set("bob_height", 0.12)
		t.position = marker.position
		tutorial_root.add_child(t)
		t.destroyed.connect(func(_t, _p): _tutorial_left -= 1)
		_tutorial_left += 1


func skip_tutorial() -> void:
	if not Game.tutorial_running:
		return
	_intro_skipped = true
	Dialogue.skip_all()
	_finish_intro()


func _finish_intro() -> void:
	Game.tutorial_running = false
	Game.intro_done = true
	Game.save_game()
	for child in tutorial_root.get_children():
		if child is StaticBody3D:
			child.queue_free()
	hud.refresh_story()
	for door in doors.get_children():
		door.refresh()
	_update_marker()


## Marcador en pantalla: la puerta de la siguiente prueba o el portal secreto.
func _update_marker() -> void:
	if ring_running:
		return
	hud.marker_target = null
	hud.marker_height = 2.6
	if not Game.intro_done:
		return
	var next := Game.next_room()
	if next == "":
		if Game.secret_unlocked() and Game.omega_runs_won == 0 and Game.omega_best_wave == 0:
			hud.marker_target = portal
			hud.marker_text = "PORTAL OMEGA"
			hud.marker_height = 3.6
		return
	for door in doors.get_children():
		if door.room_id == next:
			hud.marker_target = door
			hud.marker_text = String(Game.ROOMS[next]["title"]).get_slice(" · ", 0)


# ------------------------------------------------------------------ EVENTOS DE HISTORIA
func _run_event(event: String) -> void:
	Game.pending_event = ""
	if event == "graduation":
		_graduation()
		return
	var room_id := event.trim_prefix("room_passed:")
	Sfx.play("rank_up")
	hud.big("SALA SUPERADA", Color(0.5, 1.0, 0.65), 1.6)
	player.apply_rank_palette("", true)
	match room_id:
		"precision":
			await _say([
				"Excelente puntería. La Sala 1 queda superada.",
				"La Sala 2, Tracking, ya está abierta. Los drones se mueven y aguantan varios impactos: un rifle o más daño te ayudarán.",
			])
		"tracking":
			await _say([
				"Seguiste cada dron sin despegar la mira. La Sala 2 queda superada.",
				"Queda la última prueba: la Sala 3, Reflejos. Ahí hay una torreta dorada: si te da, quedas eliminado.",
			])
	hud.refresh_story()
	_update_marker()


func _graduation() -> void:
	Sfx.play("success")
	hud.big("¡GRADUADO!", Color(1.0, 0.85, 0.3), 2.5)
	player.apply_rank_palette("", true)
	_show_graduate_sign()
	for burst in fireworks.get_children():
		burst.emitting = true
	await _say([
		"Lo lograste. Superaste las tres pruebas de la academia.",
		"Por la presente te gradúo como Agente de la División Vanguardia. Tu rango actual: %s." % Game.rank(),
		"La academia sigue abierta: sube de nivel y mejora tu equipo… y presta atención a la plataforma elevada.",
	])
	Sfx.play("rank_up")
	hud.show_certificate()
	await hud.certificate_closed
	Game.graduation_seen = true
	Game.save_game()
	if _secret_needs_announce():
		await _announce_secret()
	hud.refresh_story()
	_update_marker()
	Dialogue.say(["Puedes seguir entrenando: las salas, la armería y el patio siguen abiertos."], false)
	await get_tree().create_timer(6.0, false).timeout
	for burst in fireworks.get_children():
		burst.emitting = false


func _show_graduate_sign() -> void:
	var sign_sub: Label3D = get_node_or_null("Courtyard/ShootingRange/SignSub")
	if sign_sub != null:
		sign_sub.text = "AGENTE GRADUADO · DIVISIÓN VANGUARDIA"


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
