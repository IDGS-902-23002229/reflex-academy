extends Node3D
## SIMULACIÓN OMEGA — roguelite (v1.3).
## Empiezas desde cero con un arma. Son 3 sectores de 4 oleadas y un jefe por sector; entre oleadas
## eliges cartas (armas, módulos, mejoras, habilidad). Vencer a Centinela Prime (jefe del sector 3)
## gana la partida y sigue el modo infinito. Al caer ganas Núcleos Ω, créditos y XP.
## El estado de la partida vive en el autoload Run; las oleadas son datos en waves.gd.

enum State { READY, PICK, COUNTDOWN, RUNNING, BREAK, RESULTS }

const WAVES := preload("res://scripts/omega/waves.gd")
const CARD_PICK := preload("res://scripts/ui/card_pick.gd")
const MODULES := preload("res://scripts/omega/modules.gd")
const ABILITIES := preload("res://scripts/omega/abilities.gd")
const ELEMENTS := preload("res://scripts/omega/elements.gd")
const ELITES := preload("res://scripts/omega/elites.gd")
const ARIA := preload("res://scripts/omega/aria_lines.gd")
const RADAR := preload("res://scripts/omega/radar.gd")
const SUITS := preload("res://scripts/omega/suits.gd")
const HEAT := preload("res://scripts/omega/heat.gd")
const ZONE := preload("res://scripts/omega/zone.gd")
const ZONE_MIN_ENEMIES := 4
const ZONE_ANGLES := [30.0, 150.0, 270.0]   ## grados donde puede salir la zona
const EXPLOSION_FX := preload("res://scenes/fx/explosion.tscn")
const ENEMY_SHOT := preload("res://scenes/fx/enemy_shot.tscn")
const SHRAPNEL := 4             ## esquirlas del élite Explosivo
const SHRAPNEL_SPEED := 14.0
const LAB_UI := preload("res://scripts/omega/lab_ui.gd")
const CONSOLE := preload("res://scenes/props/console.tscn")
const LAB_CONSOLE_POS := Vector3(-2, 0, 7)   ## espejo de la consola de inicio, sin columnas enfrente
const SENTINEL := preload("res://scenes/enemies/sentinel.tscn")
## Escena de cada tipo de enemigo. Los que falten salen como centinela.
const ENEMY_SCENES := {
	"sentinel": SENTINEL,
	"swarm": preload("res://scenes/enemies/swarm.tscn"),
	"bastion": preload("res://scenes/enemies/bastion.tscn"),
	"sniper": preload("res://scenes/enemies/sniper_enemy.tscn"),
}
const BASE_HP := {"sentinel": 3.0, "swarm": 1.5, "bastion": 8.0, "sniper": 4.0}
const ENEMY_TYPES := ["sentinel", "swarm", "bastion", "sniper"]

@onready var player = $Player
@onready var hud = $HUD
@onready var console = $Console
@onready var exit_door = $ExitDoor
@onready var portals: Node3D = $SpawnPortals
@onready var enemies_root: Node3D = $Enemies
@onready var record_label: Label3D = $RecordBoard

var countdown_step := 0.8     ## segundos de cada número de la cuenta regresiva (las pruebas lo bajan)
var break_time := 3.0         ## pausa entre oleadas antes de las cartas (las pruebas lo bajan)

var state := State.READY
var sector := 1
var wave := 1
var score := 0
var kills := 0
var lives := 3
var waves_cleared := 0
var bosses_killed := 0
var won := false
var rng := RandomNumberGenerator.new()
var card_pick: CanvasLayer
var name_entry: CanvasLayer   ## v1.5: "¡Entra al ranking!" en Modo Feria
var modules: Node
var abilities: Node
var elements: Node
var _pending_start := ""      ## arma inicial elegida mientras se elige el elemento
var _elite_seen := false       ## ya apareció un élite en esta partida (ARIA)
var _said := {}               ## eventos que ARIA ya comentó en esta partida
var _best_at_start := 0       ## mejor oleada guardada al empezar (para el récord)
var _record_this_run := false
var _pending_card := {}       ## arma nueva que espera saber cuál reemplaza
var _prestart: Array = []        ## elecciones antes de la cuenta regresiva (Kit de inicio, traje Leyenda)
var _prestart_active := false
var _heat := 0                ## Calor de la partida actual (para los resultados)
var _zone: Node3D = null       ## zona a defender (oleada con objetivo)
var _rare_next := false       ## premio de la zona: el siguiente sorteo trae solo cartas raras
var _rare_draw_active := false   ## la elección actual es la del premio (también al cambiar las cartas)
var _wave_banner := ""           ## letrero especial para la próxima oleada superada
var _paid := false            ## ya se entregaron las recompensas de esta partida
var _lab_ui: CanvasLayer
var _plan := {}
var _queue: Array[String] = []
var _spawn_timer := 0.0
var _alive := 0
var _wave_time := 0.0
var _boss: Node3D = null


func _ready() -> void:
	add_to_group("room")
	rng.randomize()
	card_pick = CARD_PICK.new()
	add_child(card_pick)
	card_pick.picked.connect(_on_card_picked)
	card_pick.reroll_requested.connect(_on_reroll)
	modules = MODULES.new()
	add_child(modules)
	modules.setup(player)
	modules.life_stolen.connect(_on_life_stolen)
	abilities = ABILITIES.new()
	add_child(abilities)
	abilities.setup(player)
	elements = ELEMENTS.new()
	add_child(elements)
	elements.setup(player)
	# Radar estilo Halo (solo en Omega), abajo a la izquierda
	var radar_layer := CanvasLayer.new()
	radar_layer.name = "RadarLayer"
	radar_layer.layer = 5
	add_child(radar_layer)
	var radar = RADAR.new()
	radar.name = "Radar"
	radar_layer.add_child(radar)
	radar.player = player
	radar.yaw_node = player.cam_yaw
	_setup_lab()
	Game.leaving_scene.connect(_on_leaving_scene)
	# Los letreros 3D siempre miran al jugador (si no, desde atrás se leen al revés)
	for label in find_children("*", "Label3D", true, false):
		(label as Label3D).billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.play_music("omega")
	Sfx.set_ambience("omega")
	var spawn: Node3D = $PlayerSpawn
	player.set_spawn(spawn.global_position, spawn.global_rotation.y)
	player.hurt.connect(_on_player_hurt)
	console.activated.connect(start_run)
	console.set_screen("OMEGA\nLISTA")
	console.set_prompt("[E]  INICIAR PARTIDA", true)
	hud.set_objective("Activa la consola para iniciar la simulación")
	hud.marker_target = console
	hud.marker_text = "CONSOLA"
	_update_record()
	await get_tree().create_timer(0.7, false).timeout
	if not is_inside_tree() or state != State.READY:
		return
	if not Game.secret_seen:
		Game.secret_seen = true
		Game.save_game()
		Dialogue.say([
			"Bienvenido a la Simulación Omega. Aquí empiezas desde cero, solo con un arma.",
			"Después de cada oleada eliges una carta: armas nuevas, módulos para tus disparos, mejoras o una habilidad.",
			"Son tres sectores, cada uno con su jefe. Vence a Centinela Prime y ganas la simulación. Si caes, empiezas de nuevo… pero los Núcleos Ω que ganes se quedan.",
		])
	else:
		Dialogue.say(["La simulación está lista. Activa la consola cuando quieras."], false)


func _exit_tree() -> void:
	Sfx.set_action_floor(0.0)
	if card_pick != null and card_pick.visible:
		card_pick.hide_cards()
	if Run.active:
		Run.end_run()


# ------------------------------------------------------------------ INICIO
## Consola: elige el arma inicial (entre las compradas) y empieza una partida nueva.
func start_run() -> void:
	if state != State.READY and state != State.RESULTS:
		return
	if Dialogue.is_blocking():
		return
	state = State.PICK
	var cards := []
	for id in Game.owned_weapon_list():
		var w: Dictionary = Game.WEAPONS[id]
		cards.append({"id": "start:" + id, "type": "start", "rarity": "comun", "name": w["name"],
				"desc": w["desc"] + "\nEmpieza en nivel 1.", "target": id})
	card_pick.show_cards("ELIGE TU ARMA INICIAL", cards)


func begin_run(start_weapon: String) -> void:
	hud.hide_results()
	_clear_enemies()
	_rare_next = false   # el premio de la zona no pasa a otra partida (ni a otro visitante)
	_rare_draw_active = false
	Run.start(start_weapon)
	Run.apply_suit(Game.equipped_skin)   # ventaja del traje (antes de contar las vidas)
	Run.heat = clampi(Game.omega_heat, 0, Game.max_heat())
	_heat = Run.heat
	modules.reset()
	abilities.reset()
	sector = 1
	wave = 1
	score = 0
	kills = 0
	waves_cleared = 0
	bosses_killed = 0
	won = false
	_paid = false
	_elite_seen = false
	_said = {}
	_best_at_start = Game.omega_best_wave
	_record_this_run = false
	lives = Game.max_lives()
	player.equip(start_weapon, true)
	player.refill_ammo()
	exit_door.locked_reason = "No puedes salir durante la simulación"
	console.set_prompt("", false)
	console.set_screen("EN\nCOMBATE")
	hud.marker_target = null
	hud.show_room_panel(true)
	hud.set_lives(lives, Game.max_lives())
	# Elecciones antes de empezar: Kit de inicio (laboratorio) y carta rara del traje Leyenda
	_prestart = []
	if Game.lab_level("carta_inicial") > 0:
		_prestart.append({"title": "KIT DE INICIO — ELIGE UNA", "rarity": "comun"})
	if SUITS.passive(Game.equipped_skin).get("rare_pick", false):
		_prestart.append({"title": "TRAJE LEYENDA — ELIGE UNA CARTA RARA", "rarity": "rara"})
	if not _prestart.is_empty():
		_next_prestart()
		return
	await _countdown_and_start()


func _countdown_and_start() -> void:
	state = State.COUNTDOWN
	Game.input_locked = true
	for n in ["3", "2", "1"]:
		hud.big(n, Color(1.0, 0.45, 0.85), 0.45)
		Sfx.play("beep")
		await get_tree().create_timer(countdown_step, false).timeout
		if not is_inside_tree():
			return
	Game.input_locked = false
	_start_wave()


# ------------------------------------------------------------------ OLEADAS
func _global_wave() -> int:
	return WAVES.global_wave(sector, wave)


func _start_wave() -> void:
	Sfx.set_action_floor(0.75)   # v1.5: música de acción durante la oleada
	Sfx.notify_action(1.0, 3.0)
	Companion.push_event("wave", "Sector %d  ·  oleada %d" % [sector, wave], "Empezó la oleada")
	_rare_draw_active = false
	_plan = WAVES.wave_plan(sector, wave)
	_queue.clear()
	for type in ENEMY_TYPES:
		var count := int(_plan[type])
		if count > 0:
			count += HEAT.extra_enemies(Run.heat)   # Calor 5: +1 de cada tipo
		for i in count:
			_queue.append(type)
	_queue.shuffle()
	_spawn_timer = 0.5
	_wave_time = 0.0
	state = State.RUNNING
	Sfx.play("go")
	if _plan["boss"]:
		_spawn_boss()
		Sfx.play("alarm")
		hud.big("SECTOR %d  ·  JEFE: %s" % [sector, _plan["boss_name"]], Color(1.0, 0.3, 0.6), 1.6)
		if sector == WAVES.SECTORS:
			Dialogue.say(["¡Centinela Prime! Dispara ráfagas de tres: muévete de lado y usa las columnas. " +
					"Si lo vences, ganas la simulación."], false)
	else:
		hud.big("SECTOR %d  ·  OLEADA %d" % [sector, wave], Color(1.0, 0.45, 0.85), 1.0)
		if _plan.get("objective", "") == "zona":
			_spawn_zone()
	_update_hud()


func _process(delta: float) -> void:
	if state != State.RUNNING:
		return
	_wave_time += delta
	if _zone != null:
		_zone.tick(delta, player.global_position)
		if _zone.done():
			_complete_zone()
			return
		if _queue.is_empty() and _alive < ZONE_MIN_ENEMIES:
			_queue.append(_zone_enemy_type())   # en la zona los enemigos no dejan de llegar
	if not _queue.is_empty():
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_enemy(_queue.pop_back())
			_spawn_timer = maxf(0.35, 1.1 - _global_wave() * 0.04)
	elif _alive <= 0 and _zone == null:
		_wave_cleared()
	_update_hud()


func _spawn_enemy(type: String) -> void:
	_spawn_enemy_with_prefix(type, ELITES.roll(rng, sector, _elites_from_sector()))


## Crea un enemigo; con "prefix" sale élite (Blindado, Veloz o Explosivo).
func _spawn_enemy_with_prefix(type: String, prefix: String) -> Node3D:
	var portal: Node3D = portals.get_child(rng.randi() % portals.get_child_count())
	var known := ENEMY_SCENES.has(type)
	var e: Node3D = (ENEMY_SCENES[type] if known else SENTINEL).instantiate()
	var gw := _global_wave()
	var hp_type: String = type if known else "sentinel"
	e.set("max_hp", float(BASE_HP[hp_type]) * float(_plan.get("hp_mult", 1.0)) * _enemy_hp_mult())
	if hp_type == "sentinel":
		e.set("golden", rng.randf() < float(_plan.get("golden_chance", 0.0)))
		e.set("speed", 4.5 + gw * 0.15)
		e.set("fire_min", maxf(1.3, 2.8 - gw * 0.08))
		e.set("fire_max", maxf(2.2, 4.2 - gw * 0.1))
		e.set("shot_speed", 15.0 + gw * 0.4)
	enemies_root.add_child(e)
	e.global_position = portal.global_position
	e.died.connect(_on_enemy_died)
	_alive += 1
	e.charge_time *= Run.suit_value("enemy_charge")   # traje Sombra
	e.fire_min *= HEAT.fire_mult(Run.heat)   # Calor 2: disparan más seguido
	e.fire_max *= HEAT.fire_mult(Run.heat)
	if prefix != "":
		if not _elite_seen:
			_aria("elite")
		ELITES.apply(e, prefix)
		ELITES.decorate(e, prefix)
		if prefix == "explosivo":
			e.died.connect(_on_explosive_died)
		_elite_seen = true
	return e


func _spawn_boss() -> void:
	Companion.push_event("boss", "¡Apareció un jefe!", "Sector %d" % sector)
	var portal: Node3D = portals.get_child(rng.randi() % portals.get_child_count())
	var e: Node3D = SENTINEL.instantiate()
	e.set("boss", true)
	e.set("max_hp", float(_plan["boss_hp"]) * _enemy_hp_mult())
	e.set("speed", 3.2)
	e.set("fire_min", 2.0)
	e.set("fire_max", 3.0)
	e.set("shot_speed", 16.0 + _global_wave() * 0.4)
	enemies_root.add_child(e)
	e.global_position = portal.global_position + Vector3(0, 4, 0)
	e.charge_time *= Run.suit_value("enemy_charge")   # traje Sombra
	e.fire_min *= HEAT.fire_mult(Run.heat)
	e.fire_max *= HEAT.fire_mult(Run.heat)
	e.died.connect(_on_enemy_died)
	_boss = e
	_alive += 1


func _on_enemy_died(enemy: Node3D) -> void:
	_alive -= 1
	kills += 1
	var base_points := int(enemy.get("points"))
	if Game.gun_color == "oro":
		base_points = int(base_points * 1.5)   # elemento Codicia
	var pts := base_points * _global_wave()
	score += pts
	if enemy == _boss:
		_boss = null
		hud.big("¡%s DESTRUIDO!  +%d" % [_plan.get("boss_name", "JEFE"), pts], Color(1.0, 0.82, 0.3), 1.6)
		Sfx.play("levelup")
	elif state == State.RUNNING:
		hud.toast("+%d" % pts, Color(1.0, 0.6, 0.9))


func _wave_cleared() -> void:
	Sfx.set_action_floor(0.0)
	state = State.BREAK
	waves_cleared += 1
	var bonus := 500 * _global_wave()
	score += bonus
	if _best_at_start > 0 and _global_wave() > _best_at_start:
		_record_this_run = true
		_aria("record")
	var was_boss: bool = _plan["boss"]
	Companion.push_event("boss_down" if was_boss else "wave_clear",
			"Jefe derrotado" if was_boss else "Oleada superada", "Sector %d  ·  +%d pts" % [sector, bonus])
	if was_boss:
		bosses_killed += 1
		if HEAT.boss_heals(Run.heat):   # desde Calor 3 el jefe ya no cura
			lives = mini(lives + 1, Game.max_lives())   # superar un sector devuelve una vida
	hud.set_lives(lives, Game.max_lives())
	_clear_projectiles()
	player.refill_ammo()
	Sfx.play("success")
	if _wave_banner != "":
		hud.big("%s  ·  +%d" % [_wave_banner, bonus], ZONE.COLOR, 1.6)   # p. ej. "¡ZONA ASEGURADA!"
		_wave_banner = ""
	else:
		hud.big("OLEADA SUPERADA  ·  +%d" % bonus, Color(0.5, 1.0, 0.65), 1.4)
	if was_boss and sector == WAVES.SECTORS and not won:
		_victory()
	if was_boss:
		sector += 1
		wave = 1
	else:
		wave += 1
	_after_wave_pick()


## Entre oleadas: una pausa corta y luego las cartas.
func _after_wave_pick() -> void:
	await get_tree().create_timer(break_time, false).timeout
	if is_inside_tree() and state == State.BREAK:
		state = State.PICK
		_show_draw()


func _show_draw() -> void:
	if _rare_next:
		_rare_next = false
		_rare_draw_active = true
	if _rare_draw_active:
		var rare := Run.draw_cards(rng, 3, "rara", _allow_new_weapons())
		if rare.size() >= 3:
			card_pick.show_cards("¡ZONA ASEGURADA! — CARTAS RARAS", rare, Run.rerolls_left)
			return
		_rare_draw_active = false
	card_pick.show_cards("OLEADA SUPERADA — ELIGE UNA", Run.draw_cards(rng, 3, "", _allow_new_weapons(),
			waves_cleared >= Run.CARDS.CURSES_AFTER_WAVES),
			Run.rerolls_left)


func _on_reroll() -> void:
	if Run.rerolls_left <= 0 or state != State.PICK:
		return
	Run.rerolls_left -= 1
	_show_draw()


func _on_card_picked(card: Dictionary) -> void:
	match card.get("type", ""):
		"start":
			_pending_start = card["target"]
			if Game.owned_colors.size() > 1:
				_show_element_pick()
			else:
				_after_element()
			return
		"element":
			Game.equip_color(card["target"])
			_after_element()
			return
		"suit":
			Game.equip_skin(card["target"])
			_after_suit()
			return
		"heat":
			Game.omega_heat = int(card["target"])
			Game.save_game()
			begin_run(_pending_start)
			return
		_ when _prestart_active:
			_apply_card(card)
			_next_prestart()
			return
		"replace":
			var pending := _pending_card.duplicate()
			pending["replace"] = card["target"]
			_pending_card = {}
			_apply_card(pending)
		"weapon_new":
			if Run.slots.size() >= Run.MAX_WEAPONS and not Run.has_weapon(card["target"]):
				_ask_replace(card)
				return
			_apply_card(card)
		_:
			_apply_card(card)
	if state == State.PICK or state == State.BREAK:
		_start_wave()


func _ask_replace(card: Dictionary) -> void:
	state = State.PICK
	_pending_card = card
	var cards := []
	for id in Run.slots:
		cards.append({"id": "replace:" + id, "type": "replace", "rarity": "comun",
				"name": "Soltar %s" % Game.weapon_info(id)["name"],
				"desc": "%s toma su lugar." % Game.WEAPONS[card["target"]]["name"], "target": id})
	card_pick.show_cards("¿QUÉ ARMA REEMPLAZAS?", cards)


func _apply_card(card: Dictionary) -> void:
	Run.apply_card(card)
	lives = mini(lives, Game.max_lives())   # "Gatillo sangriento" baja la vida máxima
	var target: String = card.get("target", "")
	match card.get("type", ""):
		"weapon_new":
			player.equip(target, true)
		"fusion":
			player.equip(Run.CARDS.FUSIONS[target]["base"], true)
			_paint_gold(Run.CARDS.FUSIONS[target]["base"])
		"perk":
			if target == "vida":
				lives = mini(lives + 1, Game.max_lives())
	if card.get("type", "") in ["fusion", "synergy", "cursed"]:
		_aria(card["type"])
	if not Run.has_weapon(player.weapon) and not Run.slots.is_empty():
		player.equip(Run.slots[0], true)
	player.refill_ammo()
	hud.set_lives(lives, Game.max_lives())
	hud.toast(card.get("name", ""), Color(1.0, 0.75, 0.95))


func _victory() -> void:
	won = true
	exit_door.locked_reason = ""   # ya se puede salir cobrando la partida
	Game.omega_runs_won += 1
	Game.omega_heat_won = maxi(Game.omega_heat_won, Run.heat)   # desbloquea el siguiente Calor
	Sfx.play("rank_up")
	Companion.push_event("victory", "¡Venciste a Centinela Prime!", "Simulación Omega superada")
	hud.big("¡SIMULACIÓN SUPERADA!", Color(1.0, 0.85, 0.3), 2.2)
	if Game.omega_runs_won == 1:
		Game.omega_cleared = true
		Game.add_rewards(5000, 3000)
		Dialogue.say([
			"Increíble… derrotaste a Centinela Prime. Ganaste la Simulación Omega.",
			"Desde hoy eres Leyenda de la División Vanguardia. Bono: +5,000 créditos y +3,000 XP.",
			"La simulación sigue: desde aquí las oleadas no terminan. ¿Hasta dónde llegas?",
		], false)
	else:
		Dialogue.say(["Otra victoria sobre Centinela Prime. La simulación sigue: ¿hasta dónde llegas?"], false)
	Game.save_game()


# ------------------------------------------------------------------ DAÑO
func _on_player_hurt(power: int) -> void:
	if state != State.RUNNING and state != State.BREAK:
		return
	if Run.has_curse("cristal") and power < 99:
		power *= 2   # maldita "Cristal"
	if Game.god_mode:
		hud.flash_damage(false)
		return
	lives = 0 if power >= 99 else maxi(lives - power, 0)
	hud.flash_damage(power >= 2)
	hud.set_lives(lives, Game.max_lives())
	if lives == 1:
		_aria("last_life")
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


# ------------------------------------------------------------------ FIN
func _finish() -> void:
	if state == State.RESULTS:
		return
	state = State.RESULTS
	Sfx.set_action_floor(0.0)
	if card_pick.visible:
		card_pick.hide_cards()
	_clear_enemies()
	abilities.stop_all()
	var record := _global_wave() > Game.omega_best_wave
	Companion.push_event("end", "Simulación terminada" + ("  ·  ¡récord!" if record else ""),
			"Sector %d  ·  %d enemigos  ·  %d pts" % [sector, kills, score])
	var r := _pay_rewards()
	Run.end_run()
	if Game.exhibition:
		Game.apply_exhibition_preset()   # modo feria: el siguiente visitante empieza limpio
	player.equip(Game.equipped_weapon, true)
	player.refill_ammo()
	Sfx.play("success" if won else "fail")
	hud.big("SIMULACIÓN TERMINADA", Color(1.0, 0.45, 0.85), 1.4)
	hud.show_room_panel(false)
	hud.set_lives(0, 0)
	var where := "Sector %d  ·  %s%s" % [sector, "jefe" if _plan.get("boss", false) else "oleada %d" % wave,
			"  ·  Calor %d" % _heat if _heat > 0 else ""]
	var body := "%s\nEnemigos destruidos: %d\nPuntos: %d%s%s\nNúcleos Ω: +%d   ·   +%d ◈   ·   +%d XP" % [
		where, kills, score, "\n¡VENCISTE A CENTINELA PRIME!" if won else "", "\n¡NUEVA MEJOR OLEADA!" if record else "",
		int(r["cores"]), int(r["credits"]), int(r["xp"])]
	hud.show_results(won or waves_cleared > 0, body,
			"[E] en la consola: otra partida   ·   la puerta te regresa al patio", mini(bosses_killed, 3))
	hud.results_title.text = "SIMULACIÓN OMEGA"
	exit_door.locked_reason = ""
	console.set_prompt("[E]  NUEVA PARTIDA", true)
	hud.marker_target = console
	hud.marker_text = "CONSOLA"
	_update_record()
	if score > 0:
		# v1.5: el jugador escribe su nombre y entra al ranking de la presentación (feria o normal)
		var data := {"score": score, "sector": sector, "wave": _global_wave(), "kills": kills,
			"won": won, "heat": _heat}
		await get_tree().create_timer(1.4, false).timeout
		if not is_inside_tree() or state != State.RESULTS:
			return
		if name_entry == null:
			name_entry = preload("res://scripts/ui/name_entry.gd").new()
			add_child(name_entry)
		name_entry.open(data)
		await name_entry.finished
		await get_tree().create_timer(0.3, false).timeout
	else:
		await get_tree().create_timer(1.2, false).timeout
	if is_inside_tree() and state == State.RESULTS:
		Dialogue.say([_death_line()])


func _clear_enemies() -> void:
	_boss = null
	if _zone != null:
		_zone.queue_free()
		_zone = null
	_alive = 0
	_queue.clear()
	for e in enemies_root.get_children():
		e.queue_free()
	_clear_projectiles()


func _clear_projectiles() -> void:
	for p in get_tree().get_nodes_in_group("projectiles"):
		p.queue_free()


# ------------------------------------------------------------------ HUD
func _update_hud() -> void:
	var stage := "JEFE" if _plan.get("boss", false) else "%d/%d" % [wave, WAVES.WAVES_PER_SECTOR]
	var goal := "SECTOR %d  ·  OLEADA %s  ·  ENEMIGOS %d  ·  %s" % [sector, stage, _alive + _queue.size(), _weapons_text()]
	if abilities.status_text() != "":
		goal += "  ·  " + abilities.status_text()
	goal += "  ·  ELEMENTO %s" % String(ELEMENTS.element_for(Game.gun_color)["name"]).to_upper()
	if Run.heat > 0:
		goal += "  ·  CALOR %d" % Run.heat
	if _zone != null:
		goal = "DEFIENDE LA ZONA %d/%d s  ·  %s" % [int(_zone.progress), int(ZONE.SECONDS), goal]
	if _boss != null and is_instance_valid(_boss):
		var hp: float = _boss.health_ratio()
		goal = "%s  %s %d%%   ·   %s" % [_plan.get("boss_name", "JEFE"),
				"█".repeat(ceili(hp * 12.0)) + "░".repeat(12 - ceili(hp * 12.0)), roundi(hp * 100.0), goal]
	hud.update_room(_wave_time, score, 0.0, goal)
	hud.room_time.text = "SECTOR %d" % sector
	hud.room_score.text = "PUNTOS %d" % score


func _weapons_text() -> String:
	var parts: PackedStringArray = []
	for id in Run.slots:
		parts.append("%s NV%d" % [Game.weapon_info(id)["name"], Run.weapon_level(id)])
	return " / ".join(parts)


func _update_record() -> void:
	record_label.text = "MEJOR OLEADA\n%d" % Game.omega_best_wave if Game.omega_best_wave > 0 else "MEJOR OLEADA\n—"
	console.set_screen("RÉCORD\nOLEADA %d" % Game.omega_best_wave if Game.omega_best_wave > 0 else "OMEGA\nLISTA")


## Módulo "Sifón": cada 15 bajas recuperas una vida.
func _on_life_stolen() -> void:
	if lives < Game.max_lives():
		lives += 1
		hud.set_lives(lives, Game.max_lives())
		hud.toast("SIFÓN  ·  +1 VIDA", Color(0.5, 1.0, 0.65))


# ------------------------------------------------------------------ LABORATORIO
## Consola del Laboratorio Omega junto a la de inicio (solo funciona fuera de una partida).
func _setup_lab() -> void:
	_lab_ui = LAB_UI.new()
	add_child(_lab_ui)
	var lab_console = CONSOLE.instantiate()
	lab_console.name = "LabConsole"
	add_child(lab_console)
	lab_console.position = LAB_CONSOLE_POS
	lab_console.rotation.y = console.rotation.y
	lab_console.prompt = "[E]  LABORATORIO OMEGA"
	lab_console.activated.connect(_open_lab)
	var ui := preload("res://scripts/ui/ui_style.gd")   # v1.4: minimapa (consolas y salida)
	ui.poi(lab_console, "⚗", ui.REWARD)
	ui.poi(console, "▶", ui.INFO)
	ui.poi(exit_door, "↩", ui.TEXT)
	_lab_ui.closed.connect(func(): lab_console.set_screen("LAB\nΩ %d" % Game.omega_cores))
	lab_console.set_screen.call_deferred("LAB\nΩ %d" % Game.omega_cores)


func _open_lab() -> void:
	if state != State.READY and state != State.RESULTS:
		Sfx.play("deny")
		return
	if Dialogue.is_blocking():
		return
	_lab_ui.open()


## Las armas fusionadas se ven doradas (la escena se recarga al salir, no hace falta restaurarlas).
func _paint_gold(weapon_id: String) -> void:
	var gold := preload("res://materials/gold.tres")
	for model in player.weapon_models(weapon_id):
		for m in model.find_children("*", "MeshInstance3D", true, false):
			var n := String(m.name)
			if not n.begins_with("Glow") and n != "Blade" and n != "GunStripe" and n != "Cell":
				(m as MeshInstance3D).material_override = gold


## Entrega Núcleos Ω, créditos y XP de la partida (una sola vez) y guarda la mejor oleada.
func _pay_rewards() -> Dictionary:
	var r: Dictionary = WAVES.rewards(waves_cleared, bosses_killed, won, score)
	if Run.has_curse("pacto"):
		r["cores"] = int(r["cores"]) * 2   # maldita "Pacto Omega"
	r["cores"] = int(round(int(r["cores"]) * HEAT.cores_mult(Run.heat)))   # premio del Calor
	if _paid:
		return r
	_paid = true
	Game.omega_best_wave = maxi(Game.omega_best_wave, _global_wave())
	Game.omega_cores += int(r["cores"])
	Game.add_rewards(int(r["credits"]), int(r["xp"]))
	Game.save_game()
	return r


## Antes de salir de la escena (pausa → patio/menú o la puerta): después de ganar, salir cobra
## la partida; sin ganar, la partida se pierde (roguelite).
func _on_leaving_scene() -> void:
	if won and not _paid:
		_pay_rewards()


## Las primeras oleadas se juegan con el arma inicial: las cartas de arma nueva salen después.
func _allow_new_weapons() -> bool:
	return waves_cleared > Run.CARDS.NEW_WEAPONS_AFTER_WAVES


## E cierra la ventana de resultados (antes se quedaba hasta empezar otra partida).
func _input(event: InputEvent) -> void:
	if name_entry != null and name_entry.is_open():
		return   # está escribiendo su nombre: la E es una letra
	if hud.results.visible and state == State.RESULTS and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		hud.hide_results()
		hud.marker_target = console


## Después del arma inicial: elige el elemento entre los colores comprados en la armería.
func _show_element_pick() -> void:
	var cards := []
	for id in Game.COLOR_ORDER:
		if Game.owned_colors.has(id):
			var el: Dictionary = ELEMENTS.element_for(id)
			cards.append({"id": "element:" + id, "type": "element", "rarity": "comun",
					"name": "%s · %s" % [Game.GUN_COLORS[id]["name"], el["name"]], "desc": el["desc"], "target": id})
	card_pick.show_cards("ELIGE TU ELEMENTO", cards)


## Vida extra de los enemigos por cartas malditas.
func _enemy_hp_mult() -> float:
	var mult := 1.0
	mult *= HEAT.enemy_hp_mult(Run.heat)
	if Run.has_curse("adrenalina"):
		mult *= 1.2
	if Run.has_curse("pacto"):
		mult *= 1.25
	return mult


## Élite "Explosivo": al morir explota (te quita una vida si estás a ≤ 3 m) y suelta 4 esquirlas hacia ti.
func _on_explosive_died(enemy: Node3D) -> void:
	var at := enemy.global_position
	var fx: Node3D = EXPLOSION_FX.instantiate()
	fx.set("size", 1.0)
	add_child(fx)
	fx.global_position = at
	Sfx.play("explosion", -2.0)
	var chest: Vector3 = player.global_position + Vector3(0, 1.6, 0)
	if chest.distance_to(at) <= ELITES.EXPLOSION_RADIUS:
		player.take_hit(1, at)
	# Esquirlas: disparos que se pueden esquivar (o desviar con la espada), la primera directo al pecho
	for i in SHRAPNEL:
		var spread := Vector3.ZERO if i == 0 else Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(-0.4, 0.6), rng.randf_range(-1.2, 1.2))
		var shot: Node3D = ENEMY_SHOT.instantiate()
		add_child(shot)
		shot.setup(at, chest + spread, SHRAPNEL_SPEED, 1, null)


# ------------------------------------------------------------------ ARIA REACTIVA
## ARIA comenta un evento (una sola vez por partida, sin bloquear). Devuelve si habló.
func _aria(event: String) -> bool:
	if _said.has(event) or not ARIA.LINES.has(event):
		return false
	_said[event] = true
	Dialogue.say([ARIA.LINES[event]], false)
	return true


## Lo que dice ARIA al terminar la partida, según cómo fue.
func _death_line() -> String:
	if _record_this_run:
		return ARIA.LINES["death_record"]
	if _plan.get("boss", false):
		return ARIA.LINES["death_boss"]
	if _global_wave() <= 2:
		return ARIA.LINES["death_fast"]
	var where := "sector %d, oleada %d" % [sector, wave]
	return "Simulación terminada en el %s. Tus Núcleos Ω se quedan; la próxima vez llegarás más lejos." % where


# ------------------------------------------------------------------ INICIO: TRAJE Y ELECCIONES PREVIAS
## Después del arma y del elemento: elige traje (si tienes más de uno).
func _after_element() -> void:
	if Game.owned_skins.size() > 1:
		var cards := []
		for id in Game.SKIN_ORDER:
			if Game.owned_skins.has(id):
				cards.append({"id": "suit:" + id, "type": "suit", "rarity": "comun",
						"name": Game.SKINS[id]["name"], "desc": SUITS.passive(id)["desc"], "target": id})
		card_pick.show_cards("ELIGE TU TRAJE", cards)
	else:
		_after_suit()


func _after_suit() -> void:
	if Game.max_heat() > 0:
		var cards := []
		for h in Game.max_heat() + 1:
			cards.append({"id": "heat:%d" % h, "type": "heat", "rarity": "calor" if h > 0 else "comun",
					"name": "Calor %d" % h, "desc": HEAT.describe(h), "target": str(h),
					"kind": "SIN CASTIGOS" if h == 0 else "CALOR %d  ·  NÚCLEOS ×%.2f" % [h, HEAT.cores_mult(h)]})
		card_pick.show_cards("ELIGE EL CALOR", cards)
	else:
		begin_run(_pending_start)


## Muestra la siguiente elección previa; sin pendientes, empieza la cuenta regresiva.
func _next_prestart() -> void:
	if _prestart.is_empty():
		_prestart_active = false
		_countdown_and_start()
		return
	var step: Dictionary = _prestart.pop_front()
	_prestart_active = true
	state = State.PICK
	card_pick.show_cards(step["title"], Run.draw_cards(rng, 3, step["rarity"], false))


## Desde qué sector salen élites (Calor 4: desde el 1).
func _elites_from_sector() -> int:
	return HEAT.elites_from_sector(Run.heat)


# ------------------------------------------------------------------ OBJETIVO: DEFENDER LA ZONA
func _spawn_zone() -> void:
	_zone = ZONE.new()
	add_child(_zone)
	# Entre las plataformas elevadas (están a 90°, 210° y 330°): nunca debajo de una
	var angle := deg_to_rad(ZONE_ANGLES[rng.randi() % ZONE_ANGLES.size()] + rng.randf_range(-15.0, 15.0))
	_zone.global_position = Vector3(cos(angle) * 6.0, 0.0, sin(angle) * 6.0)
	hud.toast("¡DEFIENDE LA ZONA!  Quédate dentro del círculo", ZONE.COLOR)
	_aria("zone")


## Tipo de enemigo de refuerzo: uno de los que trae la oleada.
func _zone_enemy_type() -> String:
	var types := []
	for t in ENEMY_TYPES:
		if int(_plan.get(t, 0)) > 0:
			types.append(t)
	return types[rng.randi() % types.size()] if not types.is_empty() else "sentinel"


## Zona llena: los enemigos restantes se retiran y la oleada termina; el premio son cartas raras.
func _complete_zone() -> void:
	for e in enemies_root.get_children():
		e.queue_free()
	_alive = 0
	_queue.clear()
	_zone.queue_free()
	_zone = null
	_rare_next = true
	Sfx.play("levelup")
	_wave_banner = "¡ZONA ASEGURADA!"   # lo muestra _wave_cleared (si no, lo tapaba "OLEADA SUPERADA")
	_wave_cleared()
