extends Node
## Estado de una partida de la Simulación Omega (Autoload "Run").
## Mientras active == true, Game responde con las armas y mejoras de la partida en vez de las de la
## armería (ver game.gd: weapon_level, upgrade_level, max_lives...). Nada de esto se guarda:
## al morir o salir de Omega la partida se pierde, como en un roguelite.

signal changed
signal card_applied(card: Dictionary)

const MAX_WEAPONS := 2
const MAX_WEAPON_LEVEL := 5

var active := false
var slots: Array[String] = []   ## armas de la partida, en orden (máximo 2)
var levels := {}                ## id -> nivel 1 a 5
var fusions := {}               ## arma base -> id de la fusión
var modules := {}               ## id -> cuántas veces se eligió
var perks := {}                 ## id -> cuántas veces se eligió
var ability := ""               ## habilidad activa (tecla C)
var rerolls_left := 0           ## cambios de cartas que quedan


func start(start_weapon: String) -> void:
	_clear()
	active = true
	slots.append(start_weapon)
	levels[start_weapon] = 1
	_notify()


func end_run() -> void:
	var was_active := active
	_clear()
	if was_active:
		_notify()


func _clear() -> void:
	active = false
	slots.clear()
	levels = {}
	fusions = {}
	modules = {}
	perks = {}
	ability = ""
	rerolls_left = 0


func _notify() -> void:
	changed.emit()
	Game.inventory_changed.emit()   # el jugador relee cargadores, saltos y velocidad


# ------------------------------------------------------------------ ARMAS
func has_weapon(id: String) -> bool:
	return slots.has(id)


func weapon_level(id: String) -> int:
	return int(levels.get(id, 0)) if slots.has(id) else 0


## Agrega un arma. Si ya la tienes, sube de nivel. Con 2 armas solo entra reemplazando "replace_id".
func add_weapon(id: String, replace_id := "") -> void:
	if has_weapon(id):
		level_up_weapon(id)
		return
	if slots.size() < MAX_WEAPONS:
		slots.append(id)
	elif replace_id != "" and slots.has(replace_id):
		slots[slots.find(replace_id)] = id
		levels.erase(replace_id)
		fusions.erase(replace_id)
	else:
		return
	levels[id] = 1
	_notify()


func level_up_weapon(id: String) -> void:
	if not has_weapon(id):
		return
	levels[id] = mini(weapon_level(id) + 1, MAX_WEAPON_LEVEL)
	_notify()


# ------------------------------------------------------------------ MÓDULOS Y MEJORAS
func module_stacks(id: String) -> int:
	return int(modules.get(id, 0))


func perk_stacks(id: String) -> int:
	return int(perks.get(id, 0))
