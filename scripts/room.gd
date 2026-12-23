extends Node3D
## Lógica de una sala de prueba: Precisión, Tracking o Reflejos.
## Flujo: consola (E) -> cuenta regresiva -> prueba con tiempo -> resultados con estrellas y recompensa.
## Combo: aciertos seguidos suben el multiplicador (x2, x3, x4); fallar lo reinicia.
## Peligros: torretas que cargan y disparan. Cada disparo quita una vida; la dorada te elimina.
## Si pierdes todas las vidas, la prueba termina. Las salas están pensadas para pasarse con mejoras.

enum State { READY, COUNTDOWN, RUNNING, RESULTS }

const TARGET := preload("res://scenes/props/target.tscn")
const COMBO_STEP := 5         ## aciertos seguidos para subir el multiplicador
const MAX_MULTIPLIER := 4

@export var room_id: String = "precision"
@export_enum("precision", "tracking", "reflejos") var mode: String = "precision"
@export var duration: float = 60.0
@export var star_scores: Vector2i = Vector2i(4000, 7000)  ## puntos para 2 y 3 estrellas

@export_group("Precisión")
@export var required_hits: int = 20
@export var required_accuracy: float = 0.7
@export var active_targets: int = 3
@export var precision_lifetime: float = 0.0   ## > 0: las dianas desaparecen si tardas

@export_group("Tracking")
@export var required_kills: int = 8
@export var drone_hits: float = 3.0
@export var drone_base_speed: float = 0.8
@export var drone_speed_step: float = 0.07

@export_group("Reflejos")
@export var required_score: int = 2500
@export var target_lifetime: float = 0.9
@export var spawn_interval: float = 0.7
@export var golden_chance: float = 0.12
@export var golden_bonus_time: float = 3.0
@export var max_bonus_time: float = 15.0      ## tope de segundos extra por prueba

@export_group("Peligros")
@export var golden_turret_delay: float = 0.0  ## segundos antes de que despierte la torreta dorada

@export_group("Historia")
@export var intro_lines: PackedStringArray
@export var start_line: String = ""
@export var pass_lines: PackedStringArray
@export var fail_lines: PackedStringArray

@onready var player = $Player
@onready var hud = $HUD
@onready var console = $Console
@onready var exit_door = $ExitDoor
@onready var targets_root: Node3D = $Targets
@onready var target_area: Node3D = $TargetArea
@onready var hazards: Node3D = $Hazards
@onready var record_label: Label3D = $RecordBoard

var state := State.READY
var time_left := 0.0
var elapsed := 0.0
var score := 0
var shots := 0
var hits := 0
var kills := 0
var streak := 0
var best_streak := 0
var lives := 3
var max_lives := 3
var eliminated := false
var _spawn_timer := 0.0
var _half_said := false
var _ten_said := false
var _golden_awake := false
var _slot_used := {}
var _bonus_total := 0.0


func _ready() -> void:
	add_to_group("room")
	_apply_difficulty()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.play_music()
	Sfx.set_ambience("room")
	var spawn: Node3D = $PlayerSpawn
	player.set_spawn(spawn.global_position, spawn.global_rotation.y)
	player.shot_fired.connect(_on_shot)
	player.hurt.connect(_on_player_hurt)
	console.activated.connect(start_test)
	var ui := preload("res://scripts/ui/ui_style.gd")   # v1.4: minimapa
	ui.poi(console, "▶", ui.REWARD)
	ui.poi(exit_door, "↩", ui.TEXT)
	console.set_screen("PRUEBA\nLISTA")
	hud.set_objective("Activa la consola para iniciar la prueba")
	hud.marker_target = console
	hud.marker_text = "CONSOLA"
	_set_hazards_active(false)
	_update_record_board()
	await get_tree().create_timer(0.7, false).timeout
	if not Game.rooms_seen.has(room_id):
		Game.rooms_seen[room_id] = true
		Game.save_game()
		Dialogue.say(intro_lines)
	else:
		Dialogue.say(["Cuando estés listo, activa la consola."], false)


## Ajusta metas y torretas a la dificultad elegida (los valores de la escena son los de "Difícil").
func _exit_tree() -> void:
	Sfx.set_action_floor(0.0)   # v1.5: si sales a media prueba, la música se calma


func _apply_difficulty() -> void:
	var goal := Game.difficulty_mod("goal")
	var life := Game.difficulty_mod("life")
	match mode:
		"precision":
			required_hits = int(round(required_hits * goal / 2.0)) * 2
			required_accuracy = Game.difficulty_mod("accuracy")
			precision_lifetime *= life
		"tracking":
			required_kills = maxi(int(round(required_kills * goal)), 4)
			drone_hits = maxf(round(drone_hits * (0.3 + 0.7 * goal)), 3.0)
		"reflejos":
			required_score = int(round(required_score * goal / 100.0)) * 100
			target_lifetime *= life
	star_scores = Vector2i(int(round(star_scores.x * Game.difficulty_mod("stars") / 100.0)) * 100,
			int(round(star_scores.y * Game.difficulty_mod("stars") / 100.0)) * 100)
	golden_turret_delay *= Game.difficulty_mod("golden_delay")
	var slow := Game.difficulty_mod("turret_slow")
	for t in hazards.get_children():
		if t.has_method("set_active"):
			t.charge_time *= slow
			t.cooldown_min *= slow
			t.cooldown_max *= slow
			t.shot_speed *= Game.difficulty_mod("shot_speed")
			if t.golden:
				t.golden_power = int(Game.difficulty_mod("golden_power"))
	# Las explicaciones de ARIA usan las metas reales
	var diff := "Dificultad %s. " % Game.difficulty_name().to_lower()
	match mode:
		"precision":
			intro_lines = PackedStringArray([
				"Sala 1: Precisión. Las dianas aparecen y desaparecen en menos de %d segundos." % ceili(precision_lifetime),
				diff + "Necesitas %d aciertos con %d %% de precisión en %d segundos." % [required_hits,
					roundi(required_accuracy * 100.0), int(duration)],
				"Cuidado: dos torretas protegen la sala. Cuando su láser rojo te apunte, muévete o destrúyelas. Cada disparo te quita una vida.",
				"Si no lo logras, cada intento te da créditos para mejorar tu equipo en la armería. Activa la consola con E.",
			])
			fail_lines = PackedStringArray([
				"Esta vez no. Los créditos que ganaste te sirven en la armería: un cargador más grande ayuda mucho.",
				"Recuerda: %d aciertos con %d %% de precisión, sin perder tus vidas. Puedes bajar la dificultad en Opciones." % [
					required_hits, roundi(required_accuracy * 100.0)],
			])
		"tracking":
			intro_lines = PackedStringArray([
				"Sala 2: Tracking. Tres drones blindados se mueven sobre los rieles.",
				"Cada uno aguanta %d impactos de blaster. Un rifle o más daño los derriban mucho más rápido." % int(drone_hits),
				diff + "Destruye %d drones en %d segundos. A los %d segundos despierta una torreta dorada%s" % [
					required_kills, int(duration), int(golden_turret_delay),
					": si te da, quedas eliminado." if int(Game.difficulty_mod("golden_power")) >= 99 else ": te quita dos vidas."],
			])
		"reflejos":
			intro_lines = PackedStringArray([
				"Sala 3: Reflejos. Aquí los objetivos duran apenas un segundo.",
				"Si ves uno dorado, no lo dejes escapar: vale quinientos puntos y te da tres segundos extra.",
				diff + "Necesitas %d puntos en %d segundos con cuatro torretas encima. Una es dorada. Es la prueba final." % [
					required_score, int(duration)],
			])


func multiplier() -> int:
	return mini(1 + streak / COMBO_STEP, MAX_MULTIPLIER)


# ------------------------------------------------------------------ INICIO
func start_test() -> void:
	if state == State.COUNTDOWN or state == State.RUNNING:
		return
	if Dialogue.is_blocking():
		return
	hud.hide_results()
	_clear_targets()
	_clear_projectiles()
	score = 0
	shots = 0
	hits = 0
	kills = 0
	streak = 0
	best_streak = 0
	time_left = duration
	elapsed = 0.0
	_spawn_timer = 0.0
	_half_said = false
	_ten_said = false
	_golden_awake = false
	_bonus_total = 0.0
	max_lives = Game.max_lives()
	lives = max_lives
	eliminated = false
	player.refill_ammo()
	state = State.COUNTDOWN
	exit_door.locked_reason = "No puedes salir durante la prueba"
	console.set_prompt("", false)
	console.set_screen("EN\nCURSO")
	hud.marker_target = null
	hud.show_room_panel(true)
	hud.set_lives(lives, max_lives)
	_update_hud()
	if start_line != "":
		Dialogue.say([start_line], false)
	Game.input_locked = true
	for n in ["3", "2", "1"]:
		hud.big(n, Color(0.6, 1.0, 1.0), 0.45)
		Sfx.play("beep")
		await get_tree().create_timer(0.8, false).timeout
		if not is_inside_tree():
			return
	hud.big("¡YA!", Color(0.5, 1.0, 0.6), 0.5)
	Sfx.play("go")
	Game.input_locked = false
	state = State.RUNNING
	Sfx.set_action_floor(0.5)   # v1.5: música de acción durante la prueba
	Companion.push_event("start", "Empezó la prueba", String(Game.ROOMS.get(room_id, {}).get("short", "")))
	Sfx.notify_action(0.8, 3.0)
	for t in hazards.get_children():
		if t.has_method("set_active") and not t.golden:
			t.set_active(true)
	if mode == "tracking":
		var rails := target_area.get_node("Rails").get_children()
		for i in rails.size():
			_spawn_drone(i)


func _set_hazards_active(value: bool) -> void:
	for t in hazards.get_children():
		if t.has_method("set_active"):
			t.set_active(value)


# ------------------------------------------------------------------ CADA FRAME
func _process(delta: float) -> void:
	if state != State.RUNNING:
		return
	time_left -= delta
	elapsed += delta
	if not _golden_awake and elapsed >= golden_turret_delay:
		_golden_awake = true
		var any := false
		for t in hazards.get_children():
			if t.has_method("set_active") and t.golden:
				t.set_active(true)
				any = true
		if any and golden_turret_delay > 0.5:
			Sfx.play("alarm")
			hud.toast("¡TORRETA DORADA ACTIVA!  %s" % ("Un disparo te elimina" if Game.difficulty_mod("golden_power") >= 99
					else "Un disparo te quita 2 vidas"), Color(1.0, 0.78, 0.25))
	match mode:
		"precision":
			while _alive_targets() < active_targets:
				if not _spawn_precision():
					break
		"reflejos":
			_spawn_timer -= delta
			if _spawn_timer <= 0.0 and _alive_targets() < 2:
				_spawn_reflex()
				_spawn_timer = spawn_interval * randf_range(0.8, 1.2)
	if not _half_said and time_left <= duration * 0.5:
		_half_said = true
		Dialogue.say(["La mitad del tiempo. Mantén el ritmo."], false)
	if not _ten_said and time_left <= 10.0:
		_ten_said = true
		Sfx.play("beep")
		Dialogue.say(["¡Diez segundos!"], false)
	_update_hud()
	if time_left <= 0.0:
		_finish()


func _on_shot(result: int) -> void:
	if state != State.RUNNING or result == 2:  # 2 = SHOT_HAZARD
		return  # dispararle a una torreta no cuenta para la precisión
	shots += 1
	if result == 1:  # 1 = SHOT_TARGET
		hits += 1
		_add_streak()
	else:
		_break_streak()


func _on_player_hurt(power: int) -> void:
	if state != State.RUNNING:
		return
	if Game.god_mode:
		hud.flash_damage(false)
		hud.toast("MODO INMORTAL", Color(0.6, 1.0, 1.0))
		return
	lives = 0 if power >= 99 else maxi(lives - power, 0)
	hud.flash_damage(power >= 99)
	hud.set_lives(lives, max_lives)
	_break_streak()
	if lives <= 0:
		eliminated = true
		hud.big("ELIMINADO", Color(1.0, 0.35, 0.3), 1.0)
		_finish()
	else:
		hud.toast("-%d VIDA  ·  te quedan %d" % [power, lives], Color(1.0, 0.45, 0.4))


func _add_streak() -> void:
	var before := multiplier()
	streak += 1
	best_streak = maxi(best_streak, streak)
	if multiplier() > before:
		Sfx.play("combo")
		hud.toast("COMBO  x%d" % multiplier(), Color(1.0, 0.8, 0.3))


func _break_streak() -> void:
	if streak >= COMBO_STEP:
		hud.toast("COMBO PERDIDO", Color(1.0, 0.45, 0.4))
	streak = 0


func _on_target_destroyed(target: Node3D, points: int) -> void:
	if state != State.RUNNING:
		return
	score += points * multiplier()
	kills += 1
	if target.get("golden"):
		var bonus := ""
		if _bonus_total < max_bonus_time:
			time_left += golden_bonus_time
			_bonus_total += golden_bonus_time
			bonus = "  +%d s" % int(golden_bonus_time)
		hud.big("+%d  OBJETIVO DORADO%s" % [points * multiplier(), bonus], Color(1.0, 0.82, 0.3), 0.7)
	match mode:
		"precision":
			_slot_used.erase(target.get_meta("slot", -1))
		"tracking":
			var rail: int = target.get_meta("rail", 0)
			await get_tree().create_timer(0.6, false).timeout
			if is_inside_tree() and state == State.RUNNING:
				_spawn_drone(rail)


func _on_target_expired(target: Node3D) -> void:
	if state == State.RUNNING:
		_break_streak()
		if mode == "precision":
			_slot_used.erase(target.get_meta("slot", -1))


# ------------------------------------------------------------------ APARICIÓN DE DIANAS
func _spawn_target(local_pos: Vector3, props: Dictionary) -> Node3D:
	var t: Node3D = TARGET.instantiate()
	for key in props:
		t.set(key, props[key])
	t.position = local_pos
	targets_root.add_child(t)
	t.destroyed.connect(_on_target_destroyed)
	t.expired.connect(_on_target_expired)
	return t


func _spawn_precision() -> bool:
	var slots := target_area.get_node("Slots").get_children()
	var free: Array = []
	for i in slots.size():
		if not _slot_used.has(i):
			free.append(i)
	if free.is_empty():
		return false
	var i: int = free.pick_random()
	_slot_used[i] = true
	var t := _spawn_target(slots[i].position, {"bob_height": 0.0, "lifetime": precision_lifetime})
	t.set_meta("slot", i)
	return true


func _spawn_drone(rail_index: int) -> void:
	var rail: Node3D = target_area.get_node("Rails").get_child(rail_index)
	var speed := drone_base_speed + kills * drone_speed_step + randf() * 0.3
	var t := _spawn_target(rail.position, {
		"hits_to_destroy": drone_hits,
		"move_distance": float(rail.get_meta("distance", 6.0)),
		"move_speed": speed,
		"bob_height": 0.12,
	})
	t.set_meta("rail", rail_index)


func _spawn_reflex() -> void:
	var a: Vector3 = target_area.get_node("Min").position
	var b: Vector3 = target_area.get_node("Max").position
	var pos := Vector3(randf_range(a.x, b.x), randf_range(a.y, b.y), randf_range(a.z, b.z))
	var golden := randf() < golden_chance
	_spawn_target(pos, {
		"lifetime": target_lifetime * (0.85 if golden else 1.0),
		"golden": golden,
		"points": 500 if golden else 100,
		"bob_height": 0.0,
	})


func _alive_targets() -> int:
	var n := 0
	for t in targets_root.get_children():
		if t.has_method("is_alive") and t.is_alive():
			n += 1
	return n


func _clear_targets() -> void:
	_slot_used.clear()
	for t in targets_root.get_children():
		t.queue_free()


func _clear_projectiles() -> void:
	for p in get_tree().get_nodes_in_group("projectiles"):
		p.queue_free()


# ------------------------------------------------------------------ RESULTADOS
func _accuracy() -> float:
	return float(hits) / float(shots) if shots > 0 else 0.0


func _is_success() -> bool:
	if eliminated:
		return false
	match mode:
		"precision":
			return hits >= required_hits and _accuracy() >= required_accuracy
		"tracking":
			return kills >= required_kills
		_:
			return score >= required_score


func _stars(success: bool) -> int:
	if not success:
		return 0
	if score >= star_scores.y:
		return 3
	if score >= star_scores.x:
		return 2
	return 1


func _goal_text() -> String:
	match mode:
		"precision":
			return "ACIERTOS %d / %d   ·   PRECISIÓN MÍNIMA %d%%" % [hits, required_hits, roundi(required_accuracy * 100.0)]
		"tracking":
			return "DRONES DESTRUIDOS %d / %d" % [kills, required_kills]
		_:
			return "PUNTOS %d / %d   ·   BUSCA EL OBJETIVO DORADO" % [score, required_score]


func _update_hud() -> void:
	hud.update_room(maxf(time_left, 0.0), score, _accuracy(), _goal_text(), time_left <= 10.0)
	hud.update_combo(streak, multiplier())


func _finish() -> void:
	if state == State.RESULTS:
		return
	state = State.RESULTS
	Sfx.set_action_floor(0.0)
	_set_hazards_active(false)
	_clear_targets()
	_clear_projectiles()
	var success := _is_success()
	var acc := _accuracy()
	var star_count := _stars(success)
	var first_clear: bool = success and not Game.passed.has(room_id)
	var record: bool = Game.complete_room(room_id, score, acc, success, star_count)
	var reward: Vector2i = Game.room_rewards(room_id, score, success, first_clear)
	Companion.push_event("pass" if success else "fail",
			("Prueba aprobada" if success else "Prueba no aprobada") + ("  ·  ¡récord!" if record else ""),
			"%s  ·  %d pts  ·  %s" % [String(Game.ROOMS.get(room_id, {}).get("short", "")), score,
			"★".repeat(star_count) if star_count > 0 else "%d%% precisión" % roundi(acc * 100.0)])
	Game.add_rewards(reward.x, reward.y)
	player.refill_ammo()
	Sfx.play("success" if success else "fail")
	hud.show_room_panel(false)
	hud.set_lives(0, 0)
	hud.update_combo(0, 1)
	var body := "Puntos: %d\nAciertos: %d de %d disparos  ·  Precisión: %d%%\nMejor combo: %d seguidos\n%s" % [
		score, hits, shots, roundi(acc * 100.0), best_streak, _goal_text()]
	if eliminated:
		body = "TE ELIMINARON LAS TORRETAS\n" + body
	if record:
		body += "\n¡NUEVO RÉCORD!"
	body += "\nRecompensa:  +%d ◈ créditos   ·   +%d XP%s" % [reward.x, reward.y,
			"   (bono por primera vez)" if first_clear else ""]
	var footer := "Dificultad %s   ·   ★★ %d pts   ·   ★★★ %d pts\n[E] en la consola: reintentar   ·   la puerta te regresa al patio" % [
		Game.difficulty_name(), star_scores.x, star_scores.y]
	if not success:
		footer += "\nConsejo: mejora tu equipo en la armería del patio (cargador, cadencia, escudo, armas)."
	hud.show_results(success, body, footer, star_count)
	exit_door.locked_reason = ""
	console.set_prompt("[E]  REINTENTAR PRUEBA", true)
	console.set_screen("APROBADA" if success else "REINTENTAR")
	hud.set_objective("Vuelve al patio por la puerta" if success else "Activa la consola para reintentar")
	hud.marker_target = exit_door if success else console
	hud.marker_text = "SALIDA" if success else "CONSOLA"
	_update_record_board()
	await get_tree().create_timer(0.8, false).timeout
	if not is_inside_tree():
		return
	for i in star_count:
		Sfx.play("star", -2.0, 0.0)
		await get_tree().create_timer(0.25, false).timeout
	Dialogue.say(pass_lines if success else fail_lines)


func _update_record_board() -> void:
	var rec: Dictionary = Game.best.get(room_id, {})
	if rec.is_empty():
		record_label.text = "RÉCORD\n—"
	else:
		record_label.text = "RÉCORD  %s\n%d pts · %d%%" % [Game.stars_text(Game.stars(room_id)), int(rec["score"]),
				roundi(float(rec["accuracy"]) * 100.0)]
