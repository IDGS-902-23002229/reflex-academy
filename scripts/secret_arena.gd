extends Node3D
## SIMULACIÓN OMEGA (nivel secreto, versión beta).
## Una plataforma en el espacio con coberturas. Llegan centinelas por rondas:
## cada ronda trae más y más resistentes; desde la ronda 3 aparecen dorados (quitan 2 vidas).
## Al superar una ronda recuperas una vida y se rellenan tus armas. Si pierdes todas, termina.
## Recompensa: créditos y experiencia según los puntos; se guarda la mejor ronda.

enum State { READY, COUNTDOWN, RUNNING, BREAK, RESULTS }

const SENTINEL := preload("res://scenes/enemies/sentinel.tscn")

@onready var player = $Player
@onready var hud = $HUD
@onready var console = $Console
@onready var exit_door = $ExitDoor
@onready var portals: Node3D = $SpawnPortals
@onready var enemies_root: Node3D = $Enemies
@onready var record_label: Label3D = $RecordBoard

var state := State.READY
var round_number := 0
var score := 0
var kills := 0
var lives := 3
var max_lives := 3
var _to_spawn := 0
var _spawn_timer := 0.0
var _alive := 0
var _round_time := 0.0
var _boss: Node3D = null


func _ready() -> void:
	add_to_group("room")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.play_music("omega")
	var spawn: Node3D = $PlayerSpawn
	player.set_spawn(spawn.global_position, spawn.global_rotation.y)
	player.hurt.connect(_on_player_hurt)
	console.activated.connect(start_simulation)
	console.set_screen("OMEGA\nLISTA")
	console.set_prompt("[E]  INICIAR SIMULACIÓN", true)
	hud.set_objective("Activa la consola para iniciar la simulación")
	hud.marker_target = console
	hud.marker_text = "CONSOLA"
	_update_record()
	await get_tree().create_timer(0.7, false).timeout
	if not Game.secret_seen:
		Game.secret_seen = true
		Game.save_game()
		Dialogue.say([
			"Bienvenido a la Simulación Omega. Esto ya no es un campo de práctica.",
			"Los centinelas cargan su disparo antes de atacar: escóndete detrás de las columnas o muévete.",
			"Usa todo tu arsenal: cambia de arma con 1 a 7 o la rueda del mouse. Vuela con el jetpack.",
			"Cada ronda superada te devuelve una vida. Cada cinco rondas llega un jefe: Centinela Prime. ¿Puedes derrotarlo?",
		])
	else:
		Dialogue.say(["La simulación está lista. Activa la consola cuando quieras."], false)


func start_simulation() -> void:
	if state == State.COUNTDOWN or state == State.RUNNING or state == State.BREAK:
		return
	if Dialogue.is_blocking():
		return
	hud.hide_results()
	_clear_enemies()
	round_number = 0
	score = 0
	kills = 0
	max_lives = Game.max_lives()
	lives = max_lives
	player.refill_ammo()
	state = State.COUNTDOWN
	exit_door.locked_reason = "No puedes salir durante la simulación"
	console.set_prompt("", false)
	console.set_screen("EN\nCOMBATE")
	hud.marker_target = null
	hud.show_room_panel(true)
	hud.set_lives(lives, max_lives)
	Game.input_locked = true
	for n in ["3", "2", "1"]:
		hud.big(n, Color(1.0, 0.45, 0.85), 0.45)
		Sfx.play("beep")
		await get_tree().create_timer(0.8, false).timeout
		if not is_inside_tree():
			return
	Game.input_locked = false
	_next_round()


func _next_round() -> void:
	round_number += 1
	_to_spawn = mini(2 + round_number * 2, 16)
	_spawn_timer = 0.5
	_round_time = 0.0
	state = State.RUNNING
	Sfx.play("go")
	if round_number % 5 == 0:
		# Ronda de jefe: Centinela Prime + algunos centinelas
		_to_spawn = mini(round_number, 10)
		_spawn_boss()
		Sfx.play("alarm")
		hud.big("RONDA %d  ·  JEFE: CENTINELA PRIME" % round_number, Color(1.0, 0.3, 0.6), 1.6)
		Dialogue.say(["¡Centinela Prime! Dispara ráfagas de tres: muévete de lado y usa las columnas. " +
				"Con la espada puedes devolverle sus disparos."], false)
	else:
		hud.big("RONDA %d" % round_number, Color(1.0, 0.45, 0.85), 1.0)
	_update_hud()


func _spawn_boss() -> void:
	var portal: Node3D = portals.get_child(randi() % portals.get_child_count())
	var e: Node3D = SENTINEL.instantiate()
	e.set("boss", true)
	e.set("max_hp", 60.0 + round_number * 10.0)
	e.set("speed", 3.2)
	e.set("fire_min", 2.0)
	e.set("fire_max", 3.0)
	e.set("shot_speed", 16.0 + round_number * 0.4)
	enemies_root.add_child(e)
	e.global_position = portal.global_position + Vector3(0, 4, 0)
	e.died.connect(_on_enemy_died)
	_boss = e
	_alive += 1


func _process(delta: float) -> void:
	if state != State.RUNNING:
		return
	_round_time += delta
	if _to_spawn > 0:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_enemy()
			_spawn_timer = maxf(0.35, 1.1 - round_number * 0.06)
	elif _alive <= 0:
		_round_cleared()
	_update_hud()


func _spawn_enemy() -> void:
	_to_spawn -= 1
	var portal: Node3D = portals.get_child(randi() % portals.get_child_count())
	var e: Node3D = SENTINEL.instantiate()
	var golden := round_number >= 3 and randf() < 0.12 + round_number * 0.02
	e.set("golden", golden)
	e.set("max_hp", 3.0 + round_number * 1.2)
	e.set("speed", 4.5 + round_number * 0.3)
	e.set("fire_min", maxf(1.3, 2.8 - round_number * 0.12))
	e.set("fire_max", maxf(2.2, 4.2 - round_number * 0.15))
	e.set("shot_speed", 15.0 + round_number * 0.6)
	enemies_root.add_child(e)
	e.global_position = portal.global_position
	e.died.connect(_on_enemy_died)
	_alive += 1


func _on_enemy_died(enemy: Node3D) -> void:
	_alive -= 1
	kills += 1
	var pts := int(enemy.get("points")) * round_number
	score += pts
	if enemy == _boss:
		_boss = null
		hud.big("¡CENTINELA PRIME DESTRUIDO!  +%d" % pts, Color(1.0, 0.82, 0.3), 1.6)
		Sfx.play("levelup")
		if not Game.omega_cleared:
			Game.omega_cleared = true
			Game.add_rewards(5000, 3000)
			Game.save_game()
			Dialogue.say([
				"Increíble… derrotaste a Centinela Prime. Superaste la Simulación Omega.",
				"Desde hoy eres Leyenda de la División Vanguardia. Bono: +5,000 créditos y +3,000 XP.",
				"La simulación sigue: cada cinco rondas regresa un Centinela Prime más fuerte.",
			], false)
	elif state == State.RUNNING:
		hud.toast("+%d" % pts, Color(1.0, 0.6, 0.9))


func _round_cleared() -> void:
	state = State.BREAK
	var bonus := 500 * round_number
	score += bonus
	if lives < max_lives:
		lives += 1
	hud.set_lives(lives, max_lives)
	player.refill_ammo()
	Sfx.play("success")
	hud.big("RONDA %d SUPERADA  ·  +%d" % [round_number, bonus], Color(0.5, 1.0, 0.65), 1.4)
	await get_tree().create_timer(4.0, false).timeout
	if is_inside_tree() and state == State.BREAK:
		_next_round()


func _on_player_hurt(power: int) -> void:
	if state != State.RUNNING and state != State.BREAK:
		return
	if Game.god_mode:
		hud.flash_damage(false)
		return
	lives = 0 if power >= 99 else maxi(lives - power, 0)
	hud.flash_damage(power >= 2)
	hud.set_lives(lives, max_lives)
	if lives <= 0:
		_finish()
	else:
		hud.toast("-%d VIDA%s  ·  te quedan %d" % [power, "S" if power > 1 else "", lives], Color(1.0, 0.45, 0.4))


## Caer de la plataforma cuesta una vida.
func _physics_process(_delta: float) -> void:
	if player.global_position.y < -12.0:
		player.respawn()
		if state == State.RUNNING or state == State.BREAK:
			player._hurt_cooldown = 0.0
			player.take_hit(1, player.global_position)


func _update_hud() -> void:
	var goal := "ENEMIGOS RESTANTES %d   ·   BAJAS %d" % [_alive + _to_spawn, kills]
	if _boss != null and is_instance_valid(_boss):
		var hp: float = _boss.health_ratio()
		goal = "CENTINELA PRIME  %s %d%%   ·   %s" % ["█".repeat(ceili(hp * 12.0)) + "░".repeat(12 - ceili(hp * 12.0)),
				roundi(hp * 100.0), goal]
	hud.update_room(_round_time, score, 0.0, goal)
	hud.room_time.text = "RONDA %d" % round_number
	hud.room_score.text = "PUNTOS %d" % score


func _finish() -> void:
	state = State.RESULTS
	_clear_enemies()
	var survived := round_number - 1
	var record := survived > Game.secret_best_round
	if record:
		Game.secret_best_round = survived
	var credits := score / 2 + survived * 400
	var xp := score / 2 + survived * 300
	Game.add_rewards(credits, xp)
	Sfx.play("fail")
	hud.big("SIMULACIÓN TERMINADA", Color(1.0, 0.45, 0.85), 1.4)
	hud.show_room_panel(false)
	hud.set_lives(0, 0)
	var body := "Rondas superadas: %d\nCentinelas destruidos: %d\nPuntos: %d%s\nRecompensa:  +%d ◈ créditos   ·   +%d XP" % [
		survived, kills, score, "\n¡NUEVO RÉCORD!" if record else "", credits, xp]
	hud.show_results(survived > 0, body, "[E] en la consola: otra vez   ·   la puerta te regresa al patio", mini(survived, 3))
	hud.results_title.text = "SIMULACIÓN OMEGA"
	exit_door.locked_reason = ""
	console.set_prompt("[E]  REINTENTAR SIMULACIÓN", true)
	console.set_screen("RÉCORD\nRONDA %d" % Game.secret_best_round)
	hud.marker_target = console
	hud.marker_text = "CONSOLA"
	_update_record()
	await get_tree().create_timer(1.2, false).timeout
	if is_inside_tree():
		Dialogue.say(["Simulación terminada. Sobreviviste %d rondas. Puedes intentarlo de nuevo cuando quieras." % survived])


func _clear_enemies() -> void:
	_boss = null
	_alive = 0
	_to_spawn = 0
	for e in enemies_root.get_children():
		e.queue_free()
	for p in get_tree().get_nodes_in_group("projectiles"):
		p.queue_free()


func _update_record() -> void:
	record_label.text = "MEJOR RONDA\n%d" % Game.secret_best_round if Game.secret_best_round > 0 else "MEJOR RONDA\n—"
