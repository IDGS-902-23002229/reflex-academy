extends Node
## Estado global de Reflex Academy (Autoload "Game").
## Guarda el progreso de la historia, la economía (créditos, experiencia, nivel),
## el inventario (armas, mejoras, trajes) y las opciones. También cambia de escena.
##
## El progreso se guarda en user://reflex_academy.cfg
## (en Windows: %APPDATA%\Godot\app_userdata\Reflex Academy\reflex_academy.cfg).

signal prompt_changed(text: String)
signal progress_changed
signal settings_changed
signal economy_changed                                   ## créditos o experiencia
signal rewarded(credits: int, xp: int)                   ## para el texto flotante del HUD
signal leveled_up(level: int, rank_name: String, rank_changed: bool)
signal inventory_changed                                 ## compra, mejora o equipo
signal leaving_scene                                     ## v1.3: justo antes de cambiar de escena

const SAVE_PATH := "user://reflex_academy.cfg"
const MENU_SCENE := "res://scenes/menu.tscn"
const HUB_SCENE := "res://scenes/main.tscn"
const SECRET_SCENE := "res://scenes/rooms/omega_run.tscn"
const LAB_DATA := preload("res://scripts/omega/lab.gd")

## Las tres pruebas, en orden. "requires" = sala que hay que aprobar antes.
const ROOMS := {
	"precision": {
		"title": "SALA 1 · PRECISIÓN",
		"short": "Sala 1 · Precisión",
		"scene": "res://scenes/rooms/room_precision.tscn",
		"requires": "",
		"reward_mult": 1.0,
	},
	"tracking": {
		"title": "SALA 2 · TRACKING",
		"short": "Sala 2 · Tracking",
		"scene": "res://scenes/rooms/room_tracking.tscn",
		"requires": "precision",
		"reward_mult": 1.25,
	},
	"reflejos": {
		"title": "SALA 3 · REFLEJOS",
		"short": "Sala 3 · Reflejos",
		"scene": "res://scenes/rooms/room_reflejos.tscn",
		"requires": "tracking",
		"reward_mult": 1.0,
	},
}
const ROOM_ORDER := ["precision", "tracking", "reflejos"]

## Dificultad (v1.2). "Difícil" es la dificultad de la beta 1.1; "Normal" la bajó tras las pruebas.
const DIFFICULTIES := ["FÁCIL", "NORMAL", "DIFÍCIL"]
## goal = metas de las salas · turret_slow = torretas más lentas para cargar y disparar
## reward = multiplicador de créditos y XP · stars = puntos para estrellas
const DIFFICULTY_MODS := [
	{"goal": 0.6, "accuracy": 0.6, "life": 1.3, "turret_slow": 1.7, "shot_speed": 0.8, "golden_power": 2,
		"golden_delay": 1.8, "reward": 0.85, "stars": 0.65},
	{"goal": 0.78, "accuracy": 0.7, "life": 1.15, "turret_slow": 1.3, "shot_speed": 0.9, "golden_power": 99,
		"golden_delay": 1.4, "reward": 1.0, "stars": 0.8},
	{"goal": 1.0, "accuracy": 0.75, "life": 1.0, "turret_slow": 1.0, "shot_speed": 1.0, "golden_power": 99,
		"golden_delay": 1.0, "reward": 1.25, "stars": 1.0},
]

# ------------------------------------------------------------------ NIVELES Y RANGOS
const MAX_LEVEL := 30
## Nivel mínimo de cada rango (el rango ya no depende de las salas, sino de la experiencia).
const RANKS := [[1, "RECLUTA"], [5, "CADETE"], [10, "AGENTE"], [16, "ÉLITE"], [24, "LEYENDA"]]
## Color del uniforme según el rango (si llevas el "Uniforme de rango").
const RANK_COLORS := {
	"RECLUTA": Color(1.0, 0.42, 0.08),
	"CADETE": Color(0.15, 0.55, 1.0),
	"AGENTE": Color(0.72, 0.25, 1.0),
	"ÉLITE": Color(1.0, 0.74, 0.15),
	"LEYENDA": Color(0.2, 1.0, 0.8),
}

# ------------------------------------------------------------------ ARMAS
## damage = daño por disparo (por perdigón en la escopeta) · rate = segundos entre disparos
## spread = dispersión en grados · special = solo se compra cuando tienes todo lo demás al máximo
const WEAPONS := {
	"blaster": {"name": "Blaster de pulso", "price": 0, "damage": 1.0, "mag": 12, "rate": 0.16, "reload": 1.5,
		"desc": "El arma de todo recluta. Precisa y confiable."},
	"rifle": {"name": "Rifle automático", "price": 1800, "damage": 0.75, "mag": 30, "rate": 0.085, "reload": 1.9,
		"auto": true, "spread": 1.4, "kick": 0.008, "desc": "Mantén el clic para disparar en ráfaga. Ideal para drones."},
	"sniper": {"name": "Francotirador", "price": 2600, "damage": 5.0, "mag": 5, "rate": 0.85, "reload": 2.3,
		"zoom": true, "kick": 0.05, "desc": "Un disparo, un drone. Clic derecho para usar la mira telescópica."},
	"shotgun": {"name": "Escopeta", "price": 2200, "damage": 0.8, "pellets": 8, "spread": 5.0, "mag": 6,
		"rate": 0.7, "reload": 2.1, "kick": 0.06, "range": 45.0, "desc": "Ocho perdigones por disparo. Devastadora de cerca."},
	"bazooka": {"name": "Bazuca", "price": 7500, "damage": 7.0, "radius": 3.6, "mag": 3, "rate": 1.1, "reload": 2.8,
		"projectile": true, "kick": 0.07, "special": true, "desc": "Cohete con daño en área. Arma especial."},
	"minigun": {"name": "Minigun", "price": 8500, "damage": 0.6, "mag": 160, "rate": 0.045, "reload": 3.2,
		"auto": true, "spinup": 0.45, "spread": 2.4, "move_mult": 0.72, "kick": 0.004, "special": true,
		"desc": "Gira el cañón y no suelta el clic. Te vuelve más lento. Arma especial."},
	"sword": {"name": "Espada de plasma", "price": 9500, "damage": 3.5, "mag": 0, "rate": 0.42, "reload": 0.0,
		"melee": true, "range": 4.4, "special": true,
		"desc": "Golpea todo lo que tengas enfrente. Clic derecho: bloquea disparos. Arma especial."},
}
const WEAPON_ORDER := ["blaster", "rifle", "sniper", "shotgun", "bazooka", "minigun", "sword"]
const MAX_WEAPON_LEVEL := 5

## Mejoras globales del equipo.
const UPGRADES := {
	"cargador": {"name": "Cargador ampliado", "desc": "+20 % de capacidad en todas las armas.",
		"prices": [400, 800, 1300, 1900, 2600]},
	"cadencia": {"name": "Cadencia", "desc": "Disparas 7 % más rápido por nivel.",
		"prices": [400, 800, 1300, 1900, 2600]},
	"recarga": {"name": "Recarga rápida", "desc": "Recargas 15 % más rápido por nivel.",
		"prices": [400, 800, 1300, 1900, 2600]},
	"jetpack": {"name": "Jetpack", "desc": "+12 % de impulso por nivel. Impulso extra en el nivel 3 y en el 5.",
		"prices": [400, 800, 1300, 1900, 2600]},
	"escudo": {"name": "Escudo", "desc": "+1 vida en las pruebas y en la simulación por nivel.",
		"prices": [1500, 3000, 5000]},
}
const UPGRADE_ORDER := ["cargador", "cadencia", "recarga", "jetpack", "escudo"]

## Trajes: color del uniforme y, algunos, mejoras de movimiento.
const SKINS := {
	"rango": {"name": "Uniforme de rango", "price": 0, "desc": "Cambia de color cuando subes de rango."},
	"neon": {"name": "Neón cian", "price": 500, "color": Color(0.1, 0.85, 1.0), "desc": "Solo estilo."},
	"carmesi": {"name": "Carmesí", "price": 500, "color": Color(0.85, 0.08, 0.12), "desc": "Solo estilo."},
	"sombra": {"name": "Sombra", "price": 900, "color": Color(0.07, 0.07, 0.09), "desc": "Solo estilo."},
	"ligero": {"name": "Traje ligero", "price": 2400, "color": Color(0.92, 0.94, 1.0), "speed": 1.12,
		"desc": "+12 % de velocidad al caminar y correr."},
	"saltador": {"name": "Traje saltador", "price": 2400, "color": Color(0.25, 1.0, 0.35), "jump": 1.15,
		"desc": "+15 % de altura de salto."},
	"vanguardia": {"name": "Traje Vanguardia", "price": 6000, "color": Color(1.0, 0.22, 0.62), "speed": 1.12,
		"jump": 1.12, "level": 16, "desc": "+12 % velocidad y salto. Requiere nivel 16."},
	"leyenda": {"name": "Traje Leyenda", "price": 12000, "color": Color(1.0, 0.78, 0.2), "speed": 1.16,
		"jump": 1.16, "level": 24, "glow": true, "desc": "+16 % velocidad y salto. Requiere nivel 24."},
}
const SKIN_ORDER := ["rango", "neon", "carmesi", "sombra", "ligero", "saltador", "vanguardia", "leyenda"]

## Color de la energía de las armas.
const GUN_COLORS := {
	"cian": {"name": "Cian", "price": 0, "color": Color(0.1, 0.85, 1.0)},
	"magenta": {"name": "Magenta", "price": 300, "color": Color(1.0, 0.2, 0.75)},
	"verde": {"name": "Verde ácido", "price": 300, "color": Color(0.35, 1.0, 0.2)},
	"rojo": {"name": "Rojo", "price": 300, "color": Color(1.0, 0.18, 0.12)},
	"blanco": {"name": "Blanco", "price": 500, "color": Color(0.9, 0.95, 1.0)},
	"oro": {"name": "Oro", "price": 900, "color": Color(1.0, 0.72, 0.12)},
}
const COLOR_ORDER := ["cian", "magenta", "verde", "rojo", "blanco", "oro"]

# --- Progreso de la historia (se guarda)
var intro_done := false
var passed := {}              # room_id -> true
var best := {}                # room_id -> {"score": int, "accuracy": float, "stars": int}
var rooms_seen := {}          # room_id -> true (ARIA ya explicó la sala)
var graduated := false
var graduation_seen := false
var prefer_first_person := true
var free_practice_best := 0
var secret_announced := false
var secret_best_round := 0
var secret_seen := false
var omega_cleared := false    # v1.2: derrotaste a Centinela Prime (final de la historia)
var rings_best := 0.0         # mejor tiempo del circuito de anillos (0 = sin completar)
# v1.3: Omega roguelite (se guarda en la sección [omega])
var omega_cores := 0          # Núcleos Ω: moneda permanente del Laboratorio Omega
var omega_lab := {}           # id de mejora del laboratorio -> nivel
var omega_runs_won := 0       # partidas ganadas (venciste a Centinela Prime)
var omega_best_wave := 0      # mejor oleada alcanzada (contando las de jefe)
var omega_heat := 0           # Calor elegido para la próxima partida (0 a 5)
var omega_heat_won := 0       # Calor más alto con el que ganaste

# --- Economía e inventario (se guarda)
var credits := 0
var xp := 0                   # experiencia total acumulada
var owned_weapons := {"blaster": 1}   # id -> nivel del arma (1 a 5)
var equipped_weapon := "blaster"
var upgrades := {}            # id -> nivel
var owned_skins := {"rango": true}
var equipped_skin := "rango"
var owned_colors := {"cian": true}
var gun_color := "cian"
var dev_mode := false         # código ARIADEV: créditos infinitos
var difficulty := 1           # 0 fácil, 1 normal, 2 difícil
var patio_infinite_ammo := false   # opción: munición infinita en el patio
var practice_mode := false    # "Práctica libre" desde el menú (no se guarda)
var exhibition := false       # v1.3: "Modo feria" (no se guarda el progreso, solo las opciones)

# --- Opciones (se guardan)
var mouse_sensitivity := 1.0   ## multiplicador
var music_volume := 0.7        ## 0 a 1
var sfx_volume := 0.85         ## 0 a 1
var fov := 75.0
var fullscreen := false
var headphones := true         ## v1.5: modo audífonos (false = bocinas)
var vibration := true          ## v1.5: vibración del control
var pad_sensitivity := 1.0     ## v1.5: sensibilidad del stick derecho (aparte de la del mouse)

# --- Estado de la sesión (no se guarda)
var return_room := ""         # al volver al patio, apareces frente a esta puerta
var pending_event := ""       # "room_passed:precision", "graduation"...
var input_locked := false     # diálogos y cuenta regresiva bloquean el movimiento
var ui_open := false          # la armería u otra ventana tiene el mouse
var tutorial_running := false
var free_practice_hits := 0
var current_interactable: Node = null
var god_mode := false         # código INMORTAL (para probar)

var _dirty := false
var _save_timer := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_input_actions()
	load_game()
	apply_settings.call_deferred()


## Acciones nuevas de la v1.2 (por si el project.godot es de una versión anterior).
func _ensure_input_actions() -> void:
	if not InputMap.has_action("inspect"):
		InputMap.add_action("inspect")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_F
		InputMap.action_add_event("inspect", ev)
	# v1.3 (Omega roguelite): Ctrl = dash, C = habilidad activa
	for pair in [["dash", KEY_CTRL], ["ability", KEY_C]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0])
			var key := InputEventKey.new()
			key.physical_keycode = pair[1]
			InputMap.action_add_event(pair[0], key)


## Munición infinita: en la Práctica libre o si activaste la opción del patio (nunca en las pruebas).
func infinite_ammo() -> bool:
	var scene := get_tree().current_scene
	var in_patio := scene != null and scene.scene_file_path == HUB_SCENE
	return in_patio and (practice_mode or patio_infinite_ammo)


func difficulty_mod(key: String) -> float:
	return float(DIFFICULTY_MODS[clampi(difficulty, 0, 2)][key])


func difficulty_name() -> String:
	return DIFFICULTIES[clampi(difficulty, 0, 2)]


func _process(delta: float) -> void:
	# Las recompensas pequeñas (galería de tiro) se guardan cada pocos segundos, no en cada disparo
	if _dirty:
		_save_timer -= delta
		if _save_timer <= 0.0:
			save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _dirty:
		save_game()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fullscreen"):
		fullscreen = not fullscreen
		apply_settings()
		save_game()


func apply_settings() -> void:
	Sfx.set_volumes(music_volume, sfx_volume)
	Sfx.set_headphones(headphones)
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
	settings_changed.emit()


# ------------------------------------------------------------------ NIVEL Y RANGO
## Experiencia necesaria para pasar del nivel "lvl" al siguiente.
func xp_to_next(lvl: int) -> int:
	return 200 + 120 * lvl


func xp_for_level(lvl: int) -> int:
	var total := 0
	for l in range(1, lvl):
		total += xp_to_next(l)
	return total


func level() -> int:
	var lvl := 1
	var remaining := xp
	while lvl < MAX_LEVEL and remaining >= xp_to_next(lvl):
		remaining -= xp_to_next(lvl)
		lvl += 1
	return lvl


## (experiencia dentro del nivel actual, experiencia que pide el nivel)
func level_progress() -> Vector2i:
	var lvl := level()
	if lvl >= MAX_LEVEL:
		return Vector2i(1, 1)
	return Vector2i(xp - xp_for_level(lvl), xp_to_next(lvl))


func rank_for_level(lvl: int) -> String:
	var r: String = RANKS[0][1]
	for entry in RANKS:
		if lvl >= int(entry[0]):
			r = entry[1]
	return r


func rank() -> String:
	return rank_for_level(level())


func next_rank_level() -> int:
	var lvl := level()
	for entry in RANKS:
		if int(entry[0]) > lvl:
			return int(entry[0])
	return 0


## Suma créditos y experiencia. Avisa si subes de nivel o de rango.
func add_rewards(credit_amount: int, xp_amount: int, save_now := true) -> void:
	var lvl_before := level()
	var rank_before := rank()
	credits += credit_amount
	xp = mini(xp + xp_amount, xp_for_level(MAX_LEVEL))
	rewarded.emit(credit_amount, xp_amount)
	economy_changed.emit()
	var lvl_after := level()
	if lvl_after > lvl_before:
		leveled_up.emit(lvl_after, rank(), rank() != rank_before)
	if save_now:
		save_game()
	else:
		_mark_dirty()


func can_afford(price: int) -> bool:
	return dev_mode or credits >= price


func _spend(price: int) -> bool:
	if not can_afford(price):
		return false
	if not dev_mode:
		credits -= price
	economy_changed.emit()
	return true


# ------------------------------------------------------------------ ARMAS
## Datos del arma (daño, cargador, cadencia...). El jugador y la armería los leen de aquí.
func weapon_info(id: String) -> Dictionary:
	# En Omega, un arma fusionada mezcla sus datos con los de la fusión (scripts/omega/cards.gd)
	if Run.active and Run.fusions.has(id):
		var fusion: Dictionary = Run.CARDS.FUSIONS[Run.fusions[id]]
		var merged: Dictionary = WEAPONS[id].duplicate()
		merged.merge(fusion["stats"], true)
		merged["name"] = fusion["name"]
		return merged
	return WEAPONS[id]


## Modificadores del disparo: cuántos enemigos atraviesa y cuántas veces rebota en paredes.
func shot_mods(id: String) -> Dictionary:
	var pierce := int(weapon_info(id).get("pierce", 0))
	var bounce := 0
	if Run.active:
		pierce += Run.module_stacks("perforacion")
		bounce += Run.module_stacks("rebote")
		if Run.has_synergy("lanza"):
			pierce += 1
			bounce += 1
	return {"pierce": pierce, "bounce": bounce}


## Nivel del arma (0 = no la tienes). En Omega cuenta el de la partida, no el de la armería.
func weapon_level(id: String) -> int:
	if Run.active:
		return Run.weapon_level(id)
	return int(owned_weapons.get(id, 0))


func owns_weapon(id: String) -> bool:
	return weapon_level(id) > 0


func owned_weapon_list() -> Array:
	var list := []
	for id in WEAPON_ORDER:
		if owns_weapon(id):
			list.append(id)
	return list


func weapon_upgrade_price(id: String) -> int:
	var lvl := weapon_level(id)
	if lvl <= 0 or lvl >= MAX_WEAPON_LEVEL:
		return 0
	var base := 250.0 + float(WEAPONS[id]["price"]) * 0.12
	return int(round(base * lvl / 50.0)) * 50


func specials_unlocked() -> bool:
	for id in WEAPON_ORDER:
		if not WEAPONS[id].get("special", false) and weapon_level(id) < MAX_WEAPON_LEVEL:
			return false
	for id in UPGRADE_ORDER:
		if upgrade_level(id) < max_upgrade(id):
			return false
	return true


## v1.3: la Simulación Omega (roguelite) se abre al graduarte (aprobar las tres salas).
func secret_unlocked() -> bool:
	return graduated


## Calor más alto que puedes elegir: 0 si nunca ganaste; si no, el más alto ganado + 1 (tope 5).
func max_heat() -> int:
	if omega_runs_won <= 0:
		return 0
	return mini(omega_heat_won + 1, 5)


## Nivel de una mejora del Laboratorio Omega (0 = no comprada).
func lab_level(id: String) -> int:
	return int(omega_lab.get(id, 0))


## Precio del siguiente nivel en Núcleos Ω (0 = ya está al máximo).
func lab_price(id: String) -> int:
	var prices: Array = LAB_DATA.LAB[id]["prices"]
	var lvl := lab_level(id)
	return int(prices[lvl]) if lvl < prices.size() else 0


func buy_lab(id: String) -> bool:
	var price := lab_price(id)
	if price <= 0 or (not dev_mode and omega_cores < price):
		return false
	if not dev_mode:
		omega_cores -= price
	omega_lab[id] = lab_level(id) + 1
	_after_purchase()
	return true


## Cuántas cosas faltan para el nivel oculto (para el letrero del portal).
func completion() -> Vector2i:
	var done := 0
	var total := 0
	for id in WEAPON_ORDER:
		total += MAX_WEAPON_LEVEL
		done += weapon_level(id)
	for id in UPGRADE_ORDER:
		total += max_upgrade(id)
		done += upgrade_level(id)
	return Vector2i(done, total)


func buy_weapon(id: String) -> bool:
	if owns_weapon(id):
		return false
	if WEAPONS[id].get("special", false) and not specials_unlocked():
		return false
	if not _spend(int(WEAPONS[id]["price"])):
		return false
	owned_weapons[id] = 1
	equipped_weapon = id
	_after_purchase()
	return true


func upgrade_weapon(id: String) -> bool:
	var price := weapon_upgrade_price(id)
	if price <= 0 or not _spend(price):
		return false
	owned_weapons[id] = weapon_level(id) + 1
	_after_purchase()
	return true


func equip_weapon(id: String) -> void:
	if Run.active:
		return   # en Omega no se cambia el arma guardada de la armería
	if owns_weapon(id):
		equipped_weapon = id
		_mark_dirty()


# ------------------------------------------------------------------ MEJORAS
## En Omega las mejoras de la armería no cuentan; solo el jetpack que ganes con cartas.
func upgrade_level(id: String) -> int:
	if Run.active:
		return Run.perk_stacks("jetpack") if id == "jetpack" else 0
	return int(upgrades.get(id, 0))


func max_upgrade(id: String) -> int:
	return (UPGRADES[id]["prices"] as Array).size()


func upgrade_price(id: String) -> int:
	var lvl := upgrade_level(id)
	if lvl >= max_upgrade(id):
		return 0
	return int(UPGRADES[id]["prices"][lvl])


func buy_upgrade(id: String) -> bool:
	var price := upgrade_price(id)
	if price <= 0 or not _spend(price):
		return false
	upgrades[id] = upgrade_level(id) + 1
	_after_purchase()
	return true


# ------------------------------------------------------------------ TRAJES Y COLORES
func skin_locked_by_level(id: String) -> bool:
	return level() < int(SKINS[id].get("level", 1))


func buy_skin(id: String) -> bool:
	if owned_skins.has(id) or skin_locked_by_level(id):
		return false
	if not _spend(int(SKINS[id]["price"])):
		return false
	owned_skins[id] = true
	equipped_skin = id
	_after_purchase()
	return true


func equip_skin(id: String) -> void:
	if owned_skins.has(id):
		equipped_skin = id
		_after_purchase()


func buy_color(id: String) -> bool:
	if owned_colors.has(id) or not _spend(int(GUN_COLORS[id]["price"])):
		return false
	owned_colors[id] = true
	gun_color = id
	_after_purchase()
	return true


func equip_color(id: String) -> void:
	if owned_colors.has(id):
		gun_color = id
		_after_purchase()


func _after_purchase() -> void:
	Sfx.play("buy")
	inventory_changed.emit()
	economy_changed.emit()
	save_game()


## Color del uniforme: el del traje equipado o el del rango.
func suit_color() -> Color:
	var skin: Dictionary = SKINS.get(equipped_skin, SKINS["rango"])
	if skin.has("color"):
		return skin["color"]
	return RANK_COLORS.get(rank(), Color(1.0, 0.42, 0.08))


func suit_glows() -> bool:
	return SKINS.get(equipped_skin, {}).get("glow", false) or (equipped_skin == "rango" and rank() == "LEYENDA")


func energy_color() -> Color:
	return GUN_COLORS.get(gun_color, GUN_COLORS["cian"])["color"]


# ------------------------------------------------------------------ ESTADÍSTICAS PARA EL JUGADOR
func magazine(id: String) -> int:
	var base := int(weapon_info(id)["mag"])
	if base <= 0:
		return 0
	# +20 % por la mejora "Cargador ampliado" y +15 % por cada nivel del arma
	var lvl := maxi(weapon_level(id), 1) - 1
	return int(round(base * (1.0 + 0.2 * upgrade_level("cargador") + 0.15 * lvl)))


func fire_interval(id: String) -> float:
	var interval := float(weapon_info(id)["rate"]) * (1.0 - 0.07 * upgrade_level("cadencia"))
	if Run.active and Run.has_curse("sobrecarga"):
		interval /= 1.3
	return interval


func reload_time(id: String) -> float:
	var time := float(weapon_info(id)["reload"]) / (1.0 + 0.15 * upgrade_level("recarga"))
	if Run.active and Run.has_curse("sobrecarga"):
		time *= 1.5
	return time


func weapon_damage(id: String) -> float:
	var damage := float(weapon_info(id)["damage"]) * (1.0 + 0.25 * (maxi(weapon_level(id), 1) - 1))
	if Run.active:
		if Run.has_curse("gatillo"):
			damage *= 1.4
		if Run.has_curse("cristal"):
			damage *= 1.6
		damage *= Run.suit_value("damage")   # traje Carmesí
	return damage


func air_jumps() -> int:
	var lvl := upgrade_level("jetpack")
	return 1 + (1 if lvl >= 3 else 0) + (1 if lvl >= 5 else 0)


func jet_multiplier() -> float:
	return 1.0 + 0.12 * upgrade_level("jetpack")


func max_lives() -> int:
	if Run.active:
		return 3 + lab_level("vida_inicial") + Run.perk_stacks("vida") - (1 if Run.has_curse("gatillo") else 0)
	return 3 + upgrade_level("escudo")


func speed_multiplier() -> float:
	var mult := float(SKINS.get(equipped_skin, {}).get("speed", 1.0))
	if Run.active:
		mult *= 1.0 + 0.1 * Run.perk_stacks("velocidad")
		if Run.has_curse("adrenalina"):
			mult *= 1.25
	return mult


func jump_multiplier() -> float:
	return float(SKINS.get(equipped_skin, {}).get("jump", 1.0))


# ------------------------------------------------------------------ CÓDIGOS (para probar)
## ARIADEV: todo desbloqueado y créditos infinitos · CREDITOS: +50,000 · INMORTAL: no pierdes vidas.
func apply_code(code: String) -> String:
	match code.strip_edges().to_upper().replace(" ", ""):
		"ARIADEV":
			unlock_everything()
			return "MODO DESARROLLADOR: todo desbloqueado y créditos infinitos"
		"CREDITOS":
			add_rewards(50000, 0)
			return "+50,000 créditos"
		"INMORTAL":
			god_mode = not god_mode
			return "Modo inmortal: %s" % ("ACTIVADO" if god_mode else "DESACTIVADO")
		"NORMAL":
			dev_mode = false
			god_mode = false
			save_game()
			return "Modo desarrollador desactivado"
	return ""


func unlock_everything() -> void:
	var lvl_before := level()
	dev_mode = true
	credits = maxi(credits, 999999)
	xp = xp_for_level(MAX_LEVEL)
	for id in WEAPON_ORDER:
		owned_weapons[id] = MAX_WEAPON_LEVEL
	for id in UPGRADE_ORDER:
		upgrades[id] = max_upgrade(id)
	for id in SKIN_ORDER:
		owned_skins[id] = true
	for id in COLOR_ORDER:
		owned_colors[id] = true
	intro_done = true
	for id in ROOM_ORDER:
		passed[id] = true
		rooms_seen[id] = true
	graduated = true
	graduation_seen = true
	inventory_changed.emit()
	economy_changed.emit()
	progress_changed.emit()
	if level() > lvl_before:
		leveled_up.emit(level(), rank(), true)
	save_game()


# ------------------------------------------------------------------ HISTORIA
func is_unlocked(room_id: String) -> bool:
	var req: String = ROOMS[room_id]["requires"]
	return req == "" or passed.has(req)


func next_room() -> String:
	for id in ROOM_ORDER:
		if not passed.has(id):
			return id
	return ""


func objective_text() -> String:
	if not intro_done:
		return "Sigue las instrucciones de ARIA"
	var id := next_room()
	if id == "":
		if secret_unlocked():
			return "Señal oculta sobre la plataforma elevada"
		return "Graduado · Mejora tu equipo en la armería y supera tus récords"
	return "Entra a la %s" % ROOMS[id]["short"]


func stars(room_id: String) -> int:
	return int(best.get(room_id, {}).get("stars", 0))


func stars_text(count: int) -> String:
	return "★".repeat(count) + "☆".repeat(3 - count)


func total_score() -> int:
	var total := 0
	for id in ROOM_ORDER:
		total += int(best.get(id, {}).get("score", 0))
	return total


## La llama cada sala al terminar la prueba. Devuelve si fue récord.
func complete_room(room_id: String, score: int, accuracy: float, success: bool, star_count := 0) -> bool:
	var record := false
	var prev: Dictionary = best.get(room_id, {})
	if score > int(prev.get("score", -1)):
		best[room_id] = {"score": score, "accuracy": accuracy, "stars": maxi(star_count, int(prev.get("stars", 0)))}
		record = true
	elif star_count > int(prev.get("stars", 0)):
		prev["stars"] = star_count
		best[room_id] = prev
	if success and not passed.has(room_id):
		passed[room_id] = true
		pending_event = "room_passed:" + room_id
		if next_room() == "":
			graduated = true
			pending_event = "graduation"
	save_game()
	progress_changed.emit()
	return record


## Recompensa de una prueba: más si apruebas, bono la primera vez.
func room_rewards(room_id: String, score: int, success: bool, first_clear: bool) -> Vector2i:
	var mult: float = ROOMS.get(room_id, {}).get("reward_mult", 1.0)
	mult *= difficulty_mod("reward")
	var c := int(score * mult / (4.0 if success else 8.0))
	var x := int(score * mult / (6.0 if success else 12.0))
	if first_clear:
		c += 1000
		x += 800
	return Vector2i(maxi(c, 10), maxi(x, 10))


func new_game() -> void:
	reset_to_defaults()
	save_game()
	go_to(HUB_SCENE)


## Deja el progreso como partida nueva (no toca las opciones, no guarda ni cambia de escena).
func reset_to_defaults() -> void:
	intro_done = false
	passed = {}
	best = {}
	rooms_seen = {}
	graduated = false
	graduation_seen = false
	free_practice_best = 0
	secret_announced = false
	secret_best_round = 0
	secret_seen = false
	omega_cleared = false
	rings_best = 0.0
	omega_cores = 0
	omega_lab = {}
	omega_runs_won = 0
	omega_best_wave = 0
	omega_heat = 0
	omega_heat_won = 0
	credits = 0
	xp = 0
	owned_weapons = {"blaster": 1}
	equipped_weapon = "blaster"
	upgrades = {}
	owned_skins = {"rango": true}
	equipped_skin = "rango"
	owned_colors = {"cian": true}
	gun_color = "cian"
	dev_mode = false
	god_mode = false
	return_room = ""
	pending_event = ""
	practice_mode = false


func continue_game() -> void:
	practice_mode = false
	return_room = ""
	pending_event = ""
	go_to(HUB_SCENE)


## Práctica libre: el patio sin historia, con munición infinita y tus armas compradas.
func start_practice() -> void:
	practice_mode = true
	return_room = ""
	pending_event = ""
	go_to(HUB_SCENE)


# ------------------------------------------------------------------ ESCENAS
func go_to(scene_path: String) -> void:
	_leave_scene_cleanup()
	Transition.change_scene(scene_path)


## Lo que se limpia al salir de cualquier escena (también termina una partida de Omega a medias).
func _leave_scene_cleanup() -> void:
	leaving_scene.emit()
	clear_interactable(current_interactable)
	Dialogue.clear()
	input_locked = false
	ui_open = false
	if Run.active:
		Run.end_run()
	if _dirty:
		save_game()


func enter_room(room_id: String) -> void:
	practice_mode = false
	return_room = room_id
	go_to(ROOMS[room_id]["scene"])


func enter_secret() -> void:
	practice_mode = false
	return_room = "secret"
	go_to(SECRET_SCENE)


func return_to_hub() -> void:
	go_to(HUB_SCENE)


func go_to_menu() -> void:
	_leave_to_menu()
	Transition.change_scene(MENU_SCENE)


## Todo lo que pasa al volver al menú, sin el cambio de escena (las pruebas lo llaman directo).
func _leave_to_menu() -> void:
	var was_fair := exhibition
	practice_mode = false
	return_room = ""
	_leave_scene_cleanup()   # aquí Omega cobra la partida (leaving_scene) aún en modo feria
	if was_fair:
		end_exhibition()      # después se recarga la partida real, sin lo del visitante


# ------------------------------------------------------------------ INTERACCIÓN (tecla E)
func set_interactable(node: Node, prompt: String) -> void:
	current_interactable = node
	prompt_changed.emit(prompt)


func clear_interactable(node: Node) -> void:
	if node != null and current_interactable == node:
		current_interactable = null
		prompt_changed.emit("")


func interact() -> void:
	if current_interactable != null and is_instance_valid(current_interactable):
		current_interactable.interact()


# ------------------------------------------------------------------ GUARDADO
func save_path_on_disk() -> String:
	return ProjectSettings.globalize_path(SAVE_PATH)


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) and (intro_done or not passed.is_empty() or xp > 0)


func _mark_dirty() -> void:
	if not _dirty:
		_dirty = true
		_save_timer = 3.0


func save_game() -> void:
	_dirty = false
	if exhibition:
		_save_options_only()
		return
	var cfg := ConfigFile.new()
	cfg.set_value("historia", "intro_done", intro_done)
	cfg.set_value("historia", "passed", passed)
	cfg.set_value("historia", "rooms_seen", rooms_seen)
	cfg.set_value("historia", "graduated", graduated)
	cfg.set_value("historia", "graduation_seen", graduation_seen)
	cfg.set_value("historia", "secret_announced", secret_announced)
	cfg.set_value("historia", "secret_seen", secret_seen)
	cfg.set_value("historia", "omega_cleared", omega_cleared)
	cfg.set_value("records", "best", best)
	cfg.set_value("records", "free_practice_best", free_practice_best)
	cfg.set_value("records", "secret_best_round", secret_best_round)
	cfg.set_value("records", "rings_best", rings_best)
	cfg.set_value("omega", "cores", omega_cores)
	cfg.set_value("omega", "lab", omega_lab)
	cfg.set_value("omega", "runs_won", omega_runs_won)
	cfg.set_value("omega", "best_wave", omega_best_wave)
	cfg.set_value("omega", "heat", omega_heat)
	cfg.set_value("omega", "heat_won", omega_heat_won)
	cfg.set_value("economia", "credits", credits)
	cfg.set_value("economia", "xp", xp)
	cfg.set_value("economia", "dev_mode", dev_mode)
	cfg.set_value("inventario", "weapons", owned_weapons)
	cfg.set_value("inventario", "equipped_weapon", equipped_weapon)
	cfg.set_value("inventario", "upgrades", upgrades)
	cfg.set_value("inventario", "skins", owned_skins)
	cfg.set_value("inventario", "equipped_skin", equipped_skin)
	cfg.set_value("inventario", "colors", owned_colors)
	cfg.set_value("inventario", "gun_color", gun_color)
	cfg.set_value("opciones", "prefer_first_person", prefer_first_person)
	cfg.set_value("opciones", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("opciones", "music_volume", music_volume)
	cfg.set_value("opciones", "sfx_volume", sfx_volume)
	cfg.set_value("opciones", "fov", fov)
	cfg.set_value("opciones", "fullscreen", fullscreen)
	cfg.set_value("opciones", "headphones", headphones)
	cfg.set_value("opciones", "vibration", vibration)
	cfg.set_value("opciones", "pad_sensitivity", pad_sensitivity)
	cfg.set_value("opciones", "difficulty", difficulty)
	cfg.set_value("opciones", "patio_infinite_ammo", patio_infinite_ammo)
	cfg.save(SAVE_PATH)


func load_game() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	intro_done = cfg.get_value("historia", "intro_done", false)
	passed = cfg.get_value("historia", "passed", {})
	rooms_seen = cfg.get_value("historia", "rooms_seen", {})
	graduated = cfg.get_value("historia", "graduated", false)
	graduation_seen = cfg.get_value("historia", "graduation_seen", false)
	secret_announced = cfg.get_value("historia", "secret_announced", false)
	secret_seen = cfg.get_value("historia", "secret_seen", false)
	omega_cleared = cfg.get_value("historia", "omega_cleared", false)
	best = cfg.get_value("records", "best", {})
	free_practice_best = cfg.get_value("records", "free_practice_best", 0)
	secret_best_round = cfg.get_value("records", "secret_best_round", 0)
	rings_best = cfg.get_value("records", "rings_best", 0.0)
	omega_cores = int(cfg.get_value("omega", "cores", 0))
	omega_lab = cfg.get_value("omega", "lab", {})
	omega_runs_won = int(cfg.get_value("omega", "runs_won", 0))
	omega_best_wave = int(cfg.get_value("omega", "best_wave", 0))
	omega_heat = int(cfg.get_value("omega", "heat", 0))
	omega_heat_won = int(cfg.get_value("omega", "heat_won", 0))
	if cfg.has_section("economia"):
		credits = cfg.get_value("economia", "credits", 0)
		xp = cfg.get_value("economia", "xp", 0)
		dev_mode = cfg.get_value("economia", "dev_mode", false)
	else:
		# Partida de la versión anterior: se convierte lo aprobado en experiencia y créditos
		xp = 1800 * passed.size()
		credits = 800 * passed.size()
	owned_weapons = cfg.get_value("inventario", "weapons", {"blaster": 1})
	if not owned_weapons.has("blaster"):
		owned_weapons["blaster"] = 1
	equipped_weapon = cfg.get_value("inventario", "equipped_weapon", "blaster")
	if not owns_weapon(equipped_weapon):
		equipped_weapon = "blaster"
	upgrades = cfg.get_value("inventario", "upgrades", {})
	owned_skins = cfg.get_value("inventario", "skins", {"rango": true})
	equipped_skin = cfg.get_value("inventario", "equipped_skin", "rango")
	owned_colors = cfg.get_value("inventario", "colors", {"cian": true})
	gun_color = cfg.get_value("inventario", "gun_color", "cian")
	prefer_first_person = cfg.get_value("opciones", "prefer_first_person", true)
	mouse_sensitivity = cfg.get_value("opciones", "mouse_sensitivity", 1.0)
	music_volume = cfg.get_value("opciones", "music_volume", 0.7)
	sfx_volume = cfg.get_value("opciones", "sfx_volume", 0.85)
	fov = cfg.get_value("opciones", "fov", 75.0)
	fullscreen = cfg.get_value("opciones", "fullscreen", false)
	headphones = cfg.get_value("opciones", "headphones", true)
	vibration = cfg.get_value("opciones", "vibration", true)
	pad_sensitivity = cfg.get_value("opciones", "pad_sensitivity", 1.0)
	difficulty = clampi(int(cfg.get_value("opciones", "difficulty", 1)), 0, 2)
	patio_infinite_ammo = cfg.get_value("opciones", "patio_infinite_ammo", false)


# ------------------------------------------------------------------ MODO FERIA (v1.3)
## Botón del menú: partida de exhibición en memoria que empieza justo cuando ARIA anuncia el
## Portal Omega. No se guarda nada del progreso; al volver al menú se recarga la partida real.
func start_exhibition() -> void:
	exhibition = true
	reset_to_defaults()
	omega_best_wave = 0
	secret_seen = false
	apply_exhibition_preset()
	go_to(HUB_SCENE)


## Estado de cada visitante. Se aplica al entrar y cada vez que se inicia una partida en Omega
## (así el siguiente visitante empieza limpio). La mejor oleada del día y si ARIA ya explicó
## Omega se conservan durante toda la sesión de feria.
func apply_exhibition_preset() -> void:
	intro_done = true
	passed = {"precision": true, "tracking": true, "reflejos": true}
	rooms_seen = passed.duplicate()
	graduated = true
	graduation_seen = true
	secret_announced = false
	omega_cleared = false
	omega_runs_won = 0
	owned_weapons = {}
	for id in WEAPON_ORDER:
		owned_weapons[id] = 1
	equipped_weapon = "blaster"
	upgrades = {}
	owned_skins = {}
	for id in SKIN_ORDER:
		owned_skins[id] = true
	equipped_skin = "rango"
	owned_colors = {}
	for id in COLOR_ORDER:
		owned_colors[id] = true
	gun_color = "cian"
	credits = 0
	xp = xp_for_level(10)
	omega_cores = 60
	omega_lab = {}
	omega_heat = 0
	omega_heat_won = 0
	dev_mode = false
	return_room = ""
	pending_event = ""
	practice_mode = false
	inventory_changed.emit()
	economy_changed.emit()
	progress_changed.emit()


## Sale del modo feria: vuelve la partida real del disco (o una nueva si no hay archivo).
func end_exhibition() -> void:
	exhibition = false
	reset_to_defaults()
	load_game()
	inventory_changed.emit()
	economy_changed.emit()
	progress_changed.emit()


## En modo feria solo se guardan las opciones (volumen, sensibilidad, pantalla), nunca el progreso.
func _save_options_only() -> void:
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(SAVE_PATH) and cfg.load(SAVE_PATH) != OK:
		return   # no se pudo leer la partida real: mejor no tocarla
	cfg.set_value("opciones", "prefer_first_person", prefer_first_person)
	cfg.set_value("opciones", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("opciones", "music_volume", music_volume)
	cfg.set_value("opciones", "sfx_volume", sfx_volume)
	cfg.set_value("opciones", "fov", fov)
	cfg.set_value("opciones", "fullscreen", fullscreen)
	cfg.set_value("opciones", "headphones", headphones)
	cfg.set_value("opciones", "vibration", vibration)
	cfg.set_value("opciones", "pad_sensitivity", pad_sensitivity)
	cfg.set_value("opciones", "difficulty", difficulty)
	cfg.set_value("opciones", "patio_infinite_ammo", patio_infinite_ammo)
	cfg.save(SAVE_PATH)
